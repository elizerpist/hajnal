import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show MigrationStrategy;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import '../helpers/daily_slots_fixture.dart';

// Frozen v21 schema and synthetic records in every table, never a personal save.
File _v21(Directory directory) {
  final file = File('${directory.path}/v21.db');
  final old = sqlite.sqlite3.open(file.path);
  try {
    final schema =
        jsonDecode(
              File('drift_schemas/drift_schema_v21.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    for (final entity in schema['fixed_sql'] as List) {
      for (final statement in entity['sql'] as List) {
        if (statement['dialect'] == 'sqlite') {
          old.execute(statement['sql'] as String);
        }
      }
    }
    old.execute(r'''
      CREATE TRIGGER voice_memo_cleanup AFTER DELETE ON voice_memos
      BEGIN INSERT OR IGNORE INTO voice_cleanup(memo_id) VALUES (OLD.memo_id); END;
      INSERT INTO recovery_periods VALUES
        (9,'2026-01-01',1,NULL),(10,'2025-01-01',2,3);
      INSERT INTO artwork_overrides VALUES ('role','synthetic.svg','revision');
      INSERT INTO lock_settings(id,mode,credential_slot) VALUES (1,1,'synthetic');
      INSERT INTO onboarding_profiles VALUES (1,'Synthetic',7,1);
      INSERT INTO sponsor_contacts(id,name,phone) VALUES (1,'Synthetic','123');
      INSERT INTO sponsor_availability VALUES (1,600,660,1);
      INSERT INTO sponsor_backup_contacts VALUES (7,'Synthetic','456');
      INSERT INTO sponsor_appointments VALUES (8,'2026-01-02',600);
      INSERT INTO sponsor_topics(id,title,created_at_utc,updated_at_utc,discussed_at_utc,discussed_period_id)
        VALUES (12,'Synthetic topic',1,2,3,9);
      INSERT INTO onboarding_drafts VALUES (1,'{}');
      INSERT INTO style_settings VALUES (1,7,'{}');
      INSERT INTO survival_sessions VALUES (1,'{}');
      INSERT INTO survival_notes(id,body,created_at_utc,period_id)
        VALUES (18,'Synthetic note',1,9);
      INSERT INTO practice_cards(id,card_text,title,status,created_at_utc,updated_at_utc)
        VALUES (51,'Practice A','Same title','active',1,2),
          (52,'Practice B','Same title','paused',3,4);
      INSERT INTO daily_reflections(id,period_id,local_date,body,note,completed,title)
        VALUES (37,9,'2026-01-02','Old writing','Old answer',1,'Old title');
      INSERT INTO daily_reflections(id,period_id,local_date,practice_snapshot,observation,note,note_document,completed)
        VALUES (38,10,'2025-01-02','{"title":"Same title","text":"Legacy practice"}',
          'remembered','Legacy answer','{"version":1,"format":"quill-delta","ops":[{"insert":"Legacy answer\n"}]}',1);
      INSERT INTO meetings(id,name,start_local_date,start_minute,end_minute)
        VALUES (11,'Synthetic meeting','2026-01-02',600,660);
      INSERT INTO meeting_occurrences VALUES (21,11,'2026-01-02',600,660);
      INSERT INTO meeting_attendances VALUES (21,9);
      INSERT INTO meeting_memories(id,occurrence_id,period_id,body)
        VALUES (31,21,9,'Synthetic memory');
      INSERT INTO voice_memos VALUES
        ('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',37,NULL,1,24000,512,'ready','Old voice'),
        ('bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',NULL,31,2,68000,1024,'ready',NULL),
        ('cccccccccccccccccccccccccccccccc',37,NULL,3,0,0,'pending',NULL);
      INSERT INTO voice_cleanup VALUES ('dddddddddddddddddddddddddddddddd');
      INSERT INTO water_game(id,revision,board_seed) VALUES (1,7,123);
      INSERT INTO water_inventory VALUES ('straight',8);
      INSERT INTO water_tiles VALUES (14,15,'straight',0,'straight_meadow',42,1);
      INSERT INTO water_milestones VALUES ('csillagvonat',13,13,1,3);
      INSERT INTO water_rewards VALUES ('rambo_panda',1);
      PRAGMA user_version=21;
    ''');
    expect(old.select('PRAGMA foreign_key_check'), isEmpty);
  } finally {
    old.dispose();
  }
  return file;
}

List<String> _schema(sqlite.Database db) => [
  for (final row in db.select(
    "SELECT type,name,tbl_name,sql FROM sqlite_master WHERE NOT(type='table' AND name IN ('survival_notes','voice_memos','daily_reflections','practice_entries','recovery_periods')) AND name NOT IN ('voice_panic_order','voice_memo_cleanup','practice_entry_day_card') ORDER BY type,name",
  ))
    jsonEncode(row.values.toList()),
];

Map<String, List<String>> _rows(sqlite.Database db) => {
  for (final table in db.select(
    "SELECT name FROM sqlite_master WHERE type='table' AND name <> 'practice_entries' ORDER BY name",
  ))
    table['name'] as String: [
      for (final row in db.select('SELECT rowid,* FROM "${table['name']}"'))
        if (!(table['name'] == 'sqlite_sequence' &&
            row['name'] == 'practice_entries'))
          jsonEncode([
            for (final entry in row.entries)
              if (!isV25DailySlotColumn(table['name'] as String, entry.key) &&
                  !(table['name'] == 'survival_notes' &&
                      ['title', 'published'].contains(entry.key)) &&
                  !(table['name'] == 'voice_memos' &&
                      entry.key == 'survival_note_id') &&
                  !(table['name'] == 'daily_reflections' &&
                      entry.key == 'practice_selected_card_id') &&
                  // Exact synthetic legacy row moves its practice fields to
                  // the independent entry; assert every moved value below.
                  !(table['name'] == 'daily_reflections' &&
                      row['id'] == 38 &&
                      [
                        'practice_snapshot',
                        'observation',
                        'note',
                        'note_document',
                        'completed',
                      ].contains(entry.key)))
                entry.value,
          ]),
    ]..sort(),
};

({Map<String, List<String>> rows, List<String> schema}) _snapshot(File file) {
  final db = sqlite.sqlite3.open(file.path);
  try {
    return (rows: _rows(db), schema: _schema(db));
  } finally {
    db.dispose();
  }
}

class _FailAfterUpgradeDatabase extends HajnalDatabase {
  _FailAfterUpgradeDatabase(super.executor);

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) => transaction(() async {
      await super.migration.onUpgrade(m, from, to);
      throw StateError('Synthetic failure after table creation');
    }),
    beforeOpen: super.migration.beforeOpen,
  );
}

void main() {
  test(
    'v21 adds answer table and panic ownership preserving every existing value',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'reflection-answer-v21-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final file = _v21(dir);
      final (:rows, :schema) = _snapshot(file);
      final before = rows;
      expect(before.values, everyElement(isNotEmpty));

      final db = HajnalDatabase(NativeDatabase(file));
      addTearDown(db.close);
      await db.customSelect('SELECT * FROM daily_reflections').get();
      await db.close();
      final upgraded = sqlite.sqlite3.open(file.path);
      addTearDown(upgraded.dispose);
      expect(upgraded.select('PRAGMA user_version').single.values.single, 25);
      final after = _rows(upgraded);
      expect(after.remove('reflection_practice_answers'), isEmpty);
      expect(after, before);
      expect(
        upgraded
            .select('SELECT completed FROM daily_reflections WHERE id=38')
            .single['completed'],
        0,
      );
      final migrated = upgraded.select('SELECT * FROM practice_entries').single;
      expect(migrated['answer'], 'remembered');
      expect(migrated['card_id'], isNull);
      expect(migrated['title'], isNull);
      expect(migrated['card_title'], 'Same title');
      expect(migrated['period_id'], 10);
      expect(migrated['local_date'], '2025-01-02');
      expect(migrated['card_text'], 'Legacy practice');
      expect(migrated['note'], 'Legacy answer');
      expect(
        migrated['note_document'],
        '{"version":1,"format":"quill-delta","ops":[{"insert":"Legacy answer\\n"}]}',
      );
      final moved = upgraded
          .select(
            'SELECT practice_snapshot,observation,note,note_document FROM daily_reflections WHERE id=38',
          )
          .single;
      expect(moved.values, [null, null, '', null]);
      expect(
        _schema(
          upgraded,
        ).where((row) => !row.contains('reflection_practice_answers')).toList(),
        schema,
      );
      final columns = upgraded.select(
        'PRAGMA table_info(reflection_practice_answers)',
      );
      expect(columns.map((c) => c['name']), [
        'reflection_id',
        'card_id',
        'title',
        'card_text',
        'observation',
        'note',
        'note_document',
      ]);
      expect(columns.where((c) => c['pk'] != 0).map((c) => c['name']), [
        'reflection_id',
        'card_id',
      ]);
      expect(columns.map((c) => [c['type'], c['notnull'], c['dflt_value']]), [
        ['INTEGER', 1, null],
        ['INTEGER', 1, null],
        ['TEXT', 0, null],
        ['TEXT', 1, null],
        ['TEXT', 0, null],
        ['TEXT', 1, "''"],
        ['TEXT', 0, null],
      ]);
      final links = upgraded.select(
        'PRAGMA foreign_key_list(reflection_practice_answers)',
      );
      expect(links, hasLength(1));
      expect(links.single['table'], 'daily_reflections');
      expect(links.single['from'], 'reflection_id');
      expect(links.single['on_delete'], 'CASCADE');
      expect(upgraded.select('PRAGMA foreign_key_check'), isEmpty);
      expect(
        upgraded.select('PRAGMA integrity_check').single.values.single,
        'ok',
      );
    },
  );

  test(
    'answer keys survive card deletion and reflection deletion cascades',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'reflection-answer-links-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final file = _v21(dir);
      final db = HajnalDatabase(NativeDatabase(file));
      addTearDown(db.close);
      const document =
          r'{"version":1,"format":"quill-delta","ops":[{"insert":"Answer A\n","attributes":{"bold":true}}]}';
      await db.customStatement(
        '''INSERT INTO reflection_practice_answers
      (reflection_id,card_id,title,card_text,observation,note,note_document) VALUES
      (37,51,'Same title','Practice A','attempted','Answer A',?),
      (37,52,'Same title','Practice B','remembered','Answer B',NULL)''',
        [document],
      );
      await expectLater(
        db.customStatement('''INSERT INTO reflection_practice_answers
        (reflection_id,card_id,card_text) VALUES (37,51,'duplicate')'''),
        throwsA(anything),
      );
      await expectLater(
        db.customStatement('''INSERT INTO reflection_practice_answers
        (reflection_id,card_id,card_text) VALUES (999,51,'orphan')'''),
        throwsA(anything),
      );
      await db.customStatement('DELETE FROM practice_cards WHERE id=51');
      await db.close();
      final restored = HajnalDatabase(NativeDatabase(file));
      addTearDown(restored.close);
      final answers = await restored
          .customSelect(
            'SELECT * FROM reflection_practice_answers ORDER BY card_id',
          )
          .get();
      expect(answers.map((r) => r.read<int>('card_id')), [51, 52]);
      expect(answers.map((r) => r.read<String>('note')), [
        'Answer A',
        'Answer B',
      ]);
      expect(answers.first.read<String>('note_document'), document);
      expect(answers.first.read<String>('card_text'), 'Practice A');
      await restored.customStatement(
        'DELETE FROM daily_reflections WHERE id=37',
      );
      expect(
        await restored
            .customSelect('SELECT * FROM reflection_practice_answers')
            .get(),
        isEmpty,
      );
      expect(
        await restored.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
    },
  );

  test(
    'failure after creating answer table rolls back table version and every record',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'reflection-answer-rollback-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final file = _v21(dir);
      final (:rows, :schema) = _snapshot(file);
      final before = rows;
      final db = _FailAfterUpgradeDatabase(NativeDatabase(file));
      addTearDown(db.close);
      await expectLater(
        db.customSelect('SELECT * FROM daily_reflections').get(),
        throwsA(isA<StateError>()),
      );
      await db.close();
      final failed = sqlite.sqlite3.open(file.path);
      addTearDown(failed.dispose);
      expect(failed.select('PRAGMA user_version').single.values.single, 21);
      expect(_rows(failed), before);
      expect(_schema(failed), schema);
      expect(
        failed.select(
          "SELECT name FROM sqlite_master WHERE name='practice_entries'",
        ),
        isEmpty,
      );
      expect(
        failed
            .select('PRAGMA table_info(daily_reflections)')
            .any((c) => c['name'] == 'practice_selected_card_id'),
        isFalse,
      );
      expect(
        failed
            .select('SELECT completed FROM daily_reflections WHERE id=38')
            .single['completed'],
        1,
      );
    },
  );
}
