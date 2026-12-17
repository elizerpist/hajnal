import 'dart:io';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import '../helpers/daily_slots_fixture.dart';

void main() {
  test('v8 migration preserves old reflection and panic text', () async {
    final directory = await Directory.systemTemp.createTemp(
      'hajnal-editor-v8-',
    );
    final file = File('${directory.path}/data.db');
    var db = HajnalDatabase(NativeDatabase(file));
    await db.customStatement(
      "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (1,'2026-01-01',1)",
    );
    await db.customStatement(
      "INSERT INTO daily_reflections (period_id,local_date,body,note) VALUES (1,'2026-01-02','régi reflexió','régi jegyzet')",
    );
    await db.customStatement(
      "INSERT INTO survival_notes (body,created_at_utc,period_id) VALUES ('régi pánik',1,1)",
    );
    await db.close();
    final old = sqlite.sqlite3.open(file.path);
    removeV25FieldsForLegacyFixture(old);
    old.execute('DROP TABLE practice_entries');
    old.execute(
      'ALTER TABLE daily_reflections DROP COLUMN practice_selected_card_id',
    );
    old.execute('ALTER TABLE survival_notes DROP COLUMN title');
    old.execute('ALTER TABLE survival_notes DROP COLUMN published');
    old.execute('ALTER TABLE daily_reflections DROP COLUMN body_document');
    old.execute('ALTER TABLE daily_reflections DROP COLUMN note_document');
    old.execute('ALTER TABLE survival_notes DROP COLUMN body_document');
    old.execute('DROP TABLE IF EXISTS water_game');
    old.execute('DROP TABLE IF EXISTS water_milestones');
    old.execute('DROP TABLE IF EXISTS water_rewards');
    old.execute('DROP TABLE IF EXISTS water_tiles');
    old.execute('DROP TABLE IF EXISTS water_inventory');
    old.execute('DROP TABLE reflection_practice_answers');
    old.execute('ALTER TABLE daily_reflections DROP COLUMN title');
    old.execute('PRAGMA user_version=8');
    old.dispose();
    db = HajnalDatabase(NativeDatabase(file));
    final reflection = await db.select(db.dailyReflections).getSingle();
    final note = await db.select(db.survivalNotes).getSingle();
    expect(reflection.body, 'régi reflexió');
    expect(reflection.note, 'régi jegyzet');
    expect(reflection.bodyDocument, isNull);
    expect(reflection.noteDocument, isNull);
    expect(note.body, 'régi pánik');
    expect(note.bodyDocument, isNull);
    await db.close();
    await directory.delete(recursive: true);
  });

  test('editor documents have additive nullable storage columns', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    final reflection = await db
        .customSelect('PRAGMA table_info(daily_reflections)')
        .get();
    final notes = await db
        .customSelect('PRAGMA table_info(survival_notes)')
        .get();
    expect(
      reflection.map((r) => r.read<String>('name')),
      containsAll(['body_document', 'note_document']),
    );
    expect(notes.map((r) => r.read<String>('name')), contains('body_document'));
    await db.close();
  });
}
