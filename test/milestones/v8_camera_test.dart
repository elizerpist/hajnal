import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';

void main() {
  test(
    'zoomed out view centers an entirely visible world and zooming in restores focus',
    () {
      BoardCamera camera(double zoom) => BoardCamera(
        viewport: const Rect.fromLTWH(0, 0, 350, 350),
        calibrationSide: 350,
        worldFocus: const Offset(.5, .5),
        viewportFocus: const Offset(175, 175),
        projection: BoardProjection.flat(),
        zoom: zoom,
      );
      final wide = camera(.5);
      expect(wide.worldFocus.dx, closeTo(7, .001));
      expect(wide.worldFocus.dy, closeTo(7, .001));
      final screen = wide.project(const Offset(6.5, 6.5));
      expect(wide.cellAt(screen), const Cell(6, 6));
      expect(camera(1).worldFocus, const Offset(.5, .5));
    },
  );
  for (final perspective in [false, true]) {
    test(
      'zoomed out world remains on the finite visible branch 3d=$perspective',
      () {
        final camera = BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 412, 892),
          calibrationSide: 380,
          worldFocus: const Offset(.5, 13.5),
          viewportFocus: const Offset(206, 379),
          projection: perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat(),
          zoom: .5,
        );
        final visible = camera.clippedWorldPolygon(camera.worldBounds);
        expect(visible.length, greaterThanOrEqualTo(3));
        final center =
            visible.reduce((a, b) => a + b) / visible.length.toDouble();
        expect(camera.tryUnproject(camera.project(center)), isNotNull);
      },
    );
  }
}
