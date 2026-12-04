import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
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
    if (!(PathRules.targets(tiles, type)[Cell(column, row)]?.contains(turns) ??
        false)) {
      return PlaceResult.invalid;
    }
    counts[type] = counts[type]! - 1;
    tiles.add(WaterTile(column, row, type, turns));
    return PlaceResult.placed;
  }

  @override
  Future<bool> reclaim(List<WaterTile> expected) async {
    if (PathRules.compatible(tiles) || expected.length != tiles.length) {
      return false;
    }
    for (final t in tiles) {
      counts[t.type] = counts[t.type]! + 1;
    }
    tiles.clear();
    return true;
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
  testWidgets(
    'preview requires explicit confirmation, both branches remain selectable',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final store = MemoryBoard();
      store.tiles.addAll([
        const WaterTile(2, 3, TileType.straight, 0),
        const WaterTile(3, 3, TileType.tee, 0),
      ]);
      store.counts[TileType.straight] = 1;
      store.counts[TileType.curve] = 2;
      final c = WaterController(store);
      await tester.pumpWidget(MaterialApp(home: WaterPage(controller: c)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kanyar ×2'));
      await tester.pumpAndSettle();
      expect(c.targets.keys.toSet(), {const Cell(4, 3), const Cell(3, 4)});
      final board = tester.getRect(find.byKey(const Key('water-board')));
      await tester.tapAt(
        Offset(
          board.left + board.width * 3.5 / 7,
          board.top + board.height * 4.5 / 7,
        ),
      );
      await tester.pumpAndSettle();
      expect(c.target, const Cell(3, 4));
      expect(store.tiles, hasLength(2));
      expect(store.counts[TileType.curve], 2);
      final alternate = find.semantics.byLabel(
        '4. sor, 5. oszlop, választható útvég',
      );
      tester.semantics.tap(alternate);
      await tester.pumpAndSettle();
      expect(c.target, const Cell(4, 3));
      final lower = find.semantics.byLabel(
        '5. sor, 4. oszlop, választható útvég',
      );
      tester.semantics.tap(lower);
      await tester.pumpAndSettle();
      expect(c.target, const Cell(3, 4));
      await tester.ensureVisible(find.text('Forgatás'));
      await tester.tap(find.text('Forgatás'));
      await tester.pumpAndSettle();
      expect(c.turns, 1);
      await tester.tap(find.text('Lerakom a lapkát'));
      await tester.pumpAndSettle();
      expect(store.tiles.last.turns, 1);
      expect(store.counts[TileType.curve], 1);
      expect(c.target, isNull);
      expect(c.targets.containsKey(const Cell(4, 3)), isTrue);
      semantics.dispose();
      await tester.pumpWidget(const SizedBox());
      await c.close();
      c.dispose();
    },
  );
  testWidgets('first tile auto previews, semantics and tap do not persist', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    final store = MemoryBoard();
    final c = WaterController(store);
    await tester.pumpWidget(MaterialApp(home: WaterPage(controller: c)));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('4. sor, 2. oszlop, kilátó'), findsOneWidget);
    await tester.tap(find.text('+1 lapka'));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('4. sor, 3. oszlop, előnézet'),
      findsOneWidget,
    );
    tester.semantics.tap(find.semantics.byLabel('4. sor, 3. oszlop, előnézet'));
    await tester.pumpAndSettle();
    expect(store.tiles, isEmpty);
    await tester.ensureVisible(find.text('Lerakom a lapkát'));
    await tester.tap(find.text('Lerakom a lapkát'));
    await tester.pumpAndSettle();
    expect(store.tiles.single.column, 2);
    expect(store.tiles.single.row, 3);
    expect(store.counts[TileType.straight], 0);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox());
    await c.close();
    c.dispose();
  });
  testWidgets('load failure offers retry', (tester) async {
    final store = FlakyBoard()..failNextLoad = true;
    final c = WaterController(store);
    await tester.pumpWidget(MaterialApp(home: WaterPage(controller: c)));
    await tester.pumpAndSettle();
    expect(find.text('Újra'), findsOneWidget);
    await tester.tap(find.text('Újra'));
    await tester.pumpAndSettle();
    expect(find.text('+1 lapka'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await c.close();
    c.dispose();
  });
}
