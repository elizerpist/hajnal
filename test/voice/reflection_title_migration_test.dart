import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import '../helpers/migration_row_projection.dart';

// Frozen original v20 schema and synthetic data; never a personal save.
File _legacy(Directory directory) {
  final file = File('${directory.path}/v20.db');
  final old = sqlite.sqlite3.open(file.path);
  final schema =
      jsonDecode(File('drift_schemas/drift_schema_v20.json').readAsStringSync())
          as Map<String, dynamic>;
  for (final entity in schema['fixed_sql'] as List) {
    for (final statement in entity['sql'] as List) {
      if (statement['dialect'] == 'sqlite') {
        old.execute(statement['sql'] as String);
      }
    }
  }
  old.execute('''
    CREATE TRIGGER voice_memo_cleanup AFTER DELETE ON voice_memos
    BEGIN INSERT OR IGNORE INTO voice_cleanup(memo_id) VALUES (OLD.memo_id); END;
    INSERT INTO recovery_periods VALUES (9, '2026-01-01', 1, NULL);
    INSERT INTO daily_reflections(id,period_id,local_date,body,note,completed)
      VALUES (37,9,'2026-01-02','Régi szöveg','Régi megjegyzés',1);
    INSERT INTO meetings(id,name,start_local_date,start_minute,end_minute)
      VALUES (11,'Régi meeting','2026-01-02',600,660);
    INSERT INTO meeting_occurrences VALUES (21,11,'2026-01-02',600,660);
    INSERT INTO meeting_memories(id,occurrence_id,period_id,body)
      VALUES (31,21,9,'Régi emlék');
    INSERT INTO voice_memos(memo_id,reflection_id,meeting_memory_id,created_at_utc,duration_ms,byte_length,state,display_title) VALUES
      ('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',37,NULL,1,24000,512,'ready','Régi hang'),
      ('bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',NULL,31,2,68000,1024,'ready',NULL),
      ('cccccccccccccccccccccccccccccccc',37,NULL,3,0,0,'pending',NULL);
    INSERT INTO voice_cleanup VALUES ('dddddddddddddddddddddddddddddddd');
    INSERT INTO water_game(id,revision,board_seed) VALUES (1,7,123);
    INSERT INTO water_inventory VALUES ('straight',8);
    INSERT INTO water_tiles VALUES (14,15,'straight',0,'straight_meadow',42,1);
    INSERT INTO water_milestones VALUES ('csillagvonat',13,13,1,3);
    INSERT INTO water_rewards VALUES ('rambo_panda',1);
    INSERT INTO lock_settings(id,mode) VALUES (1,0);
    INSERT INTO style_settings VALUES (1,7,'{}');
    PRAGMA user_version=20;
  ''');
  expect(old.select('PRAGMA foreign_key_check'), isEmpty);
  old.dispose();
  return file;
}

Map<String, List<String>> _columns(sqlite.Database db) => {
  for (final row in db.select(
    "SELECT name FROM sqlite_master WHERE type='table'",
  ))
    row['name'] as String: [
      for (final column in db.select('PRAGMA table_info("${row['name']}")'))
        column['name'] as String,
    ],
};

Map<String, List<String>> _columnDefinitions(sqlite.Database db) => {
  for (final row in db.select(
    "SELECT name FROM sqlite_master WHERE type='table'",
  ))
    row['name'] as String: [
      for (final col in db.select('PRAGMA table_info("${row['name']}")'))
        jsonEncode(col.values.toList()),
    ],
};

Map<String, List<String>> _rows(
  sqlite.Database db,
  Map<String, List<String>> columns,
) => {
  for (final table in columns.entries)
    table.key: [
      for (final row in db.select(
        'SELECT rowid, ${table.value.map((c) => '"$c"').join(',')} FROM "${table.key}"',
      ))
        jsonEncode(row.values.toList()),
    ]..sort(),
};

List<String> _otherSchema(sqlite.Database db) => [
  for (final row in db.select(
    '''SELECT type,name,tbl_name,sql FROM sqlite_master
    WHERE NOT(type='table' AND name IN ('daily_reflections','voice_memos','survival_notes','recovery_periods'))
      AND name NOT IN ('voice_panic_order','voice_memo_cleanup')
      AND tbl_name NOT IN ('reflection_practice_answers','practice_entries') ORDER BY type,name''',
  ))
    jsonEncode(row.values.toList()),
];

void main() {
  test(
    'v20 upgrade adds nullable reflection title and answer table preserving every old row and schema object',
    () async {
      final dir = await Directory.systemTemp.createTemp('voice-title-v20-');
      addTearDown(() => dir.delete(recursive: true));
      final file = _legacy(dir);
      final old = sqlite.sqlite3.open(file.path);
      final columns = _columns(old);
      final before = _rows(old, columns);
      final oldDefinitions = _columnDefinitions(old);
      final schema = _otherSchema(old);
      old.dispose();
      final db = HajnalDatabase(NativeDatabase(file));
      await db.customSelect('SELECT * FROM daily_reflections').get();
      await db.close();
      final upgraded = sqlite.sqlite3.open(file.path);
      addTearDown(upgraded.dispose);
      expect(upgraded.select('PRAGMA user_version').single.values.single, 25);
      expect(
        projectEmptyPracticeEntryCounter(upgraded, _rows(upgraded, columns)),
        before,
      );
      final newDefinitions = _columnDefinitions(upgraded);
      for (final table in oldDefinitions.keys) {
        expect(
          newDefinitions[table]!.take(oldDefinitions[table]!.length).toList(),
          oldDefinitions[table],
          reason: table,
        );
      }
      expect(_otherSchema(upgraded), schema);
      expect(_columns(upgraded), {
        ...columns,
        'recovery_periods': [...columns['recovery_periods']!, 'name'],
        'voice_memos': [...columns['voice_memos']!, 'survival_note_id'],
        'survival_notes': [
          ...columns['survival_notes']!,
          'title',
          'published',
          'local_date',
          'revision',
        ],
        'daily_reflections': [
          ...columns['daily_reflections']!,
          'title',
          'practice_selected_card_id',
        ],
        'practice_entries': [
          'id',
          'period_id',
          'local_date',
          'card_id',
          'card_title',
          'card_text',
          'answer',
          'note',
          'note_document',
          'title',
          'completed',
        ],
        'reflection_practice_answers': [
          'reflection_id',
          'card_id',
          'title',
          'card_text',
          'observation',
          'note',
          'note_document',
        ],
      });
      expect(
        upgraded.select('SELECT * FROM reflection_practice_answers'),
        isEmpty,
      );
      final title = upgraded
          .select('PRAGMA table_info(daily_reflections)')
          .singleWhere((column) => column['name'] == 'title');
      expect(title['type'], 'TEXT');
      expect(title['notnull'], 0);
      expect(title['dflt_value'], isNull);
      expect(
        upgraded
            .select('SELECT title FROM daily_reflections')
            .map((r) => r.values.single),
        everyElement(isNull),
      );
      expect(upgraded.select('PRAGMA foreign_key_check'), isEmpty);
    },
  );

  test(
    'failed v21 reflection title upgrade keeps the old version and all data',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'voice-title-rollback-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final file = _legacy(dir);
      final old = sqlite.sqlite3.open(file.path);
      old.execute('ALTER TABLE daily_reflections ADD COLUMN title TEXT');
      final columns = _columns(old);
      final before = _rows(old, columns);
      old.dispose();
      final db = HajnalDatabase(NativeDatabase(file));
      await expectLater(
        db.customSelect('SELECT * FROM daily_reflections').get(),
        throwsA(anything),
      );
      await db.close();
      final failed = sqlite.sqlite3.open(file.path);
      addTearDown(failed.dispose);
      expect(failed.select('PRAGMA user_version').single.values.single, 20);
      expect(_columns(failed), columns);
      expect(_rows(failed, columns), before);
    },
  );
}
