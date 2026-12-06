import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart'
    show PlacedSelection;
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test(
    'D2 interrupted v16 migration rolls back schema, rows and version',
    () async {
      final dir = await Directory.systemTemp.createTemp('hajnal-v5-failure-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/old.sqlite');
      final old = sqlite.sqlite3.open(file.path);
      final schema =
          jsonDecode(
                File('drift_schemas/drift_schema_v16.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
      for (final entity in schema['fixed_sql'] as List) {
        for (final statement in entity['sql'] as List) {
          if (statement['dialect'] == 'sqlite') {
            old.execute(statement['sql'] as String);
          }
        }
      }
      old.execute('INSERT INTO water_game(id,revision) VALUES(1,7)');
      old.execute(
        "INSERT INTO water_tiles(\"column\",\"row\",type,turns,variant_id,visual_seed) VALUES(5,6,'straight',0,'straight_meadow',42)",
      );
      old.execute(
        "CREATE TRIGGER reject_root BEFORE INSERT ON water_milestones BEGIN SELECT RAISE(ABORT, 'rejected'); END",
      );
      old.execute('PRAGMA user_version=16');
      old.dispose();
      var db = HajnalDatabase(NativeDatabase(file));
      await expectLater(WaterBoardRepository(db).load(), throwsA(anything));
      await db.close();
      final failed = sqlite.sqlite3.open(file.path);
      expect(failed.select('PRAGMA user_version').single.values.single, 16);
      expect(
        failed.select('PRAGMA table_info(water_game)').map((r) => r['name']),
        isNot(contains('show_station_cards')),
      );
      expect(
        failed
            .select('SELECT visual_seed FROM water_tiles')
            .single['visual_seed'],
        42,
      );
      failed.execute('DROP TRIGGER reject_root');
      failed.dispose();
      db = HajnalDatabase(NativeDatabase(file));
      expect((await WaterBoardRepository(db).load()).lookout, isNotNull);
      await db.close();
    },
  );

  for (final version in [14, 15]) {
    test(
      'D2 original v$version chain creates one root without duplicate columns',
      () async {
        final dir = await Directory.systemTemp.createTemp('hajnal-v5-chain-');
        addTearDown(() => dir.delete(recursive: true));
        final file = File('${dir.path}/old.sqlite');
        final old = sqlite.sqlite3.open(file.path);
        final schema =
            jsonDecode(
                  File(
                    'drift_schemas/drift_schema_v$version.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        for (final entity in schema['fixed_sql'] as List) {
          for (final statement in entity['sql'] as List) {
            if (statement['dialect'] == 'sqlite') {
              old.execute(statement['sql'] as String);
            }
          }
        }
        old.execute('INSERT INTO water_game(id,revision) VALUES(1,7)');
        old.execute(
          "INSERT INTO water_tiles(\"column\",\"row\",type,turns) VALUES(5,6,'straight',0)",
        );
        old.execute(
          "INSERT INTO water_milestones(key,\"column\",\"row\",reached) VALUES('garden_cinema',8,5,0)",
        );
        if (version == 15) {
          old.execute("UPDATE water_milestones SET size=2");
        }
        old.execute(
          "INSERT INTO water_rewards(key,shown) VALUES('rambo_panda',1)",
        );
        old.execute('PRAGMA user_version=$version');
        old.dispose();
        final db = HajnalDatabase(NativeDatabase(file));
        final state = await WaterBoardRepository(db).load();
        expect(state.lookout!.anchor.column, 4);
        expect(state.lookout!.anchor.row, 6);
        expect(state.lookout!.size, 1);
        expect(state.cinemaSize, version == 15 ? 2 : 1);
        expect(state.tiles.single.column, 5);
        expect(state.tiles.single.row, 6);
        expect(state.tiles.single.variantId, isNotEmpty);
        expect(state.shownRewards, {'rambo_panda'});
        expect(state.revision, 7);
        expect(state.extended, isFalse);
        expect(state.showStationCards, isTrue);
        expect(state.legacyRecoveryRequired, isFalse);
        expect(
          (await db.customSelect('PRAGMA user_version').getSingle())
              .data
              .values
              .single,
          18,
        );
        await db.close();
      },
    );
  }

  for (final scenario in [
    'empty',
    'stock',
    'road',
    'station',
    'cinema_one',
    'dock_one',
    'dock_two',
    'collision',
    'station_collision',
    'station_overlap',
    'legacy_mismatched_port',
    'detached',
  ]) {
    test('D2 real v16 $scenario migration and reopen preserve original data', () async {
      final dir = await Directory.systemTemp.createTemp('hajnal-v5-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/old.sqlite');
      final old = sqlite.sqlite3.open(file.path);
      final schema =
          jsonDecode(
                File('drift_schemas/drift_schema_v16.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
      for (final entity in schema['fixed_sql'] as List) {
        for (final statement in entity['sql'] as List) {
          if (statement['dialect'] == 'sqlite') {
            old.execute(statement['sql'] as String);
          }
        }
      }
      old.execute(
        "INSERT INTO water_game(id,revision,perspective,board_seed,placement_serial,tile_engine) VALUES(1,9,1,123,7,'basic')",
      );
      old.execute(
        "INSERT INTO water_rewards(key,shown) VALUES('rambo_panda',1)",
      );
      if (scenario == 'stock') {
        old.execute(
          "INSERT INTO water_inventory(type,count) VALUES('straight',3)",
        );
      }
      if (['road', 'collision', 'detached'].contains(scenario)) {
        final x = scenario == 'collision'
            ? 4
            : scenario == 'detached'
            ? 9
            : 5;
        old.execute(
          'INSERT INTO water_tiles("column","row",type,turns,variant_id,visual_seed,art_version) VALUES(?,6,\'straight\',0,\'straight_gorge\',987,1)',
          [x],
        );
      }
      if ([
        'station',
        'cinema_one',
        'dock_one',
        'dock_two',
      ].contains(scenario)) {
        old.execute(
          'INSERT INTO water_milestones(key,"column","row",size,reached) VALUES(?,8,5,?,0)',
          [
            scenario.startsWith('dock') ? 'holdsteg' : 'garden_cinema',
            scenario.endsWith('one') ? 1 : 2,
          ],
        );
      }
      if (scenario == 'station_collision') {
        old.execute(
          "INSERT INTO water_milestones(key,\"column\",\"row\",size) VALUES('garden_cinema',4,6,2)",
        );
      }
      if (scenario == 'station_overlap') {
        old.execute(
          "INSERT INTO water_milestones(key,\"column\",\"row\",size) VALUES('garden_cinema',8,5,2),('holdsteg',9,6,2)",
        );
      }
      if (scenario == 'legacy_mismatched_port') {
        old.execute(
          "INSERT INTO water_milestones(key,\"column\",\"row\",size) VALUES('garden_cinema',8,5,1)",
        );
        for (final x in [5, 6, 7, 8]) {
          old.execute(
            'INSERT INTO water_tiles("column","row",type,turns,variant_id,visual_seed,art_version) VALUES(?,6,\'straight\',0,\'straight_gorge\',987,1)',
            [x],
          );
        }
      }
      old.execute('PRAGMA user_version=16');
      final originalRows = <String, List<Map<String, Object?>>>{
        for (final table in [
          'water_tiles',
          'water_inventory',
          'water_milestones',
          'water_rewards',
        ])
          table: [
            for (final row in old.select('SELECT * FROM $table'))
              Map<String, Object?>.from(row),
          ],
      };
      old.dispose();
      var db = HajnalDatabase(NativeDatabase(file));
      var repo = WaterBoardRepository(db);
      var state = await repo.load();
      for (final entry in originalRows.entries) {
        final filter = entry.key == 'water_milestones'
            ? " WHERE key != 'lookout'"
            : '';
        final migrated = await db
            .customSelect('SELECT * FROM ${entry.key}$filter')
            .get();
        expect(
          migrated.map((row) => row.data).toList(),
          entry.value,
          reason: '${entry.key} original rows are unchanged',
        );
      }
      expect(
        state.lookout != null,
        [
          'road',
          'station',
          'cinema_one',
          'dock_one',
          'dock_two',
        ].contains(scenario),
      );
      expect(
        state.legacyRecoveryRequired,
        [
          'collision',
          'detached',
          'station_collision',
          'station_overlap',
          'legacy_mismatched_port',
        ].contains(scenario),
      );
      expect(state.revision, 9);
      expect(state.boardSeed, 123);
      expect(state.placementSerial, 7);
      expect(state.shownRewards, {'rambo_panda'});
      expect(state.showStationCards, isTrue);
      expect(state.perspective, isTrue);
      expect(state.extended, isFalse);
      if (state.tiles.length == 1) {
        expect(state.tiles.single.visualSeed, 987);
        expect(state.tiles.single.variantId, 'straight_gorge');
      }
      if (scenario == 'legacy_mismatched_port') {
        expect(state.tiles, hasLength(4));
        expect(state.stations['garden_cinema'], isNotNull);
      }
      if (scenario == 'road') {
        await repo.deletePlaced(
          PlacedSelection.station(state.lookout!),
          expectedRevision: state.revision,
        );
      }
      await repo.setStationCardsVisible(false);
      await db.close();
      final backup = await file.copy('${dir.path}/restore.sqlite');
      db = HajnalDatabase(NativeDatabase(backup));
      repo = WaterBoardRepository(db);
      state = await repo.load();
      expect(state.showStationCards, isFalse);
      if (scenario == 'road') {
        expect(state.lookout, isNull);
        expect(state.tiles, hasLength(1));
        expect(state.legacyRecoveryRequired, isFalse);
      }
      expect(
        (await db.customSelect('PRAGMA user_version').getSingle())
            .data
            .values
            .single,
        18,
      );
      await db.close();
    });
  }
}
