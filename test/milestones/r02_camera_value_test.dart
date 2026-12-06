import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';

void main() {
  test(
    'camera equality follows projection, focus and HUD occlusion values',
    () {
      BoardCamera camera({
        bool perspective = false,
        double focus = 7,
        bool hud = false,
      }) => BoardCamera(
        viewport: const Rect.fromLTWH(0, 0, 350, 350),
        calibrationSide: 350,
        worldFocus: Offset(focus, 7),
        viewportFocus: const Offset(175, 175),
        projection: perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat(),
        occlusions: hud ? [const Rect.fromLTWH(0, 0, 48, 48)] : const [],
      );
      expect(camera(), camera());
      expect(camera().hashCode, camera().hashCode);
      expect(camera(), isNot(camera(perspective: true)));
      expect(camera(), isNot(camera(focus: 8)));
      expect(camera(), isNot(camera(hud: true)));
    },
  );
}
