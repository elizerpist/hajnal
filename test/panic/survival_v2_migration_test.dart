import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart' show MigrationStrategy;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide SurvivalSession;
import 'package:hajnal/features/panic/data/panic_repository.dart';
import 'package:hajnal/features/panic/application/survival_variant.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

File _v22(Directory directory) {
  final file = File('${directory.path}/v22.db');
  final old = sqlite.sqlite3.open(file.path);
  try {
    final schema =
        jsonDecode(
              File('drift_schemas/drift_schema_v22.json').readAsStringSync(),
            )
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
      INSERT INTO recovery_periods (id,start_local_date,created_at_utc,closed_at_utc) VALUES (9,'2026-01-01',1,NULL);
      INSERT INTO survival_sessions VALUES (1,'{"legacy":"untouched"}');
      INSERT INTO survival_notes(id,body,created_at_utc,period_id) VALUES (18,'Old panic',1,9);
      INSERT INTO daily_reflections(id,period_id,local_date,body,note,completed,title)
      VALUES (37,9,'2026-01-02','Old writing','Old answer',1,'Old title');
      INSERT INTO meetings(id,name,start_local_date,start_minute,end_minute)
      VALUES (11,'Old meeting','2026-01-02',600,660);
      INSERT INTO meeting_occurrences VALUES (21,11,'2026-01-02',600,660);
      INSERT INTO meeting_memories(id,occurrence_id,period_id,body) VALUES (31,21,9,'Old memory');
      INSERT INTO voice_memos VALUES
      ('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',37,NULL,1,24000,512,'ready','Old title'),
      ('bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',NULL,31,2,68000,1024,'ready',NULL),
      ('cccccccccccccccccccccccccccccccc',37,NULL,3,0,0,'pending',NULL);
      INSERT INTO voice_cleanup VALUES ('dddddddddddddddddddddddddddddddd');
      INSERT INTO lock_settings(id,mode,credential_slot) VALUES (1,1,'synthetic');
      INSERT INTO style_settings VALUES (1,7,'{}');
      PRAGMA user_version=22;
    ''');
    expect(old.select('PRAGMA foreign_key_check'), isEmpty);
  } finally {
    old.dispose();
  }
  return file;
}

Map<String, List<String>> _columns(sqlite.Database db) => {
  for (final table in db.select(
    "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name",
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
        'SELECT rowid,${table.value.map((c) => '"$c"').join(',')} FROM "${table.key}"',
      ))
        if (!(table.key == 'sqlite_sequence' &&
            row['name'] == 'practice_entries'))
          jsonEncode(row.values.toList()),
    ]..sort(),
};

class _FailAfterUpgrade extends HajnalDatabase {
  _FailAfterUpgrade(super.executor);
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) => transaction(() async {
      await super.migration.onUpgrade(m, from, to);
      throw StateError('synthetic rollback');
    }),
    beforeOpen: super.migration.beforeOpen,
  );
}

void main() {
  test(
    'v22 upgrade preserves every old value and adds true panic FK ownership',
    () async {
      final dir = await Directory.systemTemp.createTemp('panic-v23-');
      addTearDown(() => dir.delete(recursive: true));
      final file = _v22(dir);
      final old = sqlite.sqlite3.open(file.path);
      final columns = _columns(old);
      final rows = _rows(old, columns);
      old.dispose();
      final db = HajnalDatabase(NativeDatabase(file));
      await db.customSelect('SELECT * FROM survival_notes').get();
      await db.close();
      final updated = sqlite.sqlite3.open(file.path);
      addTearDown(updated.dispose);
      expect(updated.select('PRAGMA user_version').single.values.single, 25);
      expect(_rows(updated, columns), rows);
      expect(
        updated
            .select('SELECT title,published FROM survival_notes')
            .single
            .values,
        [null, 1],
      );
      expect(
        updated
            .select('SELECT survival_note_id FROM voice_memos')
            .map((r) => r.values.single),
        everyElement(isNull),
      );
      expect(updated.select('PRAGMA foreign_key_check'), isEmpty);
      updated.execute('PRAGMA foreign_keys=ON');
      updated.execute(
        "INSERT INTO voice_memos(memo_id,survival_note_id,created_at_utc,state) VALUES ('eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee',18,4,'ready')",
      );
      expect(
        () => updated.execute(
          "INSERT INTO voice_memos(memo_id,created_at_utc) VALUES ('ffffffffffffffffffffffffffffffff',4)",
        ),
        throwsA(isA<sqlite.SqliteException>()),
      );
      expect(
        () => updated.execute(
          "INSERT INTO voice_memos(memo_id,reflection_id,survival_note_id,created_at_utc) VALUES ('ffffffffffffffffffffffffffffffff',37,18,4)",
        ),
        throwsA(isA<sqlite.SqliteException>()),
      );
      updated.execute('DELETE FROM survival_notes WHERE id=18');
      expect(
        updated.select(
          "SELECT memo_id FROM voice_cleanup WHERE memo_id='eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee'",
        ),
        hasLength(1),
      );
      expect(updated.select('SELECT * FROM voice_memos'), hasLength(3));
    },
  );

  test(
    'failed migration rolls back version, schema and all original rows',
    () async {
      final dir = await Directory.systemTemp.createTemp('panic-v23-rollback-');
      addTearDown(() => dir.delete(recursive: true));
      final file = _v22(dir);
      final old = sqlite.sqlite3.open(file.path);
      final columns = _columns(old);
      final rows = _rows(old, columns);
      final schema = old
          .select('SELECT type,name,sql FROM sqlite_master ORDER BY type,name')
          .map((r) => jsonEncode(r.values.toList()))
          .toList();
      old.dispose();
      final db = _FailAfterUpgrade(NativeDatabase(file));
      await expectLater(
        db.customSelect('SELECT * FROM survival_notes').get(),
        throwsA(anything),
      );
      await db.close();
      final failed = sqlite.sqlite3.open(file.path);
      addTearDown(failed.dispose);
      expect(failed.select('PRAGMA user_version').single.values.single, 22);
      expect(_columns(failed), columns);
      expect(_rows(failed, columns), rows);
      expect(
        failed
            .select(
              'SELECT type,name,sql FROM sqlite_master ORDER BY type,name',
            )
            .map((r) => jsonEncode(r.values.toList())),
        schema,
      );
    },
  );

  test(
    'portable database snapshot retains both sessions and panic audio IDs',
    () async {
      final dir = await Directory.systemTemp.createTemp('panic-snapshot-');
      addTearDown(() => dir.delete(recursive: true));
      final source = File('${dir.path}/source.db');
      final db = HajnalDatabase(NativeDatabase(source));
      await db.customStatement(
        "INSERT INTO recovery_periods (id,start_local_date,created_at_utc,closed_at_utc) VALUES (9,'2026-01-01',1,NULL)",
      );
      final legacy = PanicRepository(db),
          v2 = PanicRepository(db, variant: SurvivalVariant.v2);
      await legacy.saveSession(
        SurvivalSession(startedAt: DateTime.utc(2026), note: 'legacy'),
      );
      final draft = await v2.ensureDraft(
        SurvivalSession(
          startedAt: DateTime.utc(2026),
          title: 'Title',
          note: 'draft',
        ),
        DateTime.utc(2026),
      );
      await db.customStatement(
        "INSERT INTO voice_memos(memo_id,survival_note_id,created_at_utc,state,duration_ms,byte_length) VALUES ('eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee',?,1,'ready',1000,512)",
        [draft],
      );
      await db.close();
      final snapshot = await source.copy('${dir.path}/portable.db');
      final restored = HajnalDatabase(NativeDatabase(snapshot));
      addTearDown(restored.close);
      expect((await PanicRepository(restored).loadSession())!.note, 'legacy');
      final session = (await PanicRepository(
        restored,
        variant: SurvivalVariant.v2,
      ).loadSession())!;
      expect(session.draftNoteId, draft);
      expect(session.title, 'Title');
      final memo = (await restored.select(restored.voiceMemos).get()).single;
      expect(memo.survivalNoteId, draft);
      expect(memo.memoId, 'e' * 32);
      expect(
        await restored.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
    },
  );
}
