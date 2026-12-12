import 'historical_board_fixture.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/forest_choice.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  for (final size in [1, 2]) {
    test(
      'IT-2: cinema and $size×$size dock persist, connect, and reset',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        await installHistoricalRoot(db);
        var pick = PathRules.cinemaCandidates(
          [],
          size: 2,
          stations: [historicalRoot],
        ).indexOf(const Cell(8, 5));
        final store = WaterBoardRepository(db, choose: (_) => pick);
        expect(
          await store.deployStation(gardenCinema.key, null, size: 2),
          const Cell(8, 5),
        );
        for (var x = 5; x <= 7; x++) {
          await store.add(TileType.straight);
          expect(
            await store.place(x, 6, TileType.straight, 0),
            PlaceResult.placed,
          );
        }
        var state = await store.load();
        expect(state.stations[gardenCinema.key]!.reached, isTrue);
        expect(state.earnedRewards, contains(gardenCinema.rewardKey));
        pick = PathRules.cinemaCandidates(
          state.tiles,
          size: size,
          stations: [historicalRoot, const CinemaFootprint(Cell(8, 5), 2)],
          milestone: moonDock,
        ).indexOf(const Cell(9, 10));
        expect(pick, greaterThanOrEqualTo(0));
        expect(
          await store.deployStation(moonDock.key, null, size: size),
          const Cell(9, 10),
        );
        for (var y = 7; y <= 9; y++) {
          state = await store.load();
          expect(state.stations[moonDock.key]!.reached, isFalse);
          await store.add(TileType.straight);
          expect(
            await store.place(9, y, TileType.straight, 1),
            PlaceResult.placed,
          );
        }
        state = await store.load();
        expect(state.stations[moonDock.key]!.reached, isTrue);
        expect(
          state.earnedRewards,
          containsAll([gardenCinema.rewardKey, moonDock.rewardKey]),
        );
        expect(state.shownRewards, isEmpty);
        await store.markNamedRewardShown(moonDock.rewardKey);
        state = await store.load();
        expect(state.shownRewards, {moonDock.rewardKey});
        if (size == 2) {
          await store.add(TileType.straight);
          expect(
            await store.place(11, 10, TileType.straight, 0),
            PlaceResult.placed,
          );
        }
        state = await store.load();
        final count = state.tiles.length;
        expect(await store.reset(state.revision), isTrue);
        state = await store.load();
        expect(state.stations, isEmpty);
        expect(state.tiles, isEmpty);
        expect(state.counts[TileType.straight], count);
        expect(
          state.earnedRewards,
          containsAll([gardenCinema.rewardKey, moonDock.rewardKey]),
        );
        expect(state.shownRewards, {moonDock.rewardKey});
        pick = 0;
        expect(
          await store.deployStation(moonDock.key, null, size: size),
          isNull,
        );
        await installHistoricalRoot(db);
        expect(
          await store.deployStation(moonDock.key, null, size: size),
          isNotNull,
        );
        state = await store.load();
        expect(state.stations[moonDock.key]!.reached, isFalse);
        expect(state.earnedRewards, contains(moonDock.rewardKey));
        await db.close();
      },
    );
  }

  test(
    'concurrent deploy commits once; stale requests need a fresh revision',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db, choose: (_) => 0);
      final before = await store.load();
      final same = await Future.wait([
        store.deployStation(
          gardenCinema.key,
          null,
          expectedRevision: before.revision,
        ),
        store.deployStation(
          gardenCinema.key,
          null,
          expectedRevision: before.revision,
        ),
      ]);
      final cinema = same.whereType<Cell>().single;
      expect(same.where((cell) => cell == null), hasLength(1));
      final afterCinema = await store.load();
      final staleDock = await store.deployStation(
        moonDock.key,
        null,
        expectedRevision: before.revision,
      );
      expect(staleDock, isNull);
      expect((await store.load()).revision, afterCinema.revision);
      final dock = await store.deployStation(
        moonDock.key,
        null,
        expectedRevision: afterCinema.revision,
      );
      expect(dock, isNotNull);
      final state = await store.load();
      expect(
        state.stations.keys,
        containsAll([gardenCinema.key, moonDock.key]),
      );
      expect(state.revision, before.revision + 2);
      expect(
        CinemaFootprint(
          cinema,
          1,
        ).cells.intersection(CinemaFootprint(dock!, 1).cells),
        isEmpty,
      );
      await db.close();
    },
  );

  test(
    'visual identity is fixed on commit and survives preference change',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db);
      var state = await store.load();
      final expected = ForestChoice.placement(
        state.boardSeed,
        state.placementSerial + 1,
        5,
        6,
        TileType.straight,
      );
      await store.add(TileType.straight);
      expect(await store.place(5, 6, TileType.straight, 0), PlaceResult.placed);
      state = await store.load();
      expect(state.tiles.single.variantId, expected.variantId);
      expect(state.tiles.single.visualSeed, expected.seed);
      expect(state.placementSerial, 1);
      final revision = state.revision;
      await store.setTileEngine(!state.extended);
      state = await store.load();
      expect(state.revision, revision);
      expect(state.tiles.single.variantId, expected.variantId);
      expect(state.tiles.single.visualSeed, expected.seed);
      await db.close();
    },
  );

  test('all nine seeded appearances are stored by real placements', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final store = WaterBoardRepository(db);
    const variants = {
      TileType.straight: [
        'straight_meadow',
        'straight_gorge',
        'straight_pines',
      ],
      TileType.curve: ['curve_meadow', 'curve_reeds', 'curve_fern'],
      TileType.tee: ['tee_glade', 'tee_spring', 'tee_waypost'],
    };
    for (final entry in variants.entries) {
      for (final variant in entry.value) {
        final before = await store.load();
        final serial = before.placementSerial + 1;
        var seed = 0;
        while (ForestChoice.placement(
              seed,
              serial,
              5,
              6,
              entry.key,
            ).variantId !=
            variant) {
          seed++;
          expect(seed, lessThan(1000));
        }
        await db.customStatement(
          'UPDATE water_game SET board_seed = ? WHERE id = 1',
          [seed],
        );
        final choice = ForestChoice.placement(seed, serial, 5, 6, entry.key);
        final turns = PathRules.targets(
          [],
          entry.key,
          stations: [historicalRoot],
        )[const Cell(5, 6)]!.first;
        await store.add(entry.key);
        expect(await store.place(5, 6, entry.key, turns), PlaceResult.placed);
        final placed = await store.load();
        expect(placed.tiles.single.variantId, variant);
        expect(placed.tiles.single.visualSeed, choice.seed);
        expect(placed.placementSerial, serial);
        expect(await store.reset(placed.revision), isTrue);
        await installHistoricalRoot(db);
      }
    }
    await db.close();
  });

  test(
    'two controllers deploy on fresh state and keep size choices separate',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db, choose: (_) => 0);
      final first = WaterController(store);
      final second = WaterController(store);
      final third = WaterController(store);
      await Future.wait([first.refresh(), second.refresh(), third.refresh()]);
      first.toggleStationSize(moonDock.key);
      expect(first.stationSize(moonDock.key), 2);
      expect(first.stationSize(gardenCinema.key), 1);
      await Future.wait([
        first.deployStation(gardenCinema.key),
        first.deployStation(gardenCinema.key),
        second.deployStation(gardenCinema.key),
      ]);
      await third.deployStation(moonDock.key);
      final state = await store.load();
      expect(
        state.stations.keys,
        containsAll([gardenCinema.key, moonDock.key]),
      );
      expect(state.revision, 2);
      await first.close();
      await second.close();
      await third.close();
      first.dispose();
      second.dispose();
      third.dispose();
      await db.close();
    },
  );

  test(
    'engine switch keeps the legal ghost and its committed identity',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db);
      await store.add(TileType.straight);
      final controller = WaterController(store);
      await controller.refresh();
      controller.select(const Cell(5, 6));
      final choice = controller.previewChoice!;
      final before = controller.state!;
      await controller.toggleTileEngine();
      expect(controller.target, const Cell(5, 6));
      expect(controller.state!.revision, before.revision);
      expect(controller.state!.counts, before.counts);
      expect(controller.previewChoice!.variantId, choice.variantId);
      expect(controller.previewChoice!.seed, choice.seed);
      await controller.confirm();
      expect(controller.state!.tiles.single.variantId, choice.variantId);
      expect(controller.state!.tiles.single.visualSeed, choice.seed);
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );

  test(
    'one confirmed tee awards both stations in the same transaction',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      var pick = PathRules.cinemaCandidates(
        [],
        stations: [historicalRoot],
      ).indexOf(const Cell(7, 5));
      expect(pick, greaterThanOrEqualTo(0));
      final store = WaterBoardRepository(db, choose: (_) => pick);
      expect(
        await store.deployStation(gardenCinema.key, null),
        const Cell(7, 5),
      );
      pick = PathRules.cinemaCandidates(
        [],
        stations: [historicalRoot, const CinemaFootprint(Cell(7, 5), 1)],
        milestone: moonDock,
      ).indexOf(const Cell(7, 7));
      expect(pick, greaterThanOrEqualTo(0));
      expect(await store.deployStation(moonDock.key, null), const Cell(7, 7));
      for (final x in [5, 6]) {
        await store.add(TileType.straight);
        expect(
          await store.place(x, 6, TileType.straight, 0),
          PlaceResult.placed,
        );
      }
      await store.add(TileType.tee);
      final before = await store.load();
      await db.customStatement(
        "CREATE TRIGGER reject_dock_reward BEFORE INSERT ON water_rewards WHEN NEW.key = 'holdsteg_nagy_fogas' BEGIN SELECT RAISE(ABORT, 'rejected'); END",
      );
      await expectLater(store.place(7, 6, TileType.tee, 1), throwsA(anything));
      var state = await store.load();
      expect(state.tiles.length, before.tiles.length);
      expect(state.placementSerial, before.placementSerial);
      expect(state.revision, before.revision);
      expect(state.counts[TileType.tee], 1);
      expect(state.earnedRewards, isEmpty);
      expect(
        state.stations.values
            .where((s) => s.key != 'lookout')
            .every((s) => !s.reached),
        isTrue,
      );
      await db.customStatement('DROP TRIGGER reject_dock_reward');
      expect(await store.place(7, 6, TileType.tee, 1), PlaceResult.placed);
      state = await store.load();
      expect(state.stations.values.every((s) => s.reached), isTrue);
      expect(state.earnedRewards, {
        ...gardenCinema.rewardKeys,
        ...moonDock.rewardKeys,
      });
      expect(state.revision, before.revision + 1);
      await db.close();
    },
  );
}
