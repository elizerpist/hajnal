import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'support/board_test_helpers.dart';
import 'water_page_test.dart' show MemoryBoard;

class DelayedResetBoard extends MemoryBoard {
  final afterReset = Completer<void>();
  bool waitForReload = false;
  @override
  Future<bool> reset(int expectedRevision) async {
    final ok = await super.reset(expectedRevision);
    waitForReload = ok;
    return ok;
  }

  @override
  Future<WaterState> load() async {
    if (waitForReload) {
      waitForReload = false;
      await afterReset.future;
    }
    return super.load();
  }
}

void main() {
  testWidgets('deployment waits for the reset state to finish loading', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = DelayedResetBoard();
    store.tiles.add(const WaterTile(5, 6, TileType.straight, 0));
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pálya visszaállítása'));
    await tester.pump();
    final button = find.widgetWithText(OutlinedButton, 'Kertmozi lerakása');
    await tester.dragFrom(const Offset(8, 714), const Offset(0, -417));
    await tester.pumpAndSettle();
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(892));
    expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
    store.afterReset.complete();
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester);
    expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
    final root = find.widgetWithText(OutlinedButton, 'Kilátó lerakása');
    expect(tester.widget<OutlinedButton>(root).onPressed, isNotNull);
    await tester.ensureVisible(root);
    await tester.tap(root);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1×1'));
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester);
    expect(tester.widget<OutlinedButton>(button).onPressed, isNotNull);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1×1'));
    await tester.pumpAndSettle();
    expect(store.cinema, isNotNull);
    await waitForWaterBoard(tester, complete: true);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
