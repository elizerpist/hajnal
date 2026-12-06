import 'package:flutter/rendering.dart';

import '../domain/water_view_data.dart';
import 'board_projection.dart';
import 'board_metrics.dart';

/// One calibrated world-cell to viewport-dp transform for every board layer.
class BoardCamera {
  BoardCamera({
    required this.viewport,
    required this.calibrationSide,
    required this.worldFocus,
    required this.viewportFocus,
    required this.projection,
    this.zoom = 1,
    this.worldBounds = const Rect.fromLTWH(0, 0, 14, 14),
    List<Rect> occlusions = const [],
  }) : occlusions = List.unmodifiable(occlusions) {
    if (!zoom.isFinite ||
        zoom <= 0 ||
        !calibrationSide.isFinite ||
        calibrationSide <= 0 ||
        !_finite(worldFocus) ||
        !_finite(viewportFocus) ||
        !viewport.isFinite ||
        viewport.isEmpty ||
        !worldBounds.isFinite ||
        worldBounds.isEmpty ||
        occlusions.any((r) => !r.isFinite)) {
      throw ArgumentError(
        'The board camera requires finite, positive geometry.',
      );
    }
    final center = projection.project(const Offset(.5, .5));
    final scaledSide = calibrationSide * zoom;
    _matrix =
        Matrix4.translationValues(
            viewportFocus.dx - scaledSide * center.dx,
            viewportFocus.dy - scaledSide * center.dy,
            0,
          )
          ..scaleByDouble(scaledSide, scaledSide, 1, 1)
          ..multiply(projection.matrix)
          ..scaleByDouble(1 / 7, 1 / 7, 1, 1)
          ..translateByDouble(3.5 - worldFocus.dx, 3.5 - worldFocus.dy, 0, 1);
    _inverse = Matrix4.inverted(_matrix);
    // The focus identifies the finite branch containing the playable plane.
    _inverseSign = _denominator(_inverse, viewportFocus).sign;
  }

  final Rect viewport, worldBounds;
  final double calibrationSide, zoom;
  final Offset worldFocus, viewportFocus;
  final BoardProjection projection;
  final List<Rect> occlusions;
  late final Matrix4 _matrix, _inverse;
  late final double _inverseSign;

  Matrix4 get matrix => _matrix.clone();
  static bool _finite(Offset p) => p.dx.isFinite && p.dy.isFinite;
  static double _denominator(Matrix4 m, Offset p) =>
      m.storage[3] * p.dx + m.storage[7] * p.dy + m.storage[15];

  Offset project(Offset world) => MatrixUtils.transformPoint(_matrix, world);

  /// Returns no world point for HUD, lake background or the other horizon branch.
  Offset? tryUnproject(Offset screen) {
    if (!_finite(screen) ||
        !viewport.contains(screen) ||
        occlusions.any((r) => r.contains(screen))) {
      return null;
    }
    final w = _denominator(_inverse, screen);
    if (!w.isFinite || w * _inverseSign <= 1e-10) return null;
    final world = MatrixUtils.transformPoint(_inverse, screen);
    return _finite(world) && worldBounds.contains(world) ? world : null;
  }

  Cell? cellAt(Offset screen) {
    final world = tryUnproject(screen);
    return world == null ? null : Cell(world.dx.floor(), world.dy.floor());
  }

  List<Offset> cellPolygon(Cell cell) => [
    project(Offset(cell.column.toDouble(), cell.row.toDouble())),
    project(Offset(cell.column + 1.0, cell.row.toDouble())),
    project(Offset(cell.column + 1.0, cell.row + 1.0)),
    project(Offset(cell.column.toDouble(), cell.row + 1.0)),
  ];

  /// Clips in world space before division, so no edge crosses the horizon.
  List<Offset> clippedWorldPolygon(Rect bounds) {
    if (BoardMetrics.enabled) BoardMetrics.polygonClips++;
    final rect = bounds.intersect(worldBounds);
    if (rect.isEmpty) return const [];
    var points = [
      rect.topLeft,
      rect.topRight,
      rect.bottomRight,
      rect.bottomLeft,
    ];
    final s = _matrix.storage;
    final sign = _denominator(_matrix, worldFocus).sign;
    final planes = <(double, double, double)>[
      (sign * s[3], sign * s[7], sign * s[15] - 1e-10),
      (
        sign * (s[0] - viewport.left * s[3]),
        sign * (s[4] - viewport.left * s[7]),
        sign * (s[12] - viewport.left * s[15]),
      ),
      (
        sign * (viewport.right * s[3] - s[0]),
        sign * (viewport.right * s[7] - s[4]),
        sign * (viewport.right * s[15] - s[12]),
      ),
      (
        sign * (s[1] - viewport.top * s[3]),
        sign * (s[5] - viewport.top * s[7]),
        sign * (s[13] - viewport.top * s[15]),
      ),
      (
        sign * (viewport.bottom * s[3] - s[1]),
        sign * (viewport.bottom * s[7] - s[5]),
        sign * (viewport.bottom * s[15] - s[13]),
      ),
    ];
    for (final (a, b, c) in planes) {
      if (points.isEmpty) break;
      double distance(Offset p) => a * p.dx + b * p.dy + c;
      final clipped = <Offset>[];
      var previous = points.last;
      var previousDistance = distance(previous);
      for (final current in points) {
        final currentDistance = distance(current);
        if ((previousDistance >= 0) != (currentDistance >= 0)) {
          clipped.add(
            previous +
                (current - previous) *
                    (previousDistance / (previousDistance - currentDistance)),
          );
        }
        if (currentDistance >= 0) clipped.add(current);
        previous = current;
        previousDistance = currentDistance;
      }
      points = clipped;
    }
    return List.unmodifiable(points);
  }

  /// Visible ground; HUD occlusion is independently applied to input.
  Path clippedCellPath(Cell cell) {
    final world = clippedWorldPolygon(
      Rect.fromLTWH(cell.column.toDouble(), cell.row.toDouble(), 1, 1),
    );
    return world.length < 3
        ? Path()
        : (Path()..addPolygon(world.map(project).toList(), true));
  }

  /// Dp per asset pixel (128 asset pixels per world cell).
  double uprightScale(Offset worldPin) => projection.uprightScale(
    const Offset(.5, .5) + (worldPin - worldFocus) / 7,
    calibrationSide * zoom,
  );

  Offset uprightPoint(Offset worldAnchor, Offset pin, Offset point) {
    final worldPin = worldAnchor + pin / 128;
    return project(worldPin) + (point - pin) * uprightScale(worldPin);
  }
}
