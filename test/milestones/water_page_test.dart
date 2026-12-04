import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

class MemoryBoard implements WaterBoardStore {
  final counts = {for (final type in TileType.values) type: 0};
  final tiles = <WaterTile>[];
  @override
  Future<void> add(TileType type) async {
    counts[type] = counts[type]! + 1;
  }

  @override
  Future<WaterState> load() async => WaterState(Map.of(counts), List.of(tiles));
  @override
  Future<PlaceResult> place(
    int column,
    int row,
    TileType type,
    int turns,
  ) async {
    if (tiles.any((t) => t.column == column && t.row == row)) {
      return PlaceResult.occupied;
    }
    if (counts[type] == 0) return PlaceResult.empty;
    counts[type] = counts[type]! - 1;
    tiles.add(WaterTile(column, row, type, turns));
    return PlaceResult.placed;
  }
}

class FlakyBoard extends MemoryBoard {
  bool failNextLoad = false;
  @override
  Future<WaterState> load() async {
    if (failNextLoad) {
      failNextLoad = false;
      throw StateError('read failed');
    }
    return super.load();
  }
}

void main() {
  testWidgets('one tile is added and placed in the far corner', (tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = MemoryBoard();
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    expect(store.tiles, isEmpty);
    await tester.tap(find.text('+1 lapka'));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(const Key('water-board')));
    await tester.tapAt(
      Offset(rect.right - rect.width / 14, rect.bottom - rect.height / 14),
    );
    await tester.pumpAndSettle();
    expect(store.tiles.single.column, 6);
    expect(store.tiles.single.row, 6);
    expect(store.counts[TileType.straight], 0);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
  testWidgets(
    'selection, rotation and invalid placement preserve the right stock',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = MemoryBoard();
      final controller = WaterController(store);
      await tester.pumpWidget(
        MaterialApp(home: WaterPage(controller: controller)),
      );
      await tester.pumpAndSettle();
      final board = find.byKey(const Key('water-board'));
      var rect = tester.getRect(board);
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(find.text('Előbb kérj egy lapkát.'), findsOneWidget);
      await tester.tap(find.text('Kanyar ×0'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+1 lapka'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forgatás'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kanyar ×1'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<WaterTileView>(find.byType(WaterTileView))
            .where((v) => v.type == TileType.curve)
            .first
            .turns,
        1,
      );
      rect = tester.getRect(board);
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(store.tiles.single.type, TileType.curve);
      expect(store.tiles.single.turns, 1);
      await tester.tap(find.text('+1 lapka'));
      await tester.pumpAndSettle();
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(find.text('Ez a mező már foglalt.'), findsOneWidget);
      expect(store.counts[TileType.curve], 1);
      await tester.tap(find.text('Elágazás ×0'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<WaterTileView>(find.byType(WaterTileView))
            .where((v) => v.type == TileType.tee)
            .first
            .turns,
        0,
      );
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );
  testWidgets(
    'rounded-off corner is ignored and every cell has accessible coordinates',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final store = MemoryBoard();
      final controller = WaterController(store);
      await tester.pumpWidget(
        MaterialApp(home: WaterPage(controller: controller)),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('1. sor, 1. oszlop, üres'), findsOneWidget);
      expect(find.bySemanticsLabel('7. sor, 7. oszlop, üres'), findsOneWidget);
      await tester.tap(find.text('+1 lapka'));
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byKey(const Key('water-board')));
      await tester.tapAt(rect.topLeft + const Offset(1, 1));
      await tester.pumpAndSettle();
      expect(store.tiles, isEmpty);
      expect(store.counts[TileType.straight], 1);
      semantics.dispose();
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );
  testWidgets(
    'a failed reread after a successful add requires refresh before another action',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = FlakyBoard();
      final controller = WaterController(store);
      await tester.pumpWidget(
        MaterialApp(home: WaterPage(controller: controller)),
      );
      await tester.pumpAndSettle();
      store.failNextLoad = true;
      await tester.tap(find.text('+1 lapka'));
      await tester.pumpAndSettle();
      expect(store.counts[TileType.straight], 1);
      expect(find.text('+1 lapka'), findsNothing);
      await tester.tap(find.text('Újra'));
      await tester.pumpAndSettle();
      expect(find.text('Egyenes ×1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );
}
