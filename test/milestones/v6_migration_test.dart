import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void _v17(sqlite.Database db) {
  final schema =
      jsonDecode(File('drift_schemas/drift_schema_v17.json').readAsStringSync())
          as Map<String, dynamic>;
  for (final entity in schema['fixed_sql'] as List) {
    for (final statement in entity['sql'] as List) {
      if (statement['dialect'] == 'sqlite') {
        db.execute(statement['sql'] as String);
      }
    }
  }
  db.execute('''INSERT INTO water_game
    (id, revision, perspective, board_seed, placement_serial, tile_engine,
     show_station_cards, legacy_recovery_required)
    VALUES (1, 21, 1, 123, 7, 'extended', 0, 0)''');
  db.execute("INSERT INTO water_inventory(type,count) VALUES ('straight',8)");
  db.execute('''INSERT INTO water_tiles
    ("column","row",type,turns,variant_id,visual_seed,art_version)
    VALUES(5,6,'straight',0,'straight_gorge',987,1)''');
  db.execute('''INSERT INTO water_milestones(key,"column","row",size,reached)
    VALUES ('lookout',4,6,1,1),('fenyszovo',8,5,2,1)''');
  db.execute(
    "INSERT INTO water_rewards(key,shown) VALUES ('fenyszovo_aurora',1)",
  );
  db.execute('PRAGMA user_version=17');
}

void main() {
  test('v17 to v19 retains board, settings, stock and earned reward', () async {
    final directory = await Directory.systemTemp.createTemp('hajnal-v6-');
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}/old.db';
    final old = sqlite.sqlite3.open(path);
    _v17(old);
    old.dispose();
    var db = HajnalDatabase(NativeDatabase(File(path)));
    addTearDown(() => db.close());
    var state = await WaterBoardRepository(db).load();
    expect(state.revision, 21);
    expect(state.boardSeed, 123);
    expect(state.placementSerial, 7);
    expect(state.extended, isTrue);
    expect(state.perspective, isTrue);
    expect(state.showStationCards, isFalse);
    expect(state.counts.values.reduce((a, b) => a + b), 8);
    expect(state.tiles.single.variantId, 'straight_gorge');
    expect(state.tiles.single.visualSeed, 987);
    expect(state.stations['lookout']!.anchor.column, 4);
    expect(state.stations['fenyszovo']!.size, 2);
    expect(state.stations['fenyszovo']!.reached, isTrue);
    expect(state.earnedRewards, {'fenyszovo_aurora'});
    expect(state.shownRewards, {'fenyszovo_aurora'});
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      19,
    );
    await db.close();

    final migrated = sqlite.sqlite3.open(path);
    migrated.execute('''INSERT INTO water_milestones(key,"column","row",size)
      VALUES('vampirkastely',13,13,3)''');
    expect(
      () => migrated.execute(
        '''INSERT INTO water_milestones(key,"column","row",size)
        VALUES('bad',14,13,3)''',
      ),
      throwsA(anything),
    );
    migrated.dispose();
    final restored = await File(path).copy('${directory.path}/restored.db');
    db = HajnalDatabase(NativeDatabase(restored));
    state = await WaterBoardRepository(db).load();
    expect(state.stations['vampirkastely']!.size, 3);
    expect(state.stations['vampirkastely']!.anchor.column, 13);
    expect(state.stations['vampirkastely']!.anchor.row, 13);
    expect(state.shownRewards, {'fenyszovo_aurora'});
    expect(state.tiles.single.visualSeed, 987);
  });

  test(
    'invalid old row aborts v18 rebuild without changing old schema or data',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hajnal-v6-rollback-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final path = '${directory.path}/old.db';
      final old = sqlite.sqlite3.open(path);
      _v17(old);
      old.execute('PRAGMA ignore_check_constraints=ON');
      old.execute('''INSERT INTO water_milestones(key,"column","row",size)
      VALUES('invalid',14,0,1)''');
      old.dispose();
      var db = HajnalDatabase(NativeDatabase(File(path)));
      addTearDown(() => db.close());
      await expectLater(WaterBoardRepository(db).load(), throwsA(anything));
      await db.close();
      final failed = sqlite.sqlite3.open(path);
      expect(failed.select('PRAGMA user_version').single.values.single, 17);
      expect(failed.select('SELECT key FROM water_milestones').length, 3);
      expect(
        failed
            .select(
              "SELECT shown FROM water_rewards WHERE key='fenyszovo_aurora'",
            )
            .single['shown'],
        1,
      );
      failed.execute("DELETE FROM water_milestones WHERE key='invalid'");
      failed.dispose();
      db = HajnalDatabase(NativeDatabase(File(path)));
      final state = await WaterBoardRepository(db).load();
      expect(state.shownRewards, {'fenyszovo_aurora'});
      expect(
        (await db.customSelect('PRAGMA user_version').getSingle())
            .data
            .values
            .single,
        19,
      );
    },
  );
}
