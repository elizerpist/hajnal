import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'support/board_test_helpers.dart';
import 'water_page_test.dart' show MemoryBoard;

class RecordingController extends WaterController {
  RecordingController(super.store);
  int taps = 0;
  @override
  void selectPlaced(Cell cell) {
    taps++;
    super.selectPlaced(cell);
  }

  @override
  void select(Cell cell) {
    taps++;
    super.select(cell);
  }
}

void main() {
  testWidgets('all camera positions expose exactly 49 world-labelled cells', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = WaterController(MemoryBoard());
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester, complete: true);
    for (var y = 0; y <= WaterBoard.size - WaterBoard.viewSize; y++) {
      for (var x = 0; x <= WaterBoard.size - WaterBoard.viewSize; x++) {
        controller.move(
          x - controller.origin.column,
          y - controller.origin.row,
        );
        await tester.pump();
        final labels = tester
            .widgetList<Semantics>(find.byType(Semantics))
            .map((w) => w.properties.label)
            .whereType<String>()
            .where((s) => RegExp(r'^\d+\. sor, \d+\. oszlop,').hasMatch(s))
            .toSet();
        expect(labels, hasLength(49));
        for (var row = 1; row <= 7; row++) {
          for (var col = 1; col <= 7; col++) {
            expect(
              labels.any(
                (s) => s.startsWith('${y + row}. sor, ${x + col}. oszlop,'),
              ),
              isTrue,
            );
          }
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  testWidgets('V5 pan preserves the selected valid preview and local action', (
    tester,
  ) async {
    final controller = WaterController(MemoryBoard());
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await controller.add();
    await tester.pump();
    expect(controller.target, const Cell(5, 6));
    controller.move(4, 0);
    await tester.pump();
    expect(controller.target, const Cell(5, 6));
    expect(controller.visible(controller.target!), isFalse);
    expect(controller.canPlace, isTrue); // V5 local panel survives panning.
    controller.move(-4, 0);
    await tester.pump();
    expect(controller.canPlace, isTrue);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
  testWidgets('camera arrows step once and clipped board corners reject taps', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = RecordingController(
      MemoryBoard()..hasHistoricalRoot = false,
    );
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester, complete: true);
    final rect = tester.getRect(find.byKey(const Key('water-board')));
    await tester.tapAt(rect.topLeft + const Offset(1, 1));
    await tester.pump();
    expect(controller.taps, 0);
    await tester.tapAt(rect.center);
    await tester.pump();
    expect(controller.taps, 1);
    for (final step in [
      ('Nézet balra', const Cell(2, 3)),
      ('Nézet felfelé', const Cell(2, 2)),
      ('Nézet lefelé', const Cell(2, 3)),
      ('Nézet jobbra', const Cell(3, 3)),
    ]) {
      await tester.tap(find.byTooltip(step.$1));
      await tester.pump();
      expect(controller.origin, step.$2);
    }
    controller.move(-WaterBoard.size, -WaterBoard.size);
    await tester.pump();
    expect(controller.origin, const Cell(-3, -3));
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Nézet balra'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Nézet felfelé'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    controller.move(WaterBoard.size, WaterBoard.size);
    await tester.pump();
    final edge = WaterBoard.size - (WaterBoard.viewSize + 1) ~/ 2;
    expect(controller.origin, Cell(edge, edge));
    expect(controller.canMove(1, 0), isFalse);
    expect(controller.canMove(0, 1), isFalse);
    controller.move(1, 1);
    await tester.pump();
    expect(controller.origin, Cell(edge, edge));
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Nézet jobbra'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Nézet lefelé'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
