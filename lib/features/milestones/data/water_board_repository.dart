import '../application/board_diagnostics.dart';
import 'dart:math';
import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart' hide WaterTile;
import '../application/water_board_store.dart';
import '../domain/forest_choice.dart';
import '../domain/milestone_definition.dart';
import '../domain/path_rules.dart';
import '../domain/water_board.dart';

class WaterBoardRepository implements MultiStationWaterBoardStore {
  WaterBoardRepository(this._db, {int Function(int)? choose})
    : _choose = choose ?? Random().nextInt;
  final int Function(int) _choose;
  final HajnalDatabase _db;

  static MilestoneDefinition _definition(String key) =>
      stationDefinitions[key] ?? (throw ArgumentError.value(key, 'stationKey'));

  static List<CinemaFootprint> _footprints(WaterState state) => [
    for (final station in state.stations.values)
      CinemaFootprint(station.anchor, station.size, key: station.key),
  ];

  @override
  Future<WaterState> load() => _db.transaction(_load);

  Future<WaterState> _load() async {
    final inventory = await _db.select(_db.waterInventory).get();
    final tiles = await _db.select(_db.waterTiles).get();
    final milestones = await _db.select(_db.waterMilestones).get();
    final rewards = await _db.select(_db.waterRewards).get();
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
            variantId: tile.variantId,
            visualSeed: tile.visualSeed,
            artVersion: tile.artVersion,
          ),
      ],
      stations: {
        for (final station in milestones)
          station.key: StationState(
            station.key,
            Cell(station.column, station.row),
            station.size,
            station.reached,
          ),
      },
      earnedRewards: {for (final reward in rewards) reward.key},
      shownRewards: {
        for (final reward in rewards)
          if (reward.shown) reward.key,
      },
      perspective: game.perspective,
      extended: game.tileEngine == 'extended',
      boardSeed: game.boardSeed,
      placementSerial: game.placementSerial,
      revision: game.revision,
      showStationCards: game.showStationCards,
      legacyRecoveryRequired: game.legacyRecoveryRequired,
    );
  }

  Future<void> _bump({bool placement = false}) async {
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      WaterGameCompanion.custom(
        revision: _db.waterGame.revision + const Constant(1),
        placementSerial: placement
            ? _db.waterGame.placementSerial + const Constant(1)
            : null,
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
  }) async {
    final trace = BoardDiagnostics.current;
    final op = BoardDiagnostics.currentOperation;
    trace?.event('db', 'transaction_begin', op: op);
    try {
      return await _db.transaction(() async {
        if (column < 0 ||
            column >= WaterBoard.size ||
            row < 0 ||
            row >= WaterBoard.size ||
            turns < 0 ||
            turns > 3) {
          throw ArgumentError('Invalid tile');
        }
        final current = await _load();
        if (current.lookout == null || current.legacyRecoveryRequired) {
          return PlaceResult.invalid;
        }
        final cell = Cell(column, row);
        final footprints = _footprints(current);
        if (current.tiles.any((t) => t.column == column && t.row == row) ||
            footprints.any((station) => station.cells.contains(cell))) {
          return PlaceResult.occupied;
        }
        if (expectedRevision != null && current.revision != expectedRevision) {
          return PlaceResult.invalid;
        }
        final stock = await (_db.select(
          _db.waterInventory,
        )..where((t) => t.type.equals(type.name))).get();
        if (stock.isEmpty || stock.single.count == 0) return PlaceResult.empty;
        final valid = PathRules.targets(
          current.tiles,
          type,
          stations: footprints,
        )[cell];
        if (valid == null ||
            !valid.any(
              (t) => PathRules.mask(type, t) == PathRules.mask(type, turns),
            )) {
          return PlaceResult.invalid;
        }
        final choice = ForestChoice.placement(
          current.boardSeed,
          current.placementSerial + 1,
          column,
          row,
          type,
        );
        await _db
            .into(_db.waterTiles)
            .insert(
              WaterTilesCompanion.insert(
                column: column,
                row: row,
                type: type.name,
                turns: turns,
                variantId: choice.variantId,
                visualSeed: choice.seed,
                artVersion: const Value(ForestChoice.artVersion),
              ),
            );
        await (_db.update(
          _db.waterInventory,
        )..where((t) => t.type.equals(type.name))).write(
          WaterInventoryCompanion(count: Value(stock.single.count - 1)),
        );
        trace?.event('db', 'reachability_begin', op: op);
        await _refreshReachability();
        trace?.event('db', 'reachability_end', op: op);
        await _bump(placement: true);
        return PlaceResult.placed;
      });
    } finally {
      trace?.event('db', 'transaction_end', op: op);
    }
  }

  @override
  Future<bool> reclaim(List<WaterTile> expected) => _db.transaction(() async {
    final state = await _load();
    final actual = state.tiles;
    String key(WaterTile t) =>
        '${t.column},${t.row},${t.type.name},${t.turns},${t.variantId},${t.visualSeed},${t.artVersion}';
    final before = expected.map(key).toList()..sort();
    final now = actual.map(key).toList()..sort();
    if (before.join('|') != now.join('|') || !state.legacyRecoveryRequired) {
      return false;
    }
    for (final tile in actual) {
      await add(tile.type);
    }
    await _db.delete(_db.waterTiles).go();
    await _db.delete(_db.waterMilestones).go();
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      const WaterGameCompanion(legacyRecoveryRequired: Value(false)),
    );
    await _bump();
    return true;
  });

  Future<Cell?> _deploy(
    String stationKey,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    bool strictRevision = false,
    TileType? previewType,
    int? previewTurns,
  }) => _db.transaction(() async {
    final definition = _definition(stationKey);
    if (!definition.allowedSizes.contains(size)) {
      throw ArgumentError.value(size, 'size');
    }
    final state = await _load();
    final existing = state.stations[stationKey];
    if (existing != null) return existing.anchor;
    if (state.legacyRecoveryRequired ||
        (definition.role != StationRole.root && state.lookout == null)) {
      return null;
    }
    if (expectedRevision != null &&
        state.revision != expectedRevision &&
        (strictRevision || state.stations.isEmpty)) {
      throw StateError('The board changed before deployment');
    }
    var validPreview = preview;
    if (preview != null && previewType != null) {
      final valid = PathRules.targets(
        state.tiles,
        previewType,
        stations: _footprints(state),
      )[preview];
      if ((state.counts[previewType] ?? 0) <= 0 ||
          valid == null ||
          (previewTurns != null && !valid.contains(previewTurns))) {
        validPreview = null;
      }
    }
    final options = definition.role == StationRole.root
        ? PathRules.rootCandidates(
            state.tiles,
            size: size,
            stations: _footprints(state),
          )
        : PathRules.cinemaCandidates(
            state.tiles,
            preview: validPreview,
            milestone: definition,
            size: size,
            stations: _footprints(state),
          );
    if (options.isEmpty) return null;
    final cell = options[_choose(options.length)];
    await _db
        .into(_db.waterMilestones)
        .insert(
          WaterMilestonesCompanion.insert(
            key: definition.key,
            column: cell.column,
            row: cell.row,
            size: Value(size),
          ),
        );
    await _refreshReachability();
    await _bump();
    return cell;
  });

  @override
  Future<Cell?> deploy(Cell? preview, {int? expectedRevision, int size = 1}) =>
      _deploy(
        gardenCinema.key,
        preview,
        expectedRevision: expectedRevision,
        size: size,
        strictRevision: true,
      );

  @override
  Future<Cell?> deployStation(
    String stationKey,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  }) => _deploy(
    stationKey,
    preview,
    expectedRevision: expectedRevision,
    size: size,
    previewType: previewType,
    previewTurns: previewTurns,
  );

  @override
  Future<bool> reset(int expectedRevision) => _db.transaction(() async {
    final state = await _load();
    if (state.revision != expectedRevision) return false;
    for (final tile in state.tiles) {
      await add(tile.type);
    }
    await _db.delete(_db.waterTiles).go();
    await _db.delete(_db.waterMilestones).go();
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      const WaterGameCompanion(legacyRecoveryRequired: Value(false)),
    );
    await _bump();
    return true;
  });

  Future<void> _refreshReachability() async {
    final state = await _load();
    final reached = PathRules.network(
      state.tiles,
      stations: _footprints(state),
    ).reachedStationKeys;
    for (final station in state.stations.values) {
      final active = reached.contains(station.key);
      if (active != station.reached) {
        await (_db.update(_db.waterMilestones)
              ..where((t) => t.key.equals(station.key)))
            .write(WaterMilestonesCompanion(reached: Value(active)));
      }
      if (active) {
        for (final reward in _definition(station.key).rewardKeys) {
          await _db
              .into(_db.waterRewards)
              .insert(
                WaterRewardsCompanion.insert(key: reward),
                mode: InsertMode.insertOrIgnore,
              );
        }
      }
    }
  }

  @override
  Future<bool> deletePlaced(
    PlacedSelection selection, {
    required int expectedRevision,
  }) => _db.transaction(() async {
    final state = await _load();
    if (state.revision != expectedRevision) return false;
    final road = selection.road;
    final station = selection.station;
    if (road != null) {
      final actual = state.tiles
          .where((t) => t.column == road.column && t.row == road.row)
          .firstOrNull;
      if (actual == null ||
          actual.type != road.type ||
          actual.turns != road.turns ||
          actual.variantId != road.variantId ||
          actual.visualSeed != road.visualSeed ||
          actual.artVersion != road.artVersion) {
        return false;
      }
      await (_db.delete(_db.waterTiles)..where(
            (t) => t.column.equals(road.column) & t.row.equals(road.row),
          ))
          .go();
      await add(road.type);
    } else if (station != null) {
      final actual = state.stations[station.key];
      if (actual == null ||
          actual.anchor != station.anchor ||
          actual.size != station.size) {
        return false;
      }
      await (_db.delete(
        _db.waterMilestones,
      )..where((t) => t.key.equals(station.key))).go();
    } else {
      return false;
    }
    await _refreshReachability();
    await _bump();
    return true;
  });

  @override
  Future<void> setStationCardsVisible(bool visible) async {
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      WaterGameCompanion(showStationCards: Value(visible)),
    );
  }

  @override
  Future<void> markRewardShown() =>
      markNamedRewardShown(gardenCinema.rewardKey);

  @override
  Future<void> markNamedRewardShown(String? rewardKey) async {
    if (rewardKey == null) return;
    await (_db.update(_db.waterRewards)..where((t) => t.key.equals(rewardKey)))
        .write(const WaterRewardsCompanion(shown: Value(true)));
  }

  @override
  Future<void> setPerspective(bool perspective) async {
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      WaterGameCompanion(perspective: Value(perspective)),
    );
  }

  @override
  Future<void> setTileEngine(bool extended) async {
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      WaterGameCompanion(tileEngine: Value(extended ? 'extended' : 'basic')),
    );
  }
}
