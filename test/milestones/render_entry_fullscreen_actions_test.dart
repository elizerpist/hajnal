import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _Board implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 2, TileType.curve: 1, TileType.tee: 0},
    [],
    extended: true,
    perspective: true,
    stations: const {'lookout': StationState('lookout', Cell(4, 6), 1, true)},
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'fullscreen placement controls remain enabled after camera publication',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = WaterController(_Board());
      await tester.pumpWidget(
        MaterialApp(home: WaterPage(controller: controller)),
      );
      await waitForWaterBoard(tester, complete: true);
      await tester.tap(find.byTooltip('Teljes képernyős térkép'));
      await waitForWaterBoard(tester, complete: true);
      final board = find.byType(WaterBoardView);
      final frame = tester.widget<WaterBoardView>(board).frame!;
      final target = frame.visibleTargets.firstWhere(
        (target) => target.markerVisible,
      );
      await tester.tapAt(tester.getTopLeft(board) + target.center);
      await waitForWaterBoard(tester, complete: true);
      void expectPlacementEnabled(String reason) {
        expect(controller.canPlace, isTrue);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Lerakás'),
              )
              .onPressed,
          isNotNull,
          reason: reason,
        );
      }

      expectPlacementEnabled('positive initial control');
      final origin = controller.origin;
      controller.move(1, 0);
      await waitForWaterBoard(tester, complete: true);
      expect(controller.origin.column, origin.column + 1);
      expectPlacementEnabled('camera publication must refresh action controls');
      controller.zoomIn();
      await waitForWaterBoard(tester, complete: true);
      expect(controller.zoom, 1.5);
      expectPlacementEnabled('zoom publication must refresh action controls');
      expect(controller.state!.tiles, isEmpty);
      expect(controller.state!.counts[TileType.straight], 2);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );
}
