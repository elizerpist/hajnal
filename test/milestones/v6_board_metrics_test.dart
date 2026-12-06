import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';
import 'water_page_test.dart' show MemoryBoard;

class _EmptyStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState({}, []);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DenseStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState({}, [
    for (var i = 0; i < 50; i++)
      WaterTile(
        i % 10,
        i ~/ 10,
        TileType.straight,
        0,
        variantId: 'straight_meadow',
      ),
  ], extended: true);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('camera frame and nearby card use observable cheap path', () async {
    final controller = WaterController(_EmptyStore());
    await controller.refresh();
    BoardMetrics.enabled = true;
    BoardMetrics.reset();
    addTearDown(() => BoardMetrics.enabled = false);
    BoardFrame.capture(controller, 380);
    expect(BoardMetrics.snapshots, 1);
    expect(BoardMetrics.polygonClips, greaterThan(0));
    final cards = placeStationCards(
      side: 380,
      radius: BorderRadius.zero,
      obstacles: const [],
      roads: const [],
      specs: const [StationCardSpec('x', Offset(190, 190), 'x', true, 'x')],
    );
    expect(cards, hasLength(1));
    expect(BoardMetrics.cardFallbacks, 0);
    controller.dispose();
  });

  testWidgets('camera movement does not rebuild or prepare world assets', (
    tester,
  ) async {
    final controller = WaterController(MemoryBoard());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await waitForWaterBoard(tester);
    await tester.pumpAndSettle();
    BoardMetrics.enabled = true;
    BoardMetrics.reset();
    addTearDown(() => BoardMetrics.enabled = false);
    controller.move(1, 0);
    await tester.pump();
    controller.zoomIn();
    await tester.pump();
    expect(BoardMetrics.snapshots, 2);
    expect(BoardMetrics.worldBuilds, 0);
    expect(BoardMetrics.imagePreparations, 0);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  testWidgets('50 tiles do not trigger scene preparation on camera changes', (
    tester,
  ) async {
    ForestCatalog.invalidate();
    final controller = WaterController(_DenseStore());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await waitForWaterBoard(tester);
    BoardMetrics.enabled = true;
    BoardMetrics.reset();
    addTearDown(() => BoardMetrics.enabled = false);
    for (var i = 0; i < 5; i++) {
      controller.move(1, 0);
      await tester.pump();
      controller.zoomIn();
      await tester.pump();
    }
    expect(BoardMetrics.worldBuilds, 0);
    expect(BoardMetrics.imagePreparations, 0);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
