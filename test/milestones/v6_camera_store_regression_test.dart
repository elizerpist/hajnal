import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

// Every store operation except load is a write. Fail immediately if the real
// controller tries one, while also making the number of attempted writes visible.
class _CountingStore implements MultiStationWaterBoardStore {
  int writes = 0;

  @override
  Future<WaterState> load() async => WaterState({}, []);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    writes++;
    throw StateError('Unexpected store write: ${invocation.memberName}');
  }
}

void main() {
  test('store spy detects a write attempt', () {
    final store = _CountingStore();
    expect(() => store.add(TileType.straight), throwsStateError);
    expect(store.writes, 1);
  });

  for (final fullscreen in [false, true]) {
    testWidgets('camera pairs, rapid taps and drag-off do not write: '
        '${fullscreen ? 'fullscreen' : 'compact'}', (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = _CountingStore();
      final controller = WaterController(store);
      await controller.refresh();
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: WaterPage(controller: controller),
        ),
      );
      await waitForWaterBoard(tester);
      if (fullscreen) {
        await tester.tap(find.byTooltip('Teljes képernyős térkép'));
        await tester.pumpAndSettle();
      }
      final start = controller.origin;
      expect(start, const Cell(3, 3));
      expect(store.writes, 0);

      final left = find.byTooltip('Nézet balra');
      final right = find.byTooltip('Nézet jobbra');
      final up = find.byTooltip('Nézet felfelé');
      final down = find.byTooltip('Nézet lefelé');
      final gesture = await tester.startGesture(tester.getCenter(left));
      await tester.pump();
      expect(controller.origin, start);
      await gesture.moveBy(const Offset(0, -100));
      await gesture.up();
      await tester.pump();
      expect(controller.origin, start, reason: 'drag-off cancels the tap');
      expect(store.writes, 0);

      for (var pair = 0; pair < 60; pair++) {
        final horizontal = pair.isEven;
        await tester.tap(horizontal ? left : up);
        expect(
          controller.origin,
          horizontal ? const Cell(2, 3) : const Cell(3, 2),
          reason: 'outbound tap in pair $pair is accepted exactly once',
        );
        await tester.pump();
        await tester.tap(horizontal ? right : down);
        expect(
          controller.origin,
          start,
          reason: 'return tap in pair $pair is accepted exactly once',
        );
        await tester.pump();
        expect(store.writes, 0, reason: 'camera pair $pair');
      }

      // No frame is pumped between these 16 taps. Check the synchronous
      // controller origin after each one, not only the final position.
      for (var tap = 0; tap < 16; tap++) {
        await tester.tap(tap.isEven ? left : right);
        expect(
          controller.origin,
          tap.isEven ? const Cell(2, 3) : start,
          reason: 'rapid tap $tap is accepted exactly once',
        );
        expect(store.writes, 0, reason: 'rapid tap $tap');
      }
      await tester.pump();
      expect(controller.origin, start);
      expect(store.writes, 0);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    });
  }
}
