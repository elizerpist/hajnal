import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

const _castleKeys = {'vampir_tukor', 'vampir_hajnal', 'vampir_bastya'};
const _root = StationFootprint(Cell(2, 7), 1, key: 'lookout');

Future<WaterBoardRepository> _fixture(HajnalDatabase db, int size) async {
  final repository = WaterBoardRepository(db);
  await repository.load();
  await db.customStatement(
    'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
    ['lookout', 2, 7, 1, 1],
  );
  await db.customStatement(
    'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
    ['vampirkastely', 6, 8 - size, size, 0],
  );
  for (var i = 0; i < 3; i++) {
    await repository.add(TileType.straight);
  }
  return repository;
}

void main() {
  test('every station supports all three square sizes', () {
    expect(stationDefinitions.keys.toSet(), {
      'lookout',
      'garden_cinema',
      'holdsteg',
      'fenyszovo',
      'vampirkastely',
      'leghajokikoto',
      'viharkertesz',
      'kockavolgy',
      'forditott_obszervatorium',
      'csillagvonat',
    });
    for (final definition in stationDefinitions.values) {
      expect(
        definition.allowedSizes,
        containsAll([1, 2, 3]),
        reason: definition.key,
      );
      for (final size in [1, 2, 3]) {
        final station = StationFootprint(
          const Cell(4, 4),
          size,
          key: definition.key,
        );
        expect(station.cells.length, size * size);
        expect(
          station.gates.length,
          definition.role == StationRole.root ? 1 : 4,
        );
        expect(PathRules.geometryValid([], stations: [station]), isTrue);
      }
    }
  });

  test('station media are ordered and the lookout is not an earned reward', () {
    expect(lookoutStation.rewardKeys, isEmpty);
    expect(lookoutStation.media.single.key, isNull);
    expect(gardenCinema.rewardKeys, [
      'rambo_panda',
      'kertmozi_dzsungelradio',
      'kertmozi_utolso_vetites',
    ]);
    expect(moonDock.rewardKeys, [
      'holdsteg_nagy_fogas',
      'holdsteg_holdjavito',
      'holdsteg_hold_arnyeka',
    ]);
    expect(auroraWeaver.rewardKeys, [
      'fenyszovo_aurora',
      'fenyszovo_feny_visszabontasa',
      'fenyszovo_fenyhid',
    ]);
    expect(vampireCastle.rewardKeys, [
      'vampir_tukor',
      'vampir_hajnal',
      'vampir_bastya',
    ]);
    expect(
      () => vampireCastle.media.add(vampireCastle.media.first),
      throwsUnsupportedError,
    );
  });

  for (final entry in [(1, 240), (2, 210), (3, 182)]) {
    test('root size ${entry.$1} has exactly ${entry.$2} legal anchors', () {
      final candidates = PathRules.rootCandidates([], size: entry.$1);
      expect(candidates, hasLength(entry.$2));
      expect(
        candidates,
        contains(
          Cell(WaterBoard.size - 1 - entry.$1, WaterBoard.size - entry.$1),
        ),
      );
      expect(candidates, isNot(contains(Cell(WaterBoard.size - entry.$1, 0))));
    });
  }

  for (final size in [1, 2, 3]) {
    test('repository deploys a size $size lookout on a legal anchor', () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = WaterBoardRepository(db, choose: (count) => count - 1);
      final anchor = await repo.deployStation('lookout', null, size: size);
      expect(anchor, isNotNull);
      expect(PathRules.rootCandidates([], size: size), contains(anchor));
      expect(anchor, Cell(WaterBoard.size - 1 - size, WaterBoard.size - size));
      final state = await repo.load();
      expect(state.lookout!.anchor, anchor);
      expect(state.lookout!.size, size);
      expect(state.earnedRewards, isEmpty);
    });
  }

  for (final key in [
    'garden_cinema',
    'holdsteg',
    'fenyszovo',
    'vampirkastely',
    'leghajokikoto',
    'viharkertesz',
    'kockavolgy',
  ]) {
    for (final size in [1, 2, 3]) {
      test('repository deploys $key in size $size', () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = WaterBoardRepository(db, choose: (_) => 0);
        expect(await repo.deployStation('lookout', null), isNotNull);
        expect(await repo.deployStation(key, null, size: size), isNotNull);
        final state = await repo.load();
        expect(state.stations[key]!.size, size);
        expect(state.stations[key]!.reached, isFalse);
        expect(state.earnedRewards, isEmpty);
      });
    }
  }

  for (final size in [1, 2, 3]) {
    test('castle size $size rolls back when the second reward fails', () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = await _fixture(db, size);
      await db.customStatement(
        "INSERT INTO water_rewards (key, shown) VALUES ('rambo_panda', 1)",
      );
      for (final x in [3, 4]) {
        expect(
          await repo.place(x, 7, TileType.straight, 0),
          PlaceResult.placed,
        );
      }
      final before = await repo.load();
      expect(before.earnedRewards, {'rambo_panda'});
      expect(before.shownRewards, {'rambo_panda'});
      await db.customStatement('''
        CREATE TRIGGER reject_second_castle_reward BEFORE INSERT ON water_rewards
        WHEN NEW.key = 'vampir_hajnal'
          AND EXISTS (SELECT 1 FROM water_rewards WHERE key = 'vampir_tukor')
        BEGIN SELECT RAISE(ABORT, 'injected second reward failure'); END
      ''');
      await expectLater(
        repo.place(5, 7, TileType.straight, 0),
        throwsA(
          predicate<Object>(
            (error) =>
                error.toString().contains('injected second reward failure'),
          ),
        ),
      );
      final after = await repo.load();
      expect(after.earnedRewards, before.earnedRewards);
      expect(after.shownRewards, before.shownRewards);
      expect(after.tiles.length, 2);
      expect(after.tiles.map((tile) => (tile.column, tile.row)).toSet(), {
        (3, 7),
        (4, 7),
      });
      expect(after.counts, before.counts);
      expect(after.revision, before.revision);
      expect(after.placementSerial, before.placementSerial);
      expect(after.stations['vampirkastely']!.reached, isFalse);
    });

    test('castle size $size is exactly three legal road tiles away', () {
      final castle = stationDefinitions['vampirkastely'];
      expect(castle, isNotNull);
      final anchor = Cell(6, 8 - size);
      expect(
        PathRules.cinemaCandidates(
          [],
          milestone: castle!,
          size: size,
          stations: [_root],
        ),
        contains(anchor),
      );
      final station = StationFootprint(anchor, size, key: 'vampirkastely');
      final roads = <WaterTile>[];
      for (final x in [3, 4, 5]) {
        expect(
          PathRules.targets(
            roads,
            TileType.straight,
            stations: [_root, station],
          ),
          contains(Cell(x, 7)),
        );
        roads.add(WaterTile(x, 7, TileType.straight, 0));
        expect(
          PathRules.network(
            roads,
            stations: [_root, station],
          ).reachedStationKeys.contains('vampirkastely'),
          x == 5,
        );
      }
    });

    test(
      'castle size $size grants all three atomically and keeps shown history',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = await _fixture(db, size);
        for (final x in [3, 4]) {
          expect(
            await repo.place(x, 7, TileType.straight, 0),
            PlaceResult.placed,
          );
          expect(
            (await repo.load()).earnedRewards.intersection(_castleKeys),
            isEmpty,
          );
        }
        final before = await repo.load();
        await db.customStatement('''
        CREATE TRIGGER reject_third_castle_reward BEFORE INSERT ON water_rewards
        WHEN NEW.key = 'vampir_bastya'
        BEGIN SELECT RAISE(ABORT, 'injected third reward failure'); END
      ''');
        await expectLater(
          repo.place(5, 7, TileType.straight, 0),
          throwsA(anything),
        );
        var state = await repo.load();
        expect(state.earnedRewards.intersection(_castleKeys), isEmpty);
        expect(state.tiles.length, 2);
        expect(state.counts[TileType.straight], 1);
        expect(state.revision, before.revision);
        expect(state.stations['vampirkastely']!.reached, isFalse);
        await db.customStatement('DROP TRIGGER reject_third_castle_reward');
        expect(
          await repo.place(5, 7, TileType.straight, 0),
          PlaceResult.placed,
        );
        state = await repo.load();
        expect(state.earnedRewards.intersection(_castleKeys), _castleKeys);
        expect(state.shownRewards.intersection(_castleKeys), isEmpty);
        await repo.markNamedRewardShown('vampir_hajnal');
        state = await repo.load();
        final middle = state.tiles.singleWhere((tile) => tile.column == 4);
        expect(
          await repo.deletePlaced(
            PlacedSelection.road(middle),
            expectedRevision: state.revision,
          ),
          isTrue,
        );
        state = await repo.load();
        expect(state.stations['vampirkastely']!.reached, isFalse);
        expect(state.earnedRewards.intersection(_castleKeys), _castleKeys);
        expect(state.shownRewards.intersection(_castleKeys), {'vampir_hajnal'});
        expect(
          await repo.place(4, 7, TileType.straight, 0),
          PlaceResult.placed,
        );
        state = await repo.load();
        expect(state.stations['vampirkastely']!.reached, isTrue);
        expect(state.earnedRewards.intersection(_castleKeys), _castleKeys);
        expect(state.shownRewards.intersection(_castleKeys), {'vampir_hajnal'});
        expect(
          await repo.deletePlaced(
            PlacedSelection.station(state.stations['vampirkastely']!),
            expectedRevision: state.revision,
          ),
          isTrue,
        );
        state = await repo.load();
        expect(state.stations.containsKey('vampirkastely'), isFalse);
        expect(state.earnedRewards.intersection(_castleKeys), _castleKeys);
        expect(state.shownRewards.intersection(_castleKeys), {'vampir_hajnal'});
        // The real chooser selects a known valid D=3 destination so the test
        // can exercise all three actual repository placements after redeploy.
        final destination = Cell(9, 8 - size);
        final options = PathRules.cinemaCandidates(
          state.tiles,
          stations: [_root],
          milestone: vampireCastle,
          size: size,
        );
        final index = options.indexOf(destination);
        expect(index, greaterThanOrEqualTo(0));
        final redeployer = WaterBoardRepository(db, choose: (_) => index);
        expect(
          await redeployer.deployStation('vampirkastely', null, size: size),
          destination,
        );
        state = await repo.load();
        expect(state.stations['vampirkastely']!.size, size);
        expect(state.stations['vampirkastely']!.reached, isFalse);
        expect(state.earnedRewards.intersection(_castleKeys), _castleKeys);
        expect(state.shownRewards.intersection(_castleKeys), {'vampir_hajnal'});
        for (var i = 0; i < 3; i++) {
          await repo.add(TileType.straight);
        }
        for (final x in [6, 7, 8]) {
          expect(
            await repo.place(x, 7, TileType.straight, 0),
            PlaceResult.placed,
          );
          state = await repo.load();
          expect(state.stations['vampirkastely']!.reached, x == 8);
          expect(state.earnedRewards.intersection(_castleKeys), _castleKeys);
          expect(state.shownRewards.intersection(_castleKeys), {
            'vampir_hajnal',
          });
        }
        expect(await repo.reset(state.revision), isTrue);
        state = await repo.load();
        expect(state.stations, isEmpty);
        expect(state.earnedRewards.intersection(_castleKeys), _castleKeys);
        expect(state.shownRewards.intersection(_castleKeys), {'vampir_hajnal'});
      },
    );
  }
}
