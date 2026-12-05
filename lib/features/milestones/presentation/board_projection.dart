import 'dart:math' as math;

import 'package:flutter/rendering.dart';

/// The one ground-plane transform used for painting and hit testing.
/// Input and output are normalized to the square board frame.
class BoardProjection {
  BoardProjection.flat()
    : this._(const [Offset.zero, Offset(1, 0), Offset(1, 1), Offset(0, 1)]);

  BoardProjection.perspective()
    : this._(const [
        Offset(.13, .19),
        Offset(.87, .19),
        Offset(.99, .78),
        Offset(.01, .78),
      ]);

  BoardProjection._(List<Offset> quad) : _matrix = matrixForQuad(quad) {
    _inverse = Matrix4.inverted(_matrix);
  }

  final Matrix4 _matrix;

  Matrix4 get matrix => _matrix.clone();
  late final Matrix4 _inverse;

  Offset project(Offset point) => MatrixUtils.transformPoint(_matrix, point);

  Offset unproject(Offset point) => MatrixUtils.transformPoint(_inverse, point);

  /// Corners in clockwise order, with exactly shared vertices between tiles.
  List<Offset> cellPolygon(int column, int row) => [
    project(Offset(column / 7, row / 7)),
    project(Offset((column + 1) / 7, row / 7)),
    project(Offset((column + 1) / 7, (row + 1) / 7)),
    project(Offset(column / 7, (row + 1) / 7)),
  ];

  /// Screen pixels per SVG unit at the object's normalized ground pin.
  double uprightScale(Offset groundPin, double boardSize) {
    final s = _matrix.storage;
    final w = s[3] * groundPin.dx + s[7] * groundPin.dy + s[15];
    final nx = s[0] * groundPin.dx + s[4] * groundPin.dy + s[12];
    final ny = s[1] * groundPin.dx + s[5] * groundPin.dy + s[13];
    final dx = (s[0] * w - s[3] * nx) / (w * w);
    final dy = (s[1] * w - s[3] * ny) / (w * w);
    return math.sqrt(dx * dx + dy * dy) * boardSize / (7 * 128);
  }

  /// Projects the ground pin, then draws the SVG upright at the local scale.
  /// [anchor] is the asset's top-left in normalized viewport coordinates.
  Offset uprightPoint(
    Offset anchor,
    Offset pin,
    Offset point,
    double boardSize,
  ) {
    final groundPin = anchor + pin / (7 * 128);
    return project(groundPin) * boardSize +
        (point - pin) * uprightScale(groundPin, boardSize);
  }

  static Matrix4 matrixForQuad(List<Offset> q) {
    final x0 = q[0].dx, y0 = q[0].dy;
    final x1 = q[1].dx, y1 = q[1].dy;
    final x2 = q[2].dx, y2 = q[2].dy;
    final x3 = q[3].dx, y3 = q[3].dy;
    final dx1 = x1 - x2, dx2 = x3 - x2, dx3 = x0 - x1 + x2 - x3;
    final dy1 = y1 - y2, dy2 = y3 - y2, dy3 = y0 - y1 + y2 - y3;
    var g = 0.0, h = 0.0;
    if (dx3 != 0 || dy3 != 0) {
      final determinant = dx1 * dy2 - dx2 * dy1;
      if (determinant.abs() < 1e-12) {
        throw ArgumentError('The board quadrilateral must be invertible.');
      }
      g = (dx3 * dy2 - dx2 * dy3) / determinant;
      h = (dx1 * dy3 - dx3 * dy1) / determinant;
    }
    return Matrix4.identity()
      ..setEntry(0, 0, x1 - x0 + g * x1)
      ..setEntry(0, 1, x3 - x0 + h * x3)
      ..setEntry(0, 3, x0)
      ..setEntry(1, 0, y1 - y0 + g * y1)
      ..setEntry(1, 1, y3 - y0 + h * y3)
      ..setEntry(1, 3, y0)
      ..setEntry(3, 0, g)
      ..setEntry(3, 1, h);
  }
}
