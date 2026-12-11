import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/forest_choice.dart';
import 'station_candidate_scan_test.dart'
    show edgeRoads, fragmentedRoads, fullRoads, singleDockFootprintRoads;

class ReloadingStationStore implements MultiStationWaterBoardStore {
  ReloadingStationStore(this.repository);
  final WaterBoardRepository repository;
  @override
  Future<WaterState> load() => repository.load();
  @override
  Future<StationDeploymentResult> deployStationResult(
    String key,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  }) => repository.deployStationResult(
    key,
    preview,
    expectedRevision: expectedRevision,
    size: size,
    previewType: previewType,
    previewTurns: previewTurns,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RacingStationRepository extends WaterBoardRepository {
  RacingStationRepository(this.database, {this.races = 2}) : super(database);
  final HajnalDatabase database;
  int races;
  int requests = 0;

  Future<void> race() async {
    requests++;
    if (races-- > 0) {
      await database.customStatement(
        'UPDATE water_game SET revision=revision+1 WHERE id=1',
      );
    }
  }

  @override
  Future<StationDeploymentResult> deployRevisioned(
    String key,
    Cell? preview, {
    required WaterState base,
    required int size,
    TileType? previewType,
    int? previewTurns,
  }) async {
    await race();
    return super.deployRevisioned(
      key,
      preview,
      base: base,
      size: size,
      previewType: previewType,
      previewTurns: previewTurns,
    );
  }

  @override
  Future<StationDeploymentResult> deployStationResult(
    String key,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  }) async {
    await race();
    return super.deployStationResult(
      key,
      preview,
      expectedRevision: expectedRevision,
      size: size,
      previewType: previewType,
      previewTurns: previewTurns,
    );
  }
}

Future<void> installStationFixture(
  HajnalDatabase db,
  List<WaterTile> roads, {
  Cell? root = const Cell(0, 0),
  bool recovery = false,
}) async {
  if (root != null) {
    await db.customStatement(
      'INSERT INTO water_milestones (key,"column","row",size,reached) VALUES (\'lookout\',?,?,1,1)',
      [root.column, root.row],
    );
  }
  for (final road in roads) {
    final choice = ForestChoice.legacy(
      road.column,
      road.row,
      road.type,
      road.turns,
    );
    await db.customStatement(
      'INSERT INTO water_tiles ("column","row",type,turns,variant_id,visual_seed,art_version) VALUES (?,?,?,?,?,?,?)',
      [
        road.column,
        road.row,
        road.type.name,
        road.turns,
        choice.variantId,
        choice.seed,
        ForestChoice.artVersion,
      ],
    );
  }
  if (recovery) {
    await db.customStatement(
      'UPDATE water_game SET legacy_recovery_required=1 WHERE id=1',
    );
  }
}

String persistedStationSignature(WaterState state) => jsonEncode({
  'revision': state.revision,
  'seed': state.boardSeed,
  'serial': state.placementSerial,
  'counts': {for (final e in state.counts.entries) e.key.name: e.value},
  'tiles': [
    for (final t in state.tiles)
      [
        t.column,
        t.row,
        t.type.name,
        t.turns,
        t.variantId,
        t.visualSeed,
        t.artVersion,
      ],
  ],
  'stations': [
    for (final s in state.stations.values)
      [s.key, s.anchor.column, s.anchor.row, s.size, s.reached],
  ],
  'earned': state.earnedRewards.toList()..sort(),
  'shown': state.shownRewards.toList()..sort(),
});

void main() {
  final cases = [
    (
      'fragmented',
      fragmentedRoads(),
      const Cell(0, 0),
      false,
      3,
      StationDeploymentFailure.noFootprint,
    ),
    (
      'full',
      fullRoads(),
      const Cell(0, 0),
      false,
      3,
      StationDeploymentFailure.boardFull,
    ),
    (
      'port',
      fullRoads(hole: const Cell(1, 1)),
      const Cell(0, 0),
      false,
      1,
      StationDeploymentFailure.noCompatiblePort,
    ),
    (
      'root',
      <WaterTile>[],
      null,
      false,
      3,
      StationDeploymentFailure.missingRoot,
    ),
    (
      'recovery',
      <WaterTile>[],
      const Cell(0, 0),
      true,
      3,
      StationDeploymentFailure.recoveryRequired,
    ),
    (
      'size',
      <WaterTile>[],
      const Cell(0, 0),
      false,
      4,
      StationDeploymentFailure.invalidSize,
    ),
    (
      'geometry',
      [const WaterTile(0, 0, TileType.straight, 0)],
      const Cell(0, 0),
      false,
      3,
      StationDeploymentFailure.invalidGeometry,
    ),
  ];
  for (final (name, roads, root, recovery, size, failure) in cases) {
    for (final revisioned in [false, true]) {
      test(
        'typed $name is atomic on both repository paths, revisioned=$revisioned',
        () async {
          final db = HajnalDatabase(NativeDatabase.memory());
          addTearDown(db.close);
          final repo = WaterBoardRepository(
            db,
            choose: (_) => fail('rejection must not choose'),
          );
          await repo.load();
          await installStationFixture(
            db,
            roads,
            root: root,
            recovery: recovery,
          );
          final before = await repo.load();
          final result = revisioned
              ? await repo.deployRevisioned(
                  'holdsteg',
                  null,
                  base: before,
                  size: size,
                )
              : await repo.deployStationResult('holdsteg', null, size: size);
          expect(result.applied, isFalse);
          expect(result.failure, failure);
          expect(
            persistedStationSignature(await repo.load()),
            persistedStationSignature(before),
          );
        },
      );
    }
  }
  for (final revisioned in [false, true]) {
    for (final stale in [false, true]) {
      test(
        'early rejection trace keeps its typed reason, revisioned=$revisioned stale=$stale',
        () async {
          final db = HajnalDatabase(NativeDatabase.memory());
          addTearDown(db.close);
          final repo = WaterBoardRepository(db);
          await repo.load();
          if (stale) {
            await installStationFixture(db, edgeRoads, root: const Cell(12, 7));
          }
          final base = await repo.load();
          if (stale) {
            await db.customStatement(
              'UPDATE water_game SET revision=revision+1 WHERE id=1',
            );
          }
          final trace = BoardDiagnostics()..startLagCapture({});
          addTearDown(trace.dispose);
          final op = trace.accept('deploy_station');
          final result = await trace.trace(
            op,
            () => revisioned
                ? repo.deployRevisioned('holdsteg', null, base: base, size: 3)
                : repo.deployStationResult(
                    'holdsteg',
                    null,
                    expectedRevision: base.revision,
                    size: 3,
                  ),
          );
          final reason = stale
              ? StationDeploymentFailure.staleRevision
              : StationDeploymentFailure.missingRoot;
          expect(result.failure, reason);
          final row = trace.capture.singleWhere(
            (r) => r['stage'] == 'deployment_rejected',
          );
          expect(row['rejectedReason'], reason.name);
          for (final key in [
            'freeCells',
            'freeFootprints',
            'inBoardPorts',
            'geometryCompatible',
            'distanceMatched',
            'fallback',
          ]) {
            expect(row, contains(key));
            expect(row[key], isNull, reason: 'candidate scan did not run');
          }
          expect(
            trace.capture.where((r) => r['stage'] == 'candidates_begin'),
            isEmpty,
          );
        },
      );
    }
    for (final stale in [false, true]) {
      test(
        'controller rejection records repository reason, revisioned=$revisioned stale=$stale',
        () async {
          final db = HajnalDatabase(NativeDatabase.memory());
          addTearDown(db.close);
          final repo = RacingStationRepository(db, races: stale ? 2 : 0);
          await repo.load();
          if (stale) {
            await installStationFixture(db, edgeRoads, root: const Cell(12, 7));
          }
          final trace = BoardDiagnostics()..startLagCapture({});
          addTearDown(trace.dispose);
          final controller = WaterController(
            revisioned ? repo : ReloadingStationStore(repo),
            diagnostics: trace,
          );
          addTearDown(controller.dispose);
          await controller.refresh();
          await controller.deployStation('holdsteg', requestedSize: 3);
          final reason = stale
              ? StationDeploymentFailure.staleRevision
              : StationDeploymentFailure.missingRoot;
          expect(controller.lastStationDeployment!.failure, reason);
          expect(repo.requests, stale ? 2 : 1, reason: 'at most one retry');
          final rejected = trace.capture.singleWhere(
            (row) =>
                row['source'] == 'controller' && row['stage'] == 'rejected',
          );
          expect(rejected['rejectedReason'], reason.name);
          expect(controller.state!.stations.containsKey('holdsteg'), isFalse);
          await controller.close();
        },
      );
    }
    test(
      'controller exposes the same typed reason and keeps size fit independent of camera, revisioned=$revisioned',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = WaterBoardRepository(db);
        await repo.load();
        await installStationFixture(db, fragmentedRoads());
        final controller = WaterController(
          revisioned ? repo : ReloadingStationStore(repo),
        );
        addTearDown(controller.dispose);
        await controller.refresh();
        final fits = controller.stationAvailability('holdsteg');
        expect(fits[1]!.fits, isTrue);
        expect(fits[3]!.fits, isFalse);
        controller.move(1, 0);
        controller.zoomOut();
        expect(
          identical(controller.stationAvailability('holdsteg'), fits),
          isTrue,
        );
        await controller.deployStation('holdsteg', requestedSize: 3);
        expect(
          controller.lastStationDeployment!.failure,
          StationDeploymentFailure.noFootprint,
        );
        expect(controller.message, contains('Holdstég'));
        expect(controller.message, contains('3×3'));
        expect(controller.message, isNot(contains('menteni')));
        expect(
          controller.stationSize('holdsteg'),
          3,
          reason: 'no automatic size switch',
        );
        await controller.close();
      },
    );
    test(
      'stale rejection refreshes the size picker without switching size, revisioned=$revisioned',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = WaterBoardRepository(db);
        await repo.load();
        await installStationFixture(db, []);
        final controller = WaterController(
          revisioned ? repo : ReloadingStationStore(repo),
        );
        addTearDown(controller.dispose);
        await controller.refresh();
        final before = controller.stationAvailability('holdsteg');
        expect(before[3]!.fits, isTrue);
        await installStationFixture(db, fragmentedRoads(), root: null);
        await db.customStatement(
          'UPDATE water_game SET revision=revision+1 WHERE id=1',
        );
        await controller.deployStation('holdsteg', requestedSize: 3);
        final after = controller.stationAvailability('holdsteg');
        expect(identical(before, after), isFalse);
        expect(after[1]!.fits, isTrue);
        expect(after[3]!.failure, StationDeploymentFailure.noFootprint);
        expect(
          controller.lastStationDeployment!.failure,
          StationDeploymentFailure.noFootprint,
        );
        expect(controller.stationSize('holdsteg'), 3);
        expect(controller.state!.stations.containsKey('holdsteg'), isFalse);
        await controller.close();
      },
    );
    test(
      'camera and offscreen anchor do not change fallback, revisioned=$revisioned',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = WaterBoardRepository(
          db,
          choose: (_) => fail('fallback RNG'),
        );
        await repo.load();
        await installStationFixture(db, edgeRoads, root: const Cell(12, 7));
        final controller = WaterController(
          revisioned ? repo : ReloadingStationStore(repo),
        );
        addTearDown(controller.dispose);
        await controller.refresh();
        controller.move(7, 7);
        controller.zoomIn();
        expect(controller.visible(const Cell(0, 0)), isFalse);
        await controller.deployStation('holdsteg', requestedSize: 3);
        expect(
          controller.state!.stations['holdsteg']!.anchor,
          const Cell(0, 0),
        );
        expect(controller.canOpenStation('holdsteg'), isFalse);
        expect(
          controller.lastStationDeployment!.fallback,
          StationFallback.freePort,
        );
        await controller.close();
      },
    );
    for (final failWrite in [false, true]) {
      test(
        'valid last-place preview changes only with successful commit, revisioned=$revisioned fail=$failWrite',
        () async {
          final db = HajnalDatabase(NativeDatabase.memory());
          addTearDown(db.close);
          final repo = WaterBoardRepository(
            db,
            choose: (_) => fail('connected fallback RNG'),
          );
          await repo.load();
          await installStationFixture(db, singleDockFootprintRoads());
          await repo.add(TileType.straight);
          final controller = WaterController(
            revisioned ? repo : ReloadingStationStore(repo),
          );
          addTearDown(controller.dispose);
          await controller.refresh();
          controller.select(const Cell(4, 4));
          expect(controller.target, const Cell(4, 4));
          expect(controller.canPlace, isTrue);
          final before = await repo.load();
          if (failWrite) {
            await db.customStatement(
              "CREATE TRIGGER reject_preview_deploy BEFORE INSERT ON water_milestones WHEN NEW.key='holdsteg' BEGIN SELECT RAISE(ABORT,'injected'); END",
            );
          }
          await controller.deployStation('holdsteg', requestedSize: 3);
          final after = await repo.load();
          expect(after.counts, before.counts);
          expect(after.tiles.length, before.tiles.length);
          expect(after.placementSerial, before.placementSerial);
          if (failWrite) {
            expect(controller.target, const Cell(4, 4));
            expect(
              persistedStationSignature(after),
              persistedStationSignature(before),
            );
          } else {
            expect(controller.target, isNull);
            expect(controller.lastStationDeployment!.discardPreview, isTrue);
            expect(after.stations['holdsteg']!.anchor, const Cell(4, 4));
            expect(
              after.stations['holdsteg']!.reached,
              isTrue,
              reason: 'existing ports really connect',
            );
            expect(after.earnedRewards, contains('holdsteg_nagy_fogas'));
          }
          await controller.close();
        },
      );
    }
  }
  test(
    'concurrent same station deploy is idempotent and stale revision is explicit',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = WaterBoardRepository(db, choose: (_) => 0);
      await repo.load();
      await installStationFixture(db, edgeRoads, root: const Cell(12, 7));
      final base = await repo.load();
      final results = await Future.wait([
        repo.deployStationResult('holdsteg', null, size: 3),
        repo.deployStationResult('holdsteg', null, size: 3),
      ]);
      expect(results.map((r) => r.cell), everyElement(const Cell(0, 0)));
      expect((await repo.load()).revision, base.revision + 1);
      final stale = await repo.deployRevisioned(
        'garden_cinema',
        null,
        base: base,
        size: 3,
      );
      expect(stale.failure, StationDeploymentFailure.staleRevision);
    },
  );
  for (final revisioned in [false, true]) {
    test(
      'stale expected revision never writes on either typed API, revisioned=$revisioned',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = WaterBoardRepository(
          db,
          choose: (_) => fail('stale request must not choose'),
        );
        await repo.load();
        await installStationFixture(db, edgeRoads, root: const Cell(12, 7));
        final base = await repo.load();
        await db.customStatement(
          'UPDATE water_game SET revision=revision+1 WHERE id=1',
        );
        final before = await repo.load();
        final result = revisioned
            ? await repo.deployRevisioned('holdsteg', null, base: base, size: 3)
            : await repo.deployStationResult(
                'holdsteg',
                null,
                expectedRevision: base.revision,
                size: 3,
              );
        expect(result.failure, StationDeploymentFailure.staleRevision);
        expect(result.applied, isFalse);
        expect(
          persistedStationSignature(await repo.load()),
          persistedStationSignature(before),
        );
      },
    );
    test(
      'existing station is idempotent only for a current or unspecified revision, revisioned=$revisioned',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = WaterBoardRepository(db);
        await repo.load();
        await installStationFixture(db, edgeRoads, root: const Cell(12, 7));
        final base = await repo.load();
        final first = await repo.deployStationResult('holdsteg', null, size: 3);
        final current = await repo.load();
        final stale = revisioned
            ? await repo.deployRevisioned('holdsteg', null, base: base, size: 3)
            : await repo.deployStationResult(
                'holdsteg',
                null,
                expectedRevision: base.revision,
                size: 3,
              );
        expect(stale.failure, StationDeploymentFailure.staleRevision);
        final fresh = revisioned
            ? await repo.deployRevisioned(
                'holdsteg',
                null,
                base: current,
                size: 3,
              )
            : await repo.deployStationResult(
                'holdsteg',
                null,
                expectedRevision: current.revision,
                size: 3,
              );
        expect(fresh.applied, isTrue);
        expect(fresh.cell, first.cell);
        final unspecified = await repo.deployStationResult(
          'holdsteg',
          null,
          size: 3,
        );
        expect(unspecified.cell, first.cell);
        expect(
          persistedStationSignature(await repo.load()),
          persistedStationSignature(current),
        );
      },
    );
    test(
      'both controller paths refresh and retry one stale deployment, revisioned=$revisioned',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = WaterBoardRepository(
          db,
          choose: (_) => fail('fallback RNG'),
        );
        await repo.load();
        await installStationFixture(db, edgeRoads, root: const Cell(12, 7));
        final controller = WaterController(
          revisioned ? repo : ReloadingStationStore(repo),
        );
        addTearDown(controller.dispose);
        await controller.refresh();
        await db.customStatement(
          'UPDATE water_game SET revision=revision+1 WHERE id=1',
        );
        await controller.deployStation('holdsteg', requestedSize: 3);
        expect(controller.lastStationDeployment!.applied, isTrue);
        expect(
          controller.state!.stations['holdsteg']!.anchor,
          const Cell(0, 0),
        );
        expect(controller.message, isNull);
        expect(controller.state!.revision, 2);
        await controller.close();
      },
    );
  }
  test(
    'failed fallback station insert rolls back every persisted value',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = WaterBoardRepository(db);
      await repo.load();
      await installStationFixture(db, edgeRoads, root: const Cell(12, 7));
      final before = await repo.load();
      await db.customStatement(
        "CREATE TRIGGER reject_holdsteg BEFORE INSERT ON water_milestones WHEN NEW.key='holdsteg' BEGIN SELECT RAISE(ABORT,'injected'); END",
      );
      await expectLater(
        repo.deployStationResult('holdsteg', null, size: 3),
        throwsA(anything),
      );
      expect(
        persistedStationSignature(await repo.load()),
        persistedStationSignature(before),
      );
    },
  );
}
