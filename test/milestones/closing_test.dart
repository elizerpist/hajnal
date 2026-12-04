import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'water_page_test.dart' show MemoryBoard;

void main() {
  testWidgets('closing the converged branch warns before confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = MemoryBoard();
    store.tiles.addAll([
      const WaterTile(2, 3, TileType.straight, 0),
      const WaterTile(3, 3, TileType.tee, 0),
      const WaterTile(3, 4, TileType.curve, 1),
      const WaterTile(4, 3, TileType.curve, 3),
    ]);
    store.counts[TileType.curve] = 1;
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kanyar ×1'));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(const Key('water-board')));
    await tester.tapAt(
      Offset(
        rect.left + rect.width * 4.5 / 7,
        rect.top + rect.height * 4.5 / 7,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ezzel lezárod az utolsó útvéget.'), findsOneWidget);
    expect(controller.canRotate, isFalse);
    expect(store.counts[TileType.curve], 1);
    expect(store.tiles, hasLength(4));
    await tester.ensureVisible(find.text('Lerakom a lapkát'));
    await tester.tap(find.text('Lerakom a lapkát'));
    await tester.pumpAndSettle();
    expect(store.tiles, hasLength(5));
    expect(store.counts[TileType.curve], 0);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
