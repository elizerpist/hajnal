import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test('interrupted v13 migration rolls back and can safely retry', () async {
    final directory = await Directory.systemTemp.createTemp();
    final file = File('${directory.path}/old.db');
    final old = sqlite.sqlite3.open(file.path);
    final schema =
        jsonDecode(
              File('drift_schemas/drift_schema_v13.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    for (final entity in schema['fixed_sql'] as List<dynamic>) {
      for (final sql in entity['sql'] as List<dynamic>) {
        if (sql['dialect'] == 'sqlite') old.execute(sql['sql'] as String);
      }
    }
    old.execute(
      'INSERT INTO water_tiles ("column","row",type,turns) VALUES (2,3,\'straight\',0)',
    );
    old.execute(
      'CREATE TABLE water_game (id INTEGER PRIMARY KEY, revision INTEGER NOT NULL)',
    );
    old.execute('INSERT INTO water_game VALUES (1, 0)');
    old.execute('PRAGMA user_version=13');
    old.dispose();
    var db = HajnalDatabase(NativeDatabase(file));
    await expectLater(WaterBoardRepository(db).load(), throwsA(anything));
    await db.close();
    final failed = sqlite.sqlite3.open(file.path);
    expect(failed.select('PRAGMA user_version').single.values.single, 13);
    expect(
      failed
          .select('SELECT "column", "row" FROM water_tiles')
          .single
          .values
          .toList(),
      [2, 3],
    );
    expect(
      failed.select(
        "SELECT name FROM sqlite_master WHERE name='old_water_tiles_v13'",
      ),
      isEmpty,
    );
    failed.execute('DROP TABLE water_game');
    failed.dispose();
    db = HajnalDatabase(NativeDatabase(file));
    final state = await WaterBoardRepository(db).load();
    expect(
      Cell(state.tiles.single.column, state.tiles.single.row),
      const Cell(5, 6),
    );
    await db.close();
    await directory.delete(recursive: true);
  });
}
