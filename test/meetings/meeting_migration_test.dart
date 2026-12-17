import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import '../helpers/daily_slots_fixture.dart';

void main() {
  test('v10 voice metadata and cleanup queue survive with no new cleanup tasks', () async {
    final directory = await Directory.systemTemp.createTemp(
      'hajnal-meetings-v10-',
    );
    final file = File('${directory.path}/data.db');
    var db = HajnalDatabase(NativeDatabase(file));
    await db.customStatement(
      "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (1,'2026-01-01',1)",
    );
    await db.customStatement(
      "INSERT INTO daily_reflections (id,period_id,local_date,body) VALUES (1,1,'2026-01-02','régi')",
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
    old.execute('DROP TRIGGER voice_memo_cleanup');
    old.execute('DROP TABLE voice_memos');
    old.execute('DROP TABLE meeting_memories');
    old.execute('DROP TABLE meeting_attendances');
    old.execute('DROP TABLE meeting_occurrences');
    old.execute('DROP TABLE meetings');
    old.execute(
      'CREATE TABLE voice_memos (memo_id TEXT NOT NULL PRIMARY KEY, reflection_id INTEGER NOT NULL REFERENCES daily_reflections(id) ON DELETE CASCADE, created_at_utc INTEGER NOT NULL, duration_ms INTEGER NOT NULL DEFAULT 0, byte_length INTEGER NOT NULL DEFAULT 0, state TEXT NOT NULL DEFAULT \'pending\')',
    );
    old.execute(
      'CREATE INDEX voice_reflection_order ON voice_memos(reflection_id,created_at_utc,memo_id)',
    );
    old.execute(
      'CREATE TRIGGER voice_memo_cleanup AFTER DELETE ON voice_memos BEGIN INSERT OR IGNORE INTO voice_cleanup(memo_id) VALUES (OLD.memo_id); END',
    );
    old.execute(
      "INSERT INTO voice_memos VALUES ('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',1,12,1200,100,'ready')",
    );
    old.execute(
      "INSERT INTO voice_cleanup VALUES ('bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb')",
    );
    old.execute('DROP TABLE IF EXISTS water_game');
    old.execute('DROP TABLE IF EXISTS water_milestones');
    old.execute('DROP TABLE IF EXISTS water_rewards');
    old.execute('DROP TABLE IF EXISTS water_tiles');
    old.execute('DROP TABLE IF EXISTS water_inventory');
    old.execute('DROP TABLE reflection_practice_answers');
    old.execute('ALTER TABLE daily_reflections DROP COLUMN title');
    old.execute('PRAGMA user_version=10');
    old.dispose();
    db = HajnalDatabase(NativeDatabase(file));
    final row = await db.select(db.voiceMemos).getSingle();
    expect(row.memoId, 'a' * 32);
    expect(row.reflectionId, 1);
    expect(row.meetingMemoryId, isNull);
    expect(row.durationMs, 1200);
    expect(row.byteLength, 100);
    expect(row.state, 'ready');
    expect((await db.select(db.voiceCleanup).get()).map((x) => x.memoId), [
      'b' * 32,
    ]);
    expect(
      () => db.customStatement(
        "INSERT INTO voice_memos(memo_id,created_at_utc) VALUES ('bad',1)",
      ),
      throwsA(anything),
    );
    await db.customStatement(
      "INSERT INTO meetings(id,name,start_local_date,start_minute,end_minute) VALUES (1,'M','2026-01-03',600,660)",
    );
    await db.customStatement(
      "INSERT INTO meeting_occurrences(id,meeting_id,local_date,start_minute,end_minute) VALUES (1,1,'2026-01-03',600,660)",
    );
    await db.customStatement(
      'INSERT INTO meeting_memories(id,occurrence_id) VALUES (1,1)',
    );
    await expectLater(
      db.customStatement(
        "INSERT INTO voice_memos(memo_id,reflection_id,meeting_memory_id,created_at_utc) VALUES ('two',1,1,1)",
      ),
      throwsA(anything),
    );
    await expectLater(
      db.customStatement(
        "INSERT INTO voice_memos(memo_id,meeting_memory_id,created_at_utc) VALUES ('orphan',999,1)",
      ),
      throwsA(anything),
    );

    await db.close();
    await directory.delete(recursive: true);
  });
}
