import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import '../helpers/daily_slots_fixture.dart';

void main() {
  test('v9 upgrades without changing existing reflection documents', () async {
    final directory = await Directory.systemTemp.createTemp('hajnal-voice-v9-');
    final file = File('${directory.path}/data.db');
    var db = HajnalDatabase(NativeDatabase(file));
    await db.customStatement(
      "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (1,'2026-01-01',1)",
    );
    await db.customStatement(
      "INSERT INTO daily_reflections (id,period_id,local_date,body,body_document) VALUES (1,1,'2026-01-02','régi','{\"version\":1}')",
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
    old.execute('DROP TRIGGER IF EXISTS voice_memo_cleanup');
    old.execute('DROP TABLE IF EXISTS voice_memos');
    old.execute('DROP TABLE IF EXISTS voice_cleanup');
    old.execute('DROP TABLE IF EXISTS meeting_memories');
    old.execute('DROP TABLE IF EXISTS meeting_attendances');
    old.execute('DROP TABLE IF EXISTS meeting_occurrences');
    old.execute('DROP TABLE IF EXISTS meetings');
    old.execute('DROP TABLE IF EXISTS water_game');
    old.execute('DROP TABLE IF EXISTS water_milestones');
    old.execute('DROP TABLE IF EXISTS water_rewards');
    old.execute('DROP TABLE IF EXISTS water_tiles');
    old.execute('DROP TABLE IF EXISTS water_inventory');
    old.execute('DROP TABLE reflection_practice_answers');
    old.execute('ALTER TABLE daily_reflections DROP COLUMN title');
    old.execute('PRAGMA user_version=9');
    old.dispose();
    db = HajnalDatabase(NativeDatabase(file));
    final row = await db.select(db.dailyReflections).getSingle();
    expect(row.body, 'régi');
    expect(row.bodyDocument, '{"version":1}');
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
        'user_version',
      ),
      25,
    );
    final tables = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type='table'")
        .get();
    expect(
      tables.map((row) => row.read<String>('name')),
      containsAll(['voice_memos', 'voice_cleanup']),
    );
    await db.close();
    await directory.delete(recursive: true);
  });
}
