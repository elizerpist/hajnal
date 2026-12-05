import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test(
    'v15 upgrade keeps world, cinema, photo and camera with stable forest identity',
    () async {
      final directory = await Directory.systemTemp.createTemp();
      final file = File('${directory.path}/v15.db');
      final old = sqlite.sqlite3.open(file.path);
      final schema =
          jsonDecode(
                File('drift_schemas/drift_schema_v15.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
      for (final entity in schema['fixed_sql'] as List<dynamic>) {
        for (final sql in entity['sql'] as List<dynamic>) {
          if (sql['dialect'] == 'sqlite') old.execute(sql['sql'] as String);
        }
      }
      old.execute(
        'INSERT INTO water_game (id, revision, perspective) VALUES (1, 7, 1)',
      );
      old.execute(
        "INSERT INTO water_tiles (\"column\", \"row\", type, turns) VALUES (5, 6, 'straight', 0)",
      );
      old.execute(
        "INSERT INTO water_milestones (key, \"column\", \"row\", reached, size) VALUES ('garden_cinema', 8, 5, 1, 2)",
      );
      old.execute(
        "INSERT INTO water_rewards (key, shown) VALUES ('rambo_panda', 0)",
      );
      old.execute('PRAGMA user_version=15');
      old.dispose();
      for (var i = 0; i < 2; i++) {
        final db = HajnalDatabase(NativeDatabase(file));
        final state = await WaterBoardRepository(db).load();
        expect(state.cinemaSize, 2);
        expect(state.cinema?.column, 8);
        expect(state.cinema?.row, 5);
        expect(state.reached, isTrue);
        expect(state.rewardEarned, isTrue);
        expect(state.rewardShown, isFalse);
        expect(state.perspective, isTrue);
        expect(state.revision, 7);
        final tile = await db
            .customSelect('SELECT * FROM water_tiles')
            .getSingle();
        expect(tile.read<int>('column'), 5);
        expect(tile.read<int>('row'), 6);
        expect(tile.read<String>('variant_id'), 'straight_meadow');
        expect(tile.read<int>('visual_seed'), 4063738644);
        expect(tile.read<int>('art_version'), 1);
        final game = await db
            .customSelect('SELECT * FROM water_game')
            .getSingle();
        expect(game.read<String>('tile_engine'), 'basic');
        expect(
          (await db.customSelect('PRAGMA user_version').getSingle())
              .data
              .values
              .single,
          17,
        );
        await db.close();
      }
      await directory.delete(recursive: true);
    },
  );

  test('fresh install starts extended and keeps one valid game row', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await WaterBoardRepository(db).load();
    final row = await db.customSelect('SELECT * FROM water_game').getSingle();
    expect(row.read<String>('tile_engine'), 'extended');
    await expectLater(
      db.customStatement('INSERT INTO water_game (id) VALUES (2)'),
      throwsA(anything),
    );
    await db.close();
  });
}
