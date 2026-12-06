import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/water_visual.dart';

import '../domain/water_view_data.dart';
import 'board_projection.dart';
import 'board_camera.dart';
import 'board_metrics.dart';
import 'forest_catalog.dart';
import 'forest_geometry.dart';

export 'forest_catalog.dart';
export 'forest_geometry.dart';

Future<void> prepareForestSvg(BuildContext context, String asset) async {
  await SvgAssetLoader(asset).loadBytes(context);
}

Future<void> prepareForestImage(
  BuildContext context,
  ImageProvider<Object> image,
) async {
  Object? failure;
  StackTrace? failureStack;
  await precacheImage(
    image,
    context,
    onError: (error, stack) {
      failure = error;
      failureStack = stack;
    },
  );
  if (failure != null) {
    await image.evict();
    Error.throwWithStackTrace(failure!, failureStack ?? StackTrace.current);
  }
}

({Set<String> svg, Set<String> images}) forestAssetsFor(
  ForestCatalog catalog,
  Iterable<String> artworkIds,
) {
  final artwork = artworkIds
      .map((id) => catalog.artworks[id])
      .whereType<ForestArtwork>()
      .toList();
  return (
    svg: {
      for (final art in artwork) art.ground,
      for (final art in artwork)
        if (art.actor != null) art.actor!.sprite.asset,
      for (final art in artwork)
        for (final prop in [...art.props, ...art.shoreSlots])
          catalog.sprites[prop.sprite]!.asset,
    },
    images: {
      for (final art in artwork)
        if (art.screenSurface != null) art.screenSurface!.contentAsset,
    },
  );
}

/// Prepare the current scene before its first frame, reusing SVG/image caches.
Future<void> prepareForestAssets(
  BuildContext context,
  ForestCatalog catalog, {
  Iterable<String>? artworkIds,
}) async {
  if (BoardMetrics.enabled) BoardMetrics.imagePreparations++;
  final assets = forestAssetsFor(catalog, artworkIds ?? catalog.artworks.keys);
  await Future.wait([
    for (final asset in assets.svg) prepareForestSvg(context, asset),
    for (final asset in assets.images)
      prepareForestImage(context, forestScreenImage(asset)),
  ]);
}

/// Ground and shore decorations occupy the same plane and projection.
class ForestGround extends StatefulWidget {
  const ForestGround({
    super.key,
    required this.geometry,
    required this.origin,
    required this.projection,
    required this.perspective,
    this.showBackground = true,
    this.camera,
  });
  final BoardCamera? camera;
  final ForestGeometry geometry;
  final Cell origin;
  final BoardProjection projection;
  final bool perspective;
  final bool showBackground;

  @override
  State<ForestGround> createState() => _ForestGroundState();
}

class _ForestGroundState extends State<ForestGround> {
  ForestGeometry? _worldGeometry;
  double? _worldUnit;
  Widget? _worldLayer;
  final Map<ForestBlock, Widget> _blockLayers = {};
  final Map<ForestBlock, ui.Picture> _blockPictures = {};

  @override
  void dispose() {
    for (final picture in _blockPictures.values) {
      picture.dispose();
    }
    super.dispose();
  }

  Map<ForestBlock, ui.Picture> _pictures(ForestGeometry geometry) {
    final keep = {...geometry.blocks, ...geometry.stableBlocks};
    for (final block in _blockPictures.keys.toList()) {
      if (!keep.contains(block)) _blockPictures.remove(block)!.dispose();
    }
    for (final block in geometry.blocks) {
      _blockPictures.putIfAbsent(block, () {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        final palette = block.geometry.catalog.palette;
        canvas.drawPath(
          block.geometry.land,
          Paint()..color = palette['meadow']!,
        );
        canvas.drawPath(
          block.geometry.land,
          Paint()
            ..color = palette['bankLight']!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
        return recorder.endRecording();
      });
    }
    return _blockPictures;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final camera = widget.camera;
      final geometry = widget.geometry;
      final origin = widget.origin;
      final projection = widget.projection;
      final perspective = widget.perspective;
      final showBackground = widget.showBackground;
      final side = camera?.calibrationSide ?? constraints.maxWidth;
      final unit = side / 7;
      final view =
          camera ??
          BoardCamera(
            viewport: Offset.zero & constraints.biggest,
            calibrationSide: side,
            worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
            viewportFocus: projection.project(const Offset(.5, .5)) * side,
            projection: projection,
          );
      final transform = view.matrix..scaleByDouble(1 / unit, 1 / unit, 1, 1);
      return IgnorePointer(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            if (showBackground)
              Positioned.fill(
                child: ColoredBox(color: geometry.catalog.palette['lake']!),
              ),
            if (showBackground)
              Positioned.fill(
                child: Transform(
                  alignment: Alignment.topLeft,
                  transform: transform,
                  child: const CustomPaint(painter: WaterWaves()),
                ),
              ),
            Positioned.fill(
              child: CustomPaint(
                painter: _ForestPainter(
                  geometry,
                  origin,
                  projection,
                  perspective,
                  view,
                  _pictures(geometry),
                ),
              ),
            ),
            Positioned.fill(
              child: Transform(
                alignment: Alignment.topLeft,
                transform: transform,
                child: _world(geometry, unit),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _world(ForestGeometry geometry, double unit) {
    if (identical(_worldGeometry, geometry) && _worldUnit == unit) {
      return _worldLayer!;
    }
    if (_worldUnit != unit) _blockLayers.clear();
    _worldGeometry = geometry;
    _worldUnit = unit;
    if (geometry.blocks.isEmpty) {
      return _worldLayer = _buildWorld(geometry, unit);
    }
    _blockLayers.removeWhere(
      (block, _) =>
          !geometry.blocks.contains(block) &&
          !geometry.stableBlocks.contains(block),
    );
    return _worldLayer = Stack(
      clipBehavior: Clip.none,
      children: [
        for (final block in geometry.blocks)
          _blockLayers.putIfAbsent(
            block,
            () => RepaintBoundary(
              child: _buildWorld(block.geometry, unit, block: block),
            ),
          ),
      ],
    );
  }

  Widget _buildWorld(
    ForestGeometry geometry,
    double unit, {
    ForestBlock? block,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final piece in geometry.pieces)
          if (block == null || block.contains(piece.cell))
            Positioned(
              key: piece.artworkId.startsWith('holdsteg_')
                  ? ValueKey(('station', piece.cell, piece.artworkId))
                  : ValueKey(('tile', piece.cell)),
              left: piece.cell.column * unit,
              top: piece.cell.row * unit,
              width: geometry.catalog.artworks[piece.artworkId]!.extent * unit,
              height: geometry.catalog.artworks[piece.artworkId]!.extent * unit,
              child: RotatedBox(
                quarterTurns: piece.turns,
                child: SvgPicture.asset(
                  geometry.catalog.artworks[piece.artworkId]!.ground,
                  fit: BoxFit.fill,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
        for (final mark in geometry.marks.where((mark) => mark.shore))
          if (block == null ||
              (mark.owner != null && block.contains(mark.owner!.cell)))
            Positioned(
              key: ValueKey(
                'forest-shore-${mark.sprite.asset}-${mark.worldPin.dx}-${mark.worldPin.dy}',
              ),
              left:
                  (mark.worldPin.dx / 128 -
                      mark.sprite.pin.dx * mark.scale / 128) *
                  unit,
              top:
                  (mark.worldPin.dy / 128 -
                      mark.sprite.pin.dy * mark.scale / 128) *
                  unit,
              width: mark.sprite.size.width * mark.scale * unit / 128,
              height: mark.sprite.size.height * mark.scale * unit / 128,
              child: Transform.rotate(
                angle: mark.rotation * math.pi / 180,
                alignment: Alignment(
                  mark.sprite.pin.dx * 2 / mark.sprite.size.width - 1,
                  mark.sprite.pin.dy * 2 / mark.sprite.size.height - 1,
                ),
                child: SvgPicture.asset(
                  mark.sprite.asset,
                  fit: BoxFit.fill,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
      ],
    );
  }
}

/// Exposes projected feet and bounds so props can share the caller's depth sort.
class ForestProjectedProp {
  const ForestProjectedProp(this.mark, this.bounds, this.depth);
  final ForestMark mark;
  final Rect bounds;
  final double depth;
  Widget widget({Widget? image}) => Positioned.fromRect(
    key: ValueKey(
      'forest-prop-${mark.sprite.asset}-${mark.worldPin.dx}-${mark.worldPin.dy}',
    ),
    rect: bounds,
    child:
        image ??
        SvgPicture.asset(
          mark.sprite.asset,
          fit: BoxFit.fill,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
  );
}

List<ForestProjectedProp> forestProjectedProps(
  ForestGeometry geometry,
  Cell origin,
  BoardProjection projection,
  double side, {
  BoardCamera? camera,
}) {
  final view =
      camera ??
      BoardCamera(
        viewport: Offset.zero & Size.square(side),
        calibrationSide: side,
        worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
        viewportFocus: projection.project(const Offset(.5, .5)) * side,
        projection: projection,
      );
  final result = <ForestProjectedProp>[];
  for (final mark in geometry.marks.where((mark) => !mark.shore)) {
    final worldPin = mark.worldPin / 128;
    final foot = view.project(worldPin);
    final scale = view.uprightScale(worldPin) * mark.scale;
    final topLeft = foot - mark.sprite.pin * scale;
    final bounds =
        topLeft &
        Size(mark.sprite.size.width * scale, mark.sprite.size.height * scale);
    if (!bounds.overlaps(view.viewport)) continue;
    result.add(
      ForestProjectedProp(
        mark,
        topLeft &
            Size(
              mark.sprite.size.width * scale,
              mark.sprite.size.height * scale,
            ),
        foot.dy,
      ),
    );
  }
  result.sort((a, b) => a.depth.compareTo(b.depth));
  return result;
}

class _ForestPainter extends CustomPainter {
  _ForestPainter(
    this.geometry,
    this.origin,
    this.projection,
    this.perspective,
    this.camera,
    this.pictures,
  );
  final BoardCamera camera;
  final ForestGeometry geometry;
  final Map<ForestBlock, ui.Picture> pictures;
  final Cell origin;
  final BoardProjection projection;
  final bool perspective;

  Offset _project(Offset p, double side) => camera.project(p / 128);

  @override
  void paint(Canvas canvas, Size size) {
    final side = camera.calibrationSide;
    final blocks = geometry.blocks;
    final parts = blocks.isEmpty
        ? [(geometry, null as Rect?, null as ForestBlock?)]
        : [
            for (final block in blocks)
              if (camera
                  .clippedWorldPolygon(
                    Rect.fromLTRB(
                      block.bounds.left / 128 - 1,
                      block.bounds.top / 128 - 1,
                      block.bounds.right / 128 + 1,
                      block.bounds.bottom / 128 + 1,
                    ),
                  )
                  .isNotEmpty)
                (block.geometry, block.bounds as Rect?, block as ForestBlock?),
          ];
    if (perspective) {
      final wall = Paint()..color = geometry.catalog.palette['bankShade']!;
      final highlight = Paint()..color = geometry.catalog.palette['bankLight']!;
      final drop = Offset(0, side * camera.zoom / 7 * .09);
      for (final (part, bounds, _) in parts) {
        for (final edge in part.boundary) {
          final midpoint = (edge.a + edge.b) / 2;
          if (bounds != null && !bounds.contains(midpoint)) continue;
          final a = _project(edge.a, side), b = _project(edge.b, side);
          final outer =
              _project(midpoint + edge.outward * 3, side) -
              _project(midpoint, side);
          if (outer.dy > 0) {
            canvas.drawPath(
              Path()..addPolygon([a, b, b + drop, a + drop], true),
              wall,
            );
            canvas.drawPath(
              Path()..addPolygon([a, b, b + drop * .5, a + drop * .5], true),
              highlight,
            );
          }
        }
      }
    }

    final m = camera.matrix..scaleByDouble(1 / 128, 1 / 128, 1, 1);
    canvas.save();
    canvas.transform(m.storage);
    final fill = Paint()..color = geometry.catalog.palette['meadow']!;
    final stroke = Paint()
      ..color = geometry.catalog.palette['bankLight']!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    for (final (part, bounds, block) in parts) {
      canvas.save();
      if (bounds != null) canvas.clipRect(bounds, doAntiAlias: false);
      if (block != null) {
        canvas.drawPicture(pictures[block]!);
      } else {
        canvas.drawPath(part.land, fill);
        canvas.drawPath(part.land, stroke);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ForestPainter old) =>
      old.camera != camera ||
      old.geometry != geometry ||
      old.origin != origin ||
      old.projection != projection ||
      old.perspective != perspective;
}
