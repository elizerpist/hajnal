import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart' hide WaterTile;
import '../application/water_board_store.dart';
import '../domain/water_board.dart';
import '../domain/path_rules.dart';

class WaterBoardRepository implements WaterBoardStore {
  WaterBoardRepository(this._db);
  final HajnalDatabase _db;
  @override
  Future<WaterState> load() async {
    final inventory = await _db.select(_db.waterInventory).get();
    final tiles = await _db.select(_db.waterTiles).get();
    return WaterState(
      {
        for (final type in TileType.values)
          type:
              inventory.where((x) => x.type == type.name).firstOrNull?.count ??
              0,
      },
      [
        for (final tile in tiles)
          WaterTile(
            tile.column,
            tile.row,
            TileType.values.byName(tile.type),
            tile.turns,
          ),
      ],
    );
  }

  @override
  Future<void> add(TileType type) => _db.transaction(() async {
    final rows = await (_db.select(
      _db.waterInventory,
    )..where((t) => t.type.equals(type.name))).get();
    if (rows.isEmpty) {
      await _db
          .into(_db.waterInventory)
          .insert(
            WaterInventoryCompanion.insert(
              type: type.name,
              count: const Value(1),
            ),
          );
    } else {
      await (_db.update(_db.waterInventory)
            ..where((t) => t.type.equals(type.name)))
          .write(WaterInventoryCompanion(count: Value(rows.single.count + 1)));
    }
  });
  @override
  Future<PlaceResult> place(int column, int row, TileType type, int turns) =>
      _db.transaction(() async {
        if (column < 0 ||
            column >= WaterBoard.size ||
            row < 0 ||
            row >= WaterBoard.size ||
            turns < 0 ||
            turns > 3) {
          throw ArgumentError('Invalid tile');
        }
        final occupied = await (_db.select(
          _db.waterTiles,
        )..where((t) => t.column.equals(column) & t.row.equals(row))).get();
        if (occupied.isNotEmpty) return PlaceResult.occupied;
        final stock = await (_db.select(
          _db.waterInventory,
        )..where((t) => t.type.equals(type.name))).get();
        if (stock.isEmpty || stock.single.count == 0) return PlaceResult.empty;
        final current = await load();
        final valid = PathRules.targets(current.tiles, type)[Cell(column, row)];
        if (valid == null ||
            !valid.any(
              (t) => PathRules.mask(type, t) == PathRules.mask(type, turns),
            )) {
          return PlaceResult.invalid;
        }
        await _db
            .into(_db.waterTiles)
            .insert(
              WaterTilesCompanion.insert(
                column: column,
                row: row,
                type: type.name,
                turns: turns,
              ),
            );
        await (_db.update(
          _db.waterInventory,
        )..where((t) => t.type.equals(type.name))).write(
          WaterInventoryCompanion(count: Value(stock.single.count - 1)),
        );
        return PlaceResult.placed;
      });

  @override
  Future<bool> reclaim(List<WaterTile> expected) => _db.transaction(() async {
    final actual = (await load()).tiles;
    String key(WaterTile t) => '${t.column},${t.row},${t.type.name},${t.turns}';
    final before = expected.map(key).toList()..sort();
    final now = actual.map(key).toList()..sort();
    if (before.join('|') != now.join('|') || PathRules.compatible(actual)) {
      return false;
    }
    for (final type in TileType.values) {
      final amount = actual.where((t) => t.type == type).length;
      for (var i = 0; i < amount; i++) {
        await add(type);
      }
    }
    await _db.delete(_db.waterTiles).go();
    return true;
  });
}
