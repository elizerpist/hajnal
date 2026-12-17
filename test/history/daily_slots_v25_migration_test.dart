import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

Map<String, List<String>> _columns(sqlite.Database db) => {
  for (final table in db.select(
    "SELECT name FROM sqlite_master WHERE type='table'",
  ))
    table['name'] as String: [
      for (final col in db.select('PRAGMA table_info("${table['name']}")'))
        col['name'] as String,
    ],
};
Map<String, List<String>> _rows(
  sqlite.Database db,
  Map<String, List<String>> columns,
) => {
  for (final table in columns.entries)
    table.key: [
      for (final row in db.select(
        'SELECT rowid,${table.value.map((name) => '"$name"').join(',')} FROM "${table.key}"',
      ))
        jsonEncode(row.values.toList()),
    ]..sort(),
};

void main() {
  test(
    'v24 upgrades additively, freezing UTC panic day and preserving duplicate IDs/voice/name roundtrip',
    () async {
      final dir = await Directory.systemTemp.createTemp('hajnal-daily-v25-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/old.db');
      final old = sqlite.sqlite3.open(file.path);
      final schema =
          jsonDecode(
                File('drift_schemas/drift_schema_v24.json').readAsStringSync(),
              )
              as Map;
      for (final entity in schema['fixed_sql'] as List) {
        for (final statement in entity['sql'] as List) {
          if (statement['dialect'] == 'sqlite') {
            old.execute(statement['sql'] as String);
          }
        }
      }
      final instant =
          DateTime.utc(2026, 1, 2, 23, 45).millisecondsSinceEpoch ~/ 1000;
      old.execute('''
      INSERT INTO recovery_periods VALUES(8,'2026-01-01',1,2),(9,'2026-01-02',3,NULL);
      INSERT INTO daily_reflections(id,period_id,local_date,body,completed) VALUES(21,8,'2026-01-02','Old A',1),(22,9,'2026-01-02','Old B',1);
      INSERT INTO practice_entries(id,period_id,local_date,card_id,card_text,answer,completed) VALUES(31,8,'2026-01-02',10,'Snapshot A','remembered',1),(32,9,'2026-01-02',11,'Snapshot B','attempted',1);
      INSERT INTO survival_notes(id,body,created_at_utc,period_id) VALUES(91,'Old panic A',$instant,8),(92,'Old panic B',$instant,9);
      INSERT INTO voice_memos(memo_id,survival_note_id,created_at_utc,duration_ms,byte_length,state) VALUES('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',91,1,1000,128,'ready');
      PRAGMA user_version=24;
    ''');
      final columns = _columns(old), before = _rows(old, _columns(old));
      old.dispose();
      var db = HajnalDatabase(NativeDatabase(file));
      final notes = await db.select(db.survivalNotes).get();
      expect(notes.map((note) => note.id), [91, 92]);
      expect(notes.every((note) => note.localDate == '2026-01-02'), isTrue);
      expect(notes.every((note) => note.revision == 0), isTrue);
      expect(
        (await db.select(db.recoveryPeriods).get()).every(
          (period) => period.name == null,
        ),
        isTrue,
      );
      await db.close();
      final upgraded = sqlite.sqlite3.open(file.path);
      expect(_rows(upgraded, columns), before);
      expect(upgraded.select('PRAGMA user_version').single.values.single, 25);
      expect(upgraded.select('PRAGMA foreign_key_check'), isEmpty);
      upgraded.dispose();
      db = HajnalDatabase(NativeDatabase(file));
      await HistoryRepository(db).renamePeriod(8, '  Saved name  ');
      await db.close();
      final portable = await file.copy('${dir.path}/portable.db');
      db = HajnalDatabase(NativeDatabase(portable));
      expect(
        (await HistoryRepository(db).watch().first).first.name,
        'Saved name',
      );
      expect((await db.select(db.voiceMemos).getSingle()).survivalNoteId, 91);
      expect(
        (await db.select(db.survivalNotes).get())
            .map((note) => note.localDate)
            .toSet(),
        {'2026-01-02'},
      );
      await db.close();
    },
  );
}
