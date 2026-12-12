import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

const _newStations = {
  'leghajokikoto': ['leghajo_kikotes', 'leghajo_gephaz', 'leghajo_felhotenger'],
  'viharkertesz': ['vihar_bura', 'vihar_ultetes', 'vihar_szuret'],
  'kockavolgy': ['kocka_zaroko', 'kocka_geoda', 'kocka_atjaro'],
};

void main() {
  for (final key in _newStations.keys) {
    test('$key repeated deployment creates a single station', () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = WaterBoardRepository(db, choose: (_) => 0);
      expect(await repo.deployStation('lookout', null), isNotNull);
      final results = await Future.wait([
        repo.deployStation(key, null, size: 3),
        repo.deployStation(key, null, size: 3),
      ]);
      expect(results.first, isNotNull);
      expect(results[1], results.first);
      final state = await repo.load();
      expect(state.stations[key]!.size, 3);
      expect(state.stations.length, 2);
      expect(state.revision, 2);
    });
  }

  for (final entry in _newStations.entries) {
    for (final size in [1, 2, 3]) {
      test(
        '${entry.key} $size preserves v18 data and grants exactly three rewards',
        () async {
          final directory = await Directory.systemTemp.createTemp('hajnal-v7-');
          addTearDown(() => directory.delete(recursive: true));
          final path = '${directory.path}/board.sqlite';
          var db = HajnalDatabase(NativeDatabase(File(path)));
          var repo = WaterBoardRepository(db, choose: (_) => 0);
          await repo.load();
          expect(stationDefinitions[entry.key]!.rewardKeys, entry.value);
          await db.customStatement(
            '''INSERT INTO water_milestones
          (key, "column", "row", size, reached) VALUES
          ('lookout', 2, 7, 1, 1), (?, 6, ?, ?, 0)''',
            [entry.key, 8 - size, size],
          );
          await db.customStatement(
            "INSERT INTO water_rewards (key, shown) VALUES ('rambo_panda', 1)",
          );
          for (var i = 0; i < 3; i++) {
            await repo.add(TileType.straight);
          }
          for (final x in [3, 4, 5]) {
            expect(
              await repo.place(x, 7, TileType.straight, 0),
              PlaceResult.placed,
            );
          }
          var state = await repo.load();
          expect(state.stations[entry.key]!.reached, isTrue);
          expect(state.earnedRewards, {'rambo_panda', ...entry.value});
          await repo.markNamedRewardShown(entry.value[1]);
          state = await repo.load();
          final road = state.tiles.singleWhere((tile) => tile.column == 4);
          expect(
            await repo.deletePlaced(
              PlacedSelection.road(road),
              expectedRevision: state.revision,
            ),
            isTrue,
          );
          state = await repo.load();
          expect(state.stations[entry.key]!.reached, isFalse);
          expect(state.shownRewards, {'rambo_panda', entry.value[1]});
          expect(
            await repo.place(4, 7, TileType.straight, 0),
            PlaceResult.placed,
          );
          state = await repo.load();
          expect(state.earnedRewards, {'rambo_panda', ...entry.value});
          expect(state.shownRewards, {'rambo_panda', entry.value[1]});
          expect(
            (await db.customSelect('PRAGMA user_version').getSingle())
                .data
                .values
                .single,
            19,
          );
          await db.close();
          final backup = await File(
            path,
          ).copy('${directory.path}/backup.sqlite');
          db = HajnalDatabase(NativeDatabase(backup));
          repo = WaterBoardRepository(db);
          state = await repo.load();
          expect(state.stations[entry.key]!.size, size);
          expect(state.stations[entry.key]!.reached, isTrue);
          expect(state.tiles.length, 3);
          expect(state.earnedRewards, {'rambo_panda', ...entry.value});
          expect(state.shownRewards, {'rambo_panda', entry.value[1]});
          await db.close();
        },
      );
    }
  }
}
