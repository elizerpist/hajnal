import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';

void main() {
  const perspectiveQuad = [
    Offset(.13, .19),
    Offset(.87, .19),
    Offset(.99, .78),
    Offset(.01, .78),
  ];
  const corners = [Offset.zero, Offset(1, 0), Offset(1, 1), Offset(0, 1)];

  for (final (name, projection, quad) in [
    ('2D', BoardProjection.flat(), corners),
    ('3D', BoardProjection.perspective(), perspectiveQuad),
  ]) {
    test('$name projects all corners and round-trips every visible cell', () {
      for (var i = 0; i < 4; i++) {
        expect(
          (projection.project(corners[i]) - quad[i]).distance,
          lessThan(1e-12),
        );
      }
      for (var originY = 0; originY <= 7; originY++) {
        for (var originX = 0; originX <= 7; originX++) {
          for (var y = 0; y < 7; y++) {
            for (var x = 0; x < 7; x++) {
              for (final sample in [
                const Offset(.5, .5),
                const Offset(.1, .9),
              ]) {
                final world = Offset(
                  originX + x + sample.dx,
                  originY + y + sample.dy,
                );
                final local =
                    (world - Offset(originX.toDouble(), originY.toDouble())) /
                    7;
                final rendered = projection.project(local);
                expect(
                  (projection.unproject(rendered) - local).distance,
                  lessThan(1e-10),
                );
                expect(
                  (MatrixUtils.transformPoint(projection.matrix, local) -
                          rendered)
                      .distance,
                  lessThan(1e-12),
                );
              }
            }
          }
        }
      }
    });

    test('$name shares exact edge endpoints across neighboring cells', () {
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 6; x++) {
          final left = projection.cellPolygon(x, y);
          final right = projection.cellPolygon(x + 1, y);
          expect(left[1], right[0]);
          expect(left[2], right[3]);
        }
      }
    });
  }

  test('renderer matrix mutations cannot invalidate hit testing', () {
    final projection = BoardProjection.perspective();
    final point = const Offset(.3, .7);
    final expected = projection.project(point);
    projection.matrix.setEntry(0, 3, 10);
    expect(projection.project(point), expected);
    expect((projection.unproject(expected) - point).distance, lessThan(1e-12));
  });

  test(
    '3D has perspective shortening and upright objects keep vertical scale',
    () {
      final projection = BoardProjection.perspective();
      final far = projection.cellPolygon(3, 0);
      final near = projection.cellPolygon(3, 6);
      expect(
        (far[1] - far[0]).distance,
        lessThan((near[1] - near[0]).distance),
      );
      const anchor = Offset(3 / 7, 3 / 7);
      const pin = Offset(64, 64);
      final base = projection.uprightPoint(anchor, pin, pin, 350);
      final up = projection.uprightPoint(
        anchor,
        pin,
        pin + const Offset(0, -40),
        350,
      );
      final right = projection.uprightPoint(
        anchor,
        pin,
        pin + const Offset(40, 0),
        350,
      );
      expect(base.dy - up.dy, closeTo(right.dx - base.dx, 1e-10));
      expect(base.dx, closeTo(up.dx, 1e-10));
      expect(base.dy, closeTo(right.dy, 1e-10));
      expect(projection.uprightScale(anchor, 350), greaterThan(0));
      expect(math.sqrt(math.pow(right.dx - base.dx, 2)), greaterThan(0));
    },
  );
}
