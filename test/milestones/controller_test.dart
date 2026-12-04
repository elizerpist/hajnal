import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'water_page_test.dart' show MemoryBoard, FlakyBoard;

void main() {
  test(
    'double confirmation consumes one tile and stale target refreshes',
    () async {
      final store = MemoryBoard();
      final c = WaterController(store);
      await c.refresh();
      await c.add();
      expect(c.target, const Cell(2, 3));
      await Future.wait([c.confirm(), c.confirm()]);
      expect(store.tiles, hasLength(1));
      expect(store.counts[TileType.straight], 0);
      expect(c.target, isNull);
      await c.add();
      c.select(const Cell(3, 3));
      store.tiles.add(const WaterTile(3, 3, TileType.straight, 0));
      await c.confirm();
      expect(store.tiles, hasLength(2));
      expect(store.counts[TileType.straight], 1);
      expect(c.message, isNotNull);
      await c.close();
      c.dispose();
    },
  );
  test(
    'empty stock keeps available ends visible but cannot preview or spend',
    () async {
      final store = MemoryBoard();
      final c = WaterController(store);
      await c.refresh();
      expect(c.targets.keys, contains(const Cell(2, 3)));
      c.select(const Cell(2, 3));
      expect(c.target, isNull);
      await c.add();
      expect(c.target, const Cell(2, 3));
      c.selectType(TileType.curve);
      expect(c.target, isNull);
      expect(c.targets.keys, contains(const Cell(2, 3)));
      c.select(const Cell(2, 3));
      await c.confirm();
      expect(store.tiles, isEmpty);
      expect(store.counts[TileType.straight], 1);
      await c.close();
      c.dispose();
    },
  );
  test('failed reread after a successful add asks for refresh', () async {
    final store = FlakyBoard();
    final c = WaterController(store);
    await c.refresh();
    store.failNextLoad = true;
    await c.add();
    expect(store.counts[TileType.straight], 1);
    expect(c.state, isNull);
    expect(c.message, contains('betölteni'));
    await c.refresh();
    expect(c.state!.counts[TileType.straight], 1);
    await c.close();
    c.dispose();
  });
}
