import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/water_visual.dart';

import '../domain/water_view_data.dart';
import 'board_projection.dart';
import 'board_camera.dart';
import 'forest_catalog.dart';
import 'forest_geometry.dart';

export 'forest_catalog.dart';
export 'forest_geometry.dart';

/// Decode once before entering Extended, so camera steps never reveal a cold SVG.
Future<void> prepareForestAssets(
  BuildContext context,
  ForestCatalog catalog,
) async {
  final assets = {
    for (final art in catalog.artworks.values) art.ground,
    for (final sprite in catalog.sprites.values) sprite.asset,
    for (final art in catalog.artworks.values)
      if (art.actor != null) art.actor!.sprite.asset,
  };
  await Future.wait(
    assets.map((asset) => SvgAssetLoader(asset).loadBytes(context)),
  );
}

/// Ground and shore decorations occupy the same plane and projection.
class ForestGround extends StatelessWidget {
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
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
                ),
              ),
            ),
            Positioned.fill(
              child: Transform(
                alignment: Alignment.topLeft,
                transform: transform,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final piece in geometry.pieces)
                      Positioned(
                        key: piece.artworkId.startsWith('holdsteg_')
                            ? ValueKey(('station', piece.cell, piece.artworkId))
                            : ValueKey(('tile', piece.cell)),
                        left: piece.cell.column * unit,
                        top: piece.cell.row * unit,
                        width:
                            geometry.catalog.artworks[piece.artworkId]!.extent *
                            unit,
                        height:
                            geometry.catalog.artworks[piece.artworkId]!.extent *
                            unit,
                        child: RotatedBox(
                          quarterTurns: piece.turns,
                          child: SvgPicture.asset(
                            geometry.catalog.artworks[piece.artworkId]!.ground,
                            fit: BoxFit.fill,
                          ),
                        ),
                      ),
                    for (final mark in geometry.marks.where(
                      (mark) => mark.shore,
                    ))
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
                        height:
                            mark.sprite.size.height * mark.scale * unit / 128,
                        child: Transform.rotate(
                          angle: mark.rotation * math.pi / 180,
                          alignment: Alignment(
                            mark.sprite.pin.dx * 2 / mark.sprite.size.width - 1,
                            mark.sprite.pin.dy * 2 / mark.sprite.size.height -
                                1,
                          ),
                          child: SvgPicture.asset(
                            mark.sprite.asset,
                            fit: BoxFit.fill,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Exposes projected feet and bounds so props can share the caller's depth sort.
class ForestProjectedProp {
  const ForestProjectedProp(this.mark, this.bounds, this.depth);
  final ForestMark mark;
  final Rect bounds;
  final double depth;
  Widget widget() => Positioned.fromRect(
    key: ValueKey(
      'forest-prop-${mark.sprite.asset}-${mark.worldPin.dx}-${mark.worldPin.dy}',
    ),
    rect: bounds,
    child: SvgPicture.asset(mark.sprite.asset, fit: BoxFit.fill),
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
  );
  final BoardCamera camera;
  final ForestGeometry geometry;
  final Cell origin;
  final BoardProjection projection;
  final bool perspective;

  Offset _project(Offset p, double side) => camera.project(p / 128);

  @override
  void paint(Canvas canvas, Size size) {
    final side = camera.calibrationSide;
    if (perspective) {
      final wall = Paint()..color = geometry.catalog.palette['bankShade']!;
      final drop = Offset(0, side / 7 * .09);
      for (final edge in geometry.boundary) {
        final a = _project(edge.a, side), b = _project(edge.b, side);
        final midpoint = (edge.a + edge.b) / 2;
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
            Paint()..color = geometry.catalog.palette['bankLight']!,
          );
        }
      }
    }

    final m = camera.matrix..scaleByDouble(1 / 128, 1 / 128, 1, 1);
    canvas.save();
    canvas.transform(m.storage);
    canvas.drawPath(
      geometry.land,
      Paint()..color = geometry.catalog.palette['meadow']!,
    );
    canvas.drawPath(
      geometry.land,
      Paint()
        ..color = geometry.catalog.palette['bankLight']!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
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
