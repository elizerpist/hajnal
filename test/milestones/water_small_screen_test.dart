import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'support/board_test_helpers.dart';
import 'water_page_test.dart' show MemoryBoard;

void main() {
  testWidgets('small screen scrolls to actions without placing a tile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(220, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = MemoryBoard();
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: WaterPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byType(WaterBoardView, skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester);
    await tester.drag(
      find.byKey(const Key('water-board')),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(store.tiles, isEmpty);
    await tester.ensureVisible(find.text('+1 lapka'));
    await tester.tap(find.text('+1 lapka'));
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester);
    expect(store.counts.values.reduce((a, b) => a + b), 1);
    await tester.ensureVisible(find.text('Lerakom a lapkát'));
    await tester.tap(find.text('Lerakom a lapkát'));
    await tester.pumpAndSettle();
    expect(store.tiles, hasLength(1));
    await waitForWaterBoard(tester, complete: true);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
