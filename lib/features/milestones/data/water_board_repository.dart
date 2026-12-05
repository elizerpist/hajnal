import 'dart:math';
import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart' hide WaterTile;
import '../application/water_board_store.dart';
import '../domain/water_board.dart';
import '../domain/path_rules.dart';
import '../domain/milestone_definition.dart';

class WaterBoardRepository implements WaterBoardStore {
  WaterBoardRepository(this._db, {int Function(int)? choose})
    : _choose = choose ?? Random().nextInt;
  final int Function(int) _choose;
  final HajnalDatabase _db;
  @override
  Future<WaterState> load() => _db.transaction(_load);

  Future<WaterState> _load() async {
    final inventory = await _db.select(_db.waterInventory).get();
    final tiles = await _db.select(_db.waterTiles).get();
    final milestone = await (_db.select(
      _db.waterMilestones,
    )..where((t) => t.key.equals(gardenCinema.key))).getSingleOrNull();
    final reward = await (_db.select(
      _db.waterRewards,
    )..where((t) => t.key.equals(gardenCinema.rewardKey))).getSingleOrNull();
    final game = await (_db.select(
      _db.waterGame,
    )..where((t) => t.id.equals(1))).getSingle();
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
      cinema: milestone == null ? null : Cell(milestone.column, milestone.row),
      cinemaSize: milestone?.size ?? 1,
      perspective: game.perspective,
      reached: milestone?.reached ?? false,
      rewardEarned: reward != null,
      rewardShown: reward?.shown ?? false,
      revision: game.revision,
    );
  }

  Future<void> _bump() async {
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      WaterGameCompanion.custom(
        revision: _db.waterGame.revision + const Constant(1),
      ),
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
  Future<PlaceResult> place(
    int column,
    int row,
    TileType type,
    int turns, {
    int? expectedRevision,
  }) => _db.transaction(() async {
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
    final current = await load();
    if (expectedRevision != null && current.revision != expectedRevision) {
      return PlaceResult.invalid;
    }
    if (current.cinema != null &&
        CinemaFootprint(
          current.cinema!,
          current.cinemaSize,
        ).cells.contains(Cell(column, row))) {
      return PlaceResult.occupied;
    }
    final stock = await (_db.select(
      _db.waterInventory,
    )..where((t) => t.type.equals(type.name))).get();
    if (stock.isEmpty || stock.single.count == 0) return PlaceResult.empty;
    final valid = PathRules.targets(
      current.tiles,
      type,
      cinema: current.cinema,
      cinemaSize: current.cinemaSize,
    )[Cell(column, row)];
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
    await (_db.update(_db.waterInventory)
          ..where((t) => t.type.equals(type.name)))
        .write(WaterInventoryCompanion(count: Value(stock.single.count - 1)));
    final cinema = current.cinema;
    final added = WaterTile(column, row, type, turns);
    if (cinema != null &&
        !current.reached &&
        PathRules.arrives(
          [...current.tiles, added],
          cinema,
          cinemaSize: current.cinemaSize,
        )) {
      await (_db.update(_db.waterMilestones)
            ..where((t) => t.key.equals(gardenCinema.key)))
          .write(const WaterMilestonesCompanion(reached: Value(true)));
      await _db
          .into(_db.waterRewards)
          .insert(
            WaterRewardsCompanion.insert(key: gardenCinema.rewardKey),
            mode: InsertMode.insertOrIgnore,
          );
    }
    await _bump();
    return PlaceResult.placed;
  });

  @override
  Future<bool> reclaim(List<WaterTile> expected) => _db.transaction(() async {
    final state = await load();
    final actual = state.tiles;
    String key(WaterTile t) => '${t.column},${t.row},${t.type.name},${t.turns}';
    final before = expected.map(key).toList()..sort();
    final now = actual.map(key).toList()..sort();
    if (before.join('|') != now.join('|') ||
        PathRules.compatible(
          actual,
          cinema: state.cinema,
          cinemaSize: state.cinemaSize,
        )) {
      return false;
    }
    for (final type in TileType.values) {
      final amount = actual.where((t) => t.type == type).length;
      for (var i = 0; i < amount; i++) {
        await add(type);
      }
    }
    await _db.delete(_db.waterTiles).go();
    await _bump();
    return true;
  });

  @override
  Future<Cell?> deploy(Cell? preview, {int? expectedRevision, int size = 1}) =>
      _db.transaction(() async {
        final state = await load();
        if (state.cinema != null) return state.cinema;
        if (expectedRevision != null && state.revision != expectedRevision) {
          throw StateError('The board changed before deployment');
        }
        final options = PathRules.cinemaCandidates(
          state.tiles,
          preview: preview,
          milestone: gardenCinema,
          size: size,
        );
        if (options.isEmpty) return null;
        final cell = options[_choose(options.length)];
        await _db
            .into(_db.waterMilestones)
            .insert(
              WaterMilestonesCompanion.insert(
                key: gardenCinema.key,
                column: cell.column,
                row: cell.row,
                size: Value(size),
              ),
            );
        await _bump();
        return cell;
      });

  @override
  Future<bool> reset(int expectedRevision) => _db.transaction(() async {
    final state = await load();
    if (state.revision != expectedRevision) return false;
    for (final tile in state.tiles) {
      await add(tile.type);
    }
    await _db.delete(_db.waterTiles).go();
    await _db.delete(_db.waterMilestones).go();
    await _bump();
    return true;
  });

  @override
  Future<void> markRewardShown() async {
    await (_db.update(_db.waterRewards)
          ..where((t) => t.key.equals(gardenCinema.rewardKey)))
        .write(const WaterRewardsCompanion(shown: Value(true)));
  }

  @override
  Future<void> setPerspective(bool perspective) async {
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      WaterGameCompanion(perspective: Value(perspective)),
    );
  }
}
