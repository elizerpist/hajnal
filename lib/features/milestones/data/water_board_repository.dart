import '../application/board_diagnostics.dart';
import 'dart:math';
import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart' hide WaterTile;
import '../application/water_board_store.dart';
import '../domain/forest_choice.dart';
import '../domain/milestone_definition.dart';
import '../domain/path_rules.dart';
import '../domain/water_board.dart';

class WaterBoardRepository
    implements
        MultiStationWaterBoardStore,
        RevisionedPlacementStore,
        RevisionedBoardMutationStore {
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
    BoardDiagnostics.current?.event(
      'db',
      'full_board_read',
      op: BoardDiagnostics.currentOperation,
    );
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

  // The persisted revision establishes whether the supplied snapshot can be
  // used. Read the mutable topology and stock inside this transaction.
  Future<WaterState?> _commandState(WaterState? base) async {
    if (base == null) return _load();
    final game = await (_db.select(
      _db.waterGame,
    )..where((t) => t.id.equals(1))).getSingle();
    if (game.revision != base.revision) return null;
    final inventory = await _db.select(_db.waterInventory).get();
    final tiles = await _db.select(_db.waterTiles).get();
    final milestones = await _db.select(_db.waterMilestones).get();
    return base.copyWith(
      counts: {
        for (final type in TileType.values)
          type:
              inventory.where((x) => x.type == type.name).firstOrNull?.count ??
              0,
      },
      tiles: [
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
      perspective: game.perspective,
      extended: game.tileEngine == 'extended',
      placementSerial: game.placementSerial,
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
  Future<void> add(TileType type) async {
    final trace = BoardDiagnostics.current;
    final op = BoardDiagnostics.currentOperation;
    trace?.event('db', 'transaction_begin', op: op, data: {'type': type.name});
    try {
      await _db.transaction(() => _addStock(type));
      trace?.event('db', 'transaction_end', op: op, data: {'type': type.name});
    } catch (_) {
      trace?.event(
        'db',
        'transaction_error',
        op: op,
        data: {'type': type.name},
      );
      rethrow;
    }
  }

  Future<void> _addStock(TileType type) async {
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
  }

  @override
  Future<PlaceResult> place(
    int column,
    int row,
    TileType type,
    int turns, {
    int? expectedRevision,
  }) async => (await placeRevisioned(
    column,
    row,
    type,
    turns,
    expectedRevision: expectedRevision,
  )).result;

  @override
  Future<PlacementCommit> placeRevisioned(
    int column,
    int row,
    TileType type,
    int turns, {
    int? expectedRevision,
    WaterState? base,
  }) async {
    final trace = BoardDiagnostics.current;
    final op = BoardDiagnostics.currentOperation;
    void stage(String name) => trace?.event('db', name, op: op);
    stage('transaction_begin');
    try {
      return await _db.transaction(() async {
        stage('transaction_enter');
        if (column < 0 ||
            column >= WaterBoard.size ||
            row < 0 ||
            row >= WaterBoard.size ||
            turns < 0 ||
            turns > 3) {
          throw ArgumentError('Invalid tile');
        }
        // Read topology once; the same snapshot drives validation and reachability.
        stage('command_read_begin');
        final current = await _commandState(base);
        stage('command_read_end');
        if (current == null) {
          return PlacementCommit(PlaceResult.invalid, base!.revision, null);
        }
        PlacementCommit rejected(PlaceResult result) =>
            PlacementCommit(result, current.revision, null);
        if (expectedRevision != null && current.revision != expectedRevision) {
          return rejected(PlaceResult.invalid);
        }
        if (current.lookout == null || current.legacyRecoveryRequired) {
          return rejected(PlaceResult.invalid);
        }
        stage('rules_begin');
        final cell = Cell(column, row);
        final footprints = _footprints(current);
        if (current.roadOwners.containsKey(cell) ||
            footprints.any((station) => station.cells.contains(cell))) {
          return rejected(PlaceResult.occupied);
        }
        final stock = current.counts[type] ?? 0;
        if (stock == 0) return rejected(PlaceResult.empty);
        final valid = PathRules.targets(
          current.tiles,
          type,
          stations: footprints,
        )[cell];
        if (valid == null ||
            !valid.any(
              (t) => PathRules.mask(type, t) == PathRules.mask(type, turns),
            )) {
          return rejected(PlaceResult.invalid);
        }
        stage('rules_end');
        final choice = ForestChoice.placement(
          current.boardSeed,
          current.placementSerial + 1,
          column,
          row,
          type,
        );
        final tile = WaterTile(
          column,
          row,
          type,
          turns,
          variantId: choice.variantId,
          visualSeed: choice.seed,
          artVersion: ForestChoice.artVersion,
        );
        stage('tile_write_begin');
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
        stage('tile_write_end');
        stage('stock_write_begin');
        await (_db.update(_db.waterInventory)
              ..where((t) => t.type.equals(type.name)))
            .write(WaterInventoryCompanion(count: Value(stock - 1)));
        stage('stock_write_end');
        var next = current.copyWith(
          tiles: [...current.tiles, tile],
          counts: {...current.counts, type: stock - 1},
          revision: current.revision + 1,
          placementSerial: current.placementSerial + 1,
        );
        trace?.event('db', 'reachability_begin', op: op);
        next = await _refreshReachability(next);
        trace?.event('db', 'reachability_end', op: op);
        stage('revision_write_begin');
        await _bump(placement: true);
        stage('revision_write_end');
        return PlacementCommit(PlaceResult.placed, current.revision, next);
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
      await _addStock(tile.type);
    }
    await _db.delete(_db.waterTiles).go();
    await _db.delete(_db.waterMilestones).go();
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      const WaterGameCompanion(legacyRecoveryRequired: Value(false)),
    );
    await _bump();
    return true;
  });

  Future<StationDeploymentResult> _deploy(
    String stationKey,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
    WaterState? base,
  }) async {
    final trace = BoardDiagnostics.current;
    final op = BoardDiagnostics.currentOperation;
    void stage(String name) => trace?.event('db', name, op: op);
    StationDeploymentResult reject(
      StationDeploymentFailure reason, {
      WaterState? state,
    }) {
      trace?.event(
        'db',
        'deployment_rejected',
        op: op,
        data: {
          'freeCells': null,
          'freeFootprints': null,
          'inBoardPorts': null,
          'geometryCompatible': null,
          'distanceMatched': null,
          'fallback': null,
          'rejectedReason': reason.name,
        },
      );
      return StationDeploymentResult(
        false,
        state?.revision ?? base?.revision ?? expectedRevision ?? 0,
        null,
        failure: reason,
      );
    }

    stage('transaction_begin');
    try {
      return await _db.transaction(() async {
        stage('transaction_enter');
        final definition = stationDefinitions[stationKey];
        if (definition == null || !definition.allowedSizes.contains(size)) {
          return reject(
            definition == null
                ? StationDeploymentFailure.unknownStation
                : StationDeploymentFailure.invalidSize,
          );
        }
        stage('command_read_begin');
        final state = await _commandState(base);
        stage('command_read_end');
        if (state == null) {
          return reject(StationDeploymentFailure.staleRevision);
        }
        if (expectedRevision != null && state.revision != expectedRevision) {
          return reject(StationDeploymentFailure.staleRevision, state: state);
        }
        final existing = state.stations[stationKey];
        if (existing != null) {
          return StationDeploymentResult(
            true,
            state.revision,
            state,
            cell: existing.anchor,
          );
        }
        if (state.legacyRecoveryRequired ||
            (definition.role != StationRole.root && state.lookout == null)) {
          return reject(
            state.legacyRecoveryRequired
                ? StationDeploymentFailure.recoveryRequired
                : StationDeploymentFailure.missingRoot,
            state: state,
          );
        }
        stage('target_validation_begin');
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
        stage('target_validation_end');
        stage('candidates_begin');
        final scan = PathRules.stationCandidates(
          state.tiles,
          preview: validPreview,
          milestone: definition,
          size: size,
          stations: _footprints(state),
        );
        final fit = scan.availability;
        trace?.event(
          'db',
          'candidates_end',
          op: op,
          data: {
            'count': scan.options.length,
            'freeCells': fit.freeCells,
            'freeFootprints': fit.freeFootprints,
            'inBoardPorts': fit.inBoardPorts,
            'geometryCompatible': fit.geometryCompatible,
            'distanceMatched': scan.exact.length,
            'fallback': scan.fallback.name,
            'rejectedReason': fit.failure?.name,
          },
        );
        if (scan.options.isEmpty) {
          return StationDeploymentResult(
            false,
            state.revision,
            null,
            failure: fit.failure,
            availability: fit,
          );
        }
        final cell = scan.fallback == StationFallback.none
            ? scan.options[_choose(scan.options.length)]
            : scan.options.first;
        stage('station_write_begin');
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
        stage('station_write_end');
        final next = await _refreshReachability(
          state.copyWith(
            stations: {
              ...state.stations,
              stationKey: StationState(stationKey, cell, size, false),
            },
            revision: state.revision + 1,
          ),
        );
        stage('revision_write_begin');
        await _bump();
        stage('revision_write_end');
        stage('transaction_body_end');
        return StationDeploymentResult(
          true,
          state.revision,
          next,
          cell: cell,
          availability: fit,
          fallback: scan.fallback,
          discardPreview: scan.discardPreview,
        );
      });
    } finally {
      trace?.event('db', 'transaction_end', op: op);
    }
  }

  @override
  Future<Cell?> deploy(
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
  }) async => (await deployResult(
    preview,
    expectedRevision: expectedRevision,
    size: size,
  )).cell;

  @override
  Future<StationDeploymentResult> deployResult(
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
  }) => _deploy(
    gardenCinema.key,
    preview,
    expectedRevision: expectedRevision,
    size: size,
  );

  @override
  Future<Cell?> deployStation(
    String stationKey,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  }) async => (await deployStationResult(
    stationKey,
    preview,
    expectedRevision: expectedRevision,
    size: size,
    previewType: previewType,
    previewTurns: previewTurns,
  )).cell;

  @override
  Future<StationDeploymentResult> deployStationResult(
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
  Future<StationDeploymentResult> deployRevisioned(
    String key,
    Cell? preview, {
    required WaterState base,
    required int size,
    TileType? previewType,
    int? previewTurns,
  }) => _deploy(
    key,
    preview,
    expectedRevision: base.revision,
    size: size,
    previewType: previewType,
    previewTurns: previewTurns,
    base: base,
  );

  @override
  Future<bool> reset(int expectedRevision) async =>
      (await _reset(expectedRevision: expectedRevision)).applied;

  @override
  Future<BoardCommit> resetRevisioned({required WaterState base}) =>
      _reset(expectedRevision: base.revision, base: base);

  Future<BoardCommit> _reset({
    required int expectedRevision,
    WaterState? base,
  }) => _db.transaction(() async {
    final state = await _commandState(base);
    if (state == null || state.revision != expectedRevision) {
      return BoardCommit(false, base?.revision ?? expectedRevision, null);
    }
    final counts = {...state.counts};
    for (final tile in state.tiles) {
      await _addStock(tile.type);
      counts[tile.type] = (counts[tile.type] ?? 0) + 1;
    }
    await _db.delete(_db.waterTiles).go();
    await _db.delete(_db.waterMilestones).go();
    await (_db.update(_db.waterGame)..where((t) => t.id.equals(1))).write(
      const WaterGameCompanion(legacyRecoveryRequired: Value(false)),
    );
    await _bump();
    return BoardCommit(
      true,
      state.revision,
      state.copyWith(
        tiles: [],
        stations: {},
        counts: counts,
        legacyRecoveryRequired: false,
        revision: state.revision + 1,
      ),
    );
  });

  Future<WaterState> _refreshReachability(WaterState state) async {
    final trace = BoardDiagnostics.current;
    final op = BoardDiagnostics.currentOperation;
    trace?.event('db', 'reachability_compute_begin', op: op);
    final reached = PathRules.network(
      state.tiles,
      stations: _footprints(state),
    ).reachedStationKeys;
    trace?.event('db', 'reachability_compute_end', op: op);
    trace?.event('db', 'reachability_writes_begin', op: op);
    final stations = {...state.stations};
    final rewards = {...state.earnedRewards};
    for (final station in state.stations.values) {
      final active = reached.contains(station.key);
      if (active != station.reached) {
        await (_db.update(_db.waterMilestones)
              ..where((t) => t.key.equals(station.key)))
            .write(WaterMilestonesCompanion(reached: Value(active)));
        stations[station.key] = StationState(
          station.key,
          station.anchor,
          station.size,
          active,
        );
      }
      if (active) {
        for (final reward in _definition(station.key).rewardKeys) {
          if (rewards.add(reward)) {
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
    trace?.event('db', 'reachability_writes_end', op: op);
    return state.copyWith(stations: stations, earnedRewards: rewards);
  }

  @override
  Future<bool> deletePlaced(
    PlacedSelection selection, {
    required int expectedRevision,
  }) async =>
      (await _delete(selection, expectedRevision: expectedRevision)).applied;

  @override
  Future<BoardCommit> deleteRevisioned(
    PlacedSelection selection, {
    required WaterState base,
  }) => _delete(selection, expectedRevision: base.revision, base: base);

  Future<BoardCommit> _delete(
    PlacedSelection selection, {
    required int expectedRevision,
    WaterState? base,
  }) => _db.transaction(() async {
    final state = await _commandState(base);
    if (state == null || state.revision != expectedRevision) {
      return BoardCommit(false, base?.revision ?? expectedRevision, null);
    }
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
        return BoardCommit(false, state.revision, null);
      }
      await (_db.delete(_db.waterTiles)..where(
            (t) => t.column.equals(road.column) & t.row.equals(road.row),
          ))
          .go();
      await _addStock(road.type);
    } else if (station != null) {
      final actual = state.stations[station.key];
      if (actual == null ||
          actual.anchor != station.anchor ||
          actual.size != station.size) {
        return BoardCommit(false, state.revision, null);
      }
      await (_db.delete(
        _db.waterMilestones,
      )..where((t) => t.key.equals(station.key))).go();
    } else {
      return BoardCommit(false, state.revision, null);
    }
    final next = await _refreshReachability(
      state.copyWith(
        revision: state.revision + 1,
        counts: road == null
            ? state.counts
            : {...state.counts, road.type: (state.counts[road.type] ?? 0) + 1},
        tiles: road == null
            ? state.tiles
            : [
                for (final tile in state.tiles)
                  if (tile.column != road.column || tile.row != road.row) tile,
              ],
        stations: station == null
            ? state.stations
            : {
                for (final entry in state.stations.entries)
                  if (entry.key != station.key) entry.key: entry.value,
              },
      ),
    );
    await _bump();
    return BoardCommit(true, state.revision, next);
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
    await (_db.update(_db.waterRewards)
          ..where((t) => t.key.equals(rewardKey) & t.shown.equals(false)))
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
