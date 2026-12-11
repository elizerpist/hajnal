import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/forest_world_preparer.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

import 'support/osveny_fixture.dart';

void main() {
  test(
    'camera publication updates matching frame and wakes exact-frame consumers',
    () async {
      final controller = WaterController(OsvenyMemoryStore(osvenyFixture(8)));
      await controller.refresh();
      final preparer = ForestWorldPreparer();
      var notifications = 0;
      preparer.addListener(() => notifications++);
      void publish({bool usable = true, double side = 412}) => preparer.publish(
        BoardFrame.capture(controller, side),
        MapArtworkTheme.classic,
        controller.cameraChanges.value,
        controller.diagnosticState()['editRevision'] as int,
        usable: usable,
      );
      publish();
      expect(notifications, 1);
      expect(preparer.matches(controller, MapArtworkTheme.classic), isTrue);
      final before = controller.origin;
      controller.move(1, 0);
      expect(controller.origin.column, before.column + 1);
      expect(preparer.matches(controller, MapArtworkTheme.classic), isFalse);
      publish();
      expect(preparer.matches(controller, MapArtworkTheme.classic), isTrue);
      expect(notifications, 2, reason: 'exact-frame consumers must re-enable');
      controller.zoomIn();
      expect(preparer.matches(controller, MapArtworkTheme.classic), isFalse);
      publish();
      expect(preparer.matches(controller, MapArtworkTheme.classic), isTrue);
      expect(notifications, 3);

      publish(side: 500);
      expect(
        notifications,
        4,
        reason: 'layout changes also publish a new camera',
      );
      expect(preparer.matches(controller, MapArtworkTheme.classic), isTrue);

      // Losing a usable scene and regaining it must still update actual controls.
      publish(usable: false);
      expect(preparer.matches(controller, MapArtworkTheme.classic), isFalse);
      expect(notifications, 5);
      publish();
      expect(preparer.matches(controller, MapArtworkTheme.classic), isTrue);
      expect(notifications, 6);
      preparer.dispose();
      await controller.close();
      controller.dispose();
    },
  );
}
