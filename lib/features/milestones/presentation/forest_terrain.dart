import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/water_visual.dart';

import '../domain/water_view_data.dart';
import 'board_projection.dart';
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
  });
  final ForestGeometry geometry;
  final Cell origin;
  final BoardProjection projection;
  final bool perspective;
  final bool showBackground;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.maxWidth;
      final unit = side / 7;
      final transform = Matrix4.diagonal3Values(side, side, 1)
        ..multiply(projection.matrix)
        ..scaleByDouble(1 / side, 1 / side, 1, 1);
      bool nearby(ForestPiece p, int extent) =>
          p.cell.column < origin.column + 8 &&
          p.cell.row < origin.row + 8 &&
          p.cell.column + extent > origin.column - 1 &&
          p.cell.row + extent > origin.row - 1;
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
                      if (nearby(
                        piece,
                        geometry.catalog.artworks[piece.artworkId]!.extent,
                      ))
                        Positioned(
                          key: piece.artworkId.startsWith('holdsteg_')
                              ? ValueKey((
                                  'station',
                                  piece.cell,
                                  piece.artworkId,
                                ))
                              : ValueKey(('tile', piece.cell)),
                          left: (piece.cell.column - origin.column) * unit,
                          top: (piece.cell.row - origin.row) * unit,
                          width:
                              geometry
                                  .catalog
                                  .artworks[piece.artworkId]!
                                  .extent *
                              unit,
                          height:
                              geometry
                                  .catalog
                                  .artworks[piece.artworkId]!
                                  .extent *
                              unit,
                          child: RotatedBox(
                            quarterTurns: piece.turns,
                            child: SvgPicture.asset(
                              geometry
                                  .catalog
                                  .artworks[piece.artworkId]!
                                  .ground,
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
                                origin.column -
                                mark.sprite.pin.dx * mark.scale / 128) *
                            unit,
                        top:
                            (mark.worldPin.dy / 128 -
                                origin.row -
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
  double side,
) {
  final result = <ForestProjectedProp>[];
  for (final mark in geometry.marks.where((mark) => !mark.shore)) {
    final local = Offset(
      (mark.worldPin.dx / 128 - origin.column) / 7,
      (mark.worldPin.dy / 128 - origin.row) / 7,
    );
    // Include overhanging sprites on both sides of the viewport.
    if (local.dx < -.2 || local.dx > 1.2 || local.dy < -.2 || local.dy > 1.2) {
      continue;
    }
    final foot = projection.project(local) * side;
    final scale = projection.uprightScale(local, side) * mark.scale;
    final topLeft = foot - mark.sprite.pin * scale;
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
  _ForestPainter(this.geometry, this.origin, this.projection, this.perspective);
  final ForestGeometry geometry;
  final Cell origin;
  final BoardProjection projection;
  final bool perspective;

  Offset _project(Offset p, double side) =>
      projection.project(
        Offset((p.dx / 128 - origin.column) / 7, (p.dy / 128 - origin.row) / 7),
      ) *
      side;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    if (perspective) {
      final wall = Paint()..color = geometry.catalog.palette['bankShade']!;
      final drop = Offset(0, side / 7 * .09);
      for (final edge in geometry.boundary) {
        final a = _project(edge.a, side), b = _project(edge.b, side);
        if (!((a.dx >= -20 && a.dx <= side + 20 ||
                b.dx >= -20 && b.dx <= side + 20) &&
            (a.dy >= -20 && a.dy <= side + 20 ||
                b.dy >= -20 && b.dy <= side + 20))) {
          continue;
        }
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

    final m = Matrix4.diagonal3Values(side, side, 1)
      ..multiply(projection.matrix)
      ..scaleByDouble(1 / (7 * 128), 1 / (7 * 128), 1, 1)
      ..translateByDouble(-origin.column * 128.0, -origin.row * 128.0, 0, 1);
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
      old.geometry != geometry ||
      old.origin != origin ||
      old.projection != projection ||
      old.perspective != perspective;
}
