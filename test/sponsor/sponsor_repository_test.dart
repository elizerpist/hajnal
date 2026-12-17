import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/sponsor/application/sponsor_store.dart';
import 'package:hajnal/features/sponsor/data/sponsor_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import '../helpers/daily_slots_fixture.dart';

void main() {
  test(
    'onboarding contact partial updates preserve other fields and appointments honor availability',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final store = SponsorRepository(db);
      await store.save('Anna', '123');
      await store.updateContact(
        sinceLocalDate: DateTime(2020, 3, 5),
        anytime: false,
      );
      await store.updateContact(phone: '456');
      var contact = (await store.watchContact().first)!;
      expect(contact.name, 'Anna');
      expect(contact.phone, '456');
      expect(contact.sinceLocalDate, DateTime(2020, 3, 5));
      expect(contact.anytime, false);
      await store.setAvailability(
        const SponsorTimeWindow(weekday: 1, startMinute: 600, endMinute: 720),
      );
      await expectLater(
        store.saveAppointment(DateTime(2026, 12, 7), 590),
        throwsStateError,
      );
      await store.saveAppointment(DateTime(2026, 12, 7), 600);
      expect((await store.watchAppointments().first).single.minute, 600);
      final backup = await store.saveBackup(name: 'Béla', phone: '42');
      await store.saveBackup(id: backup, name: 'Béla B.', phone: '43');
      expect((await store.watchBackups().first).single.phone, '43');
      await store.deleteBackup(backup);
      expect(await store.watchBackups().first, isEmpty);
      await db.close();
    },
  );

  test(
    'discussion is atomic, assigns stable identity and active period once, and period deletion preserves pending',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      var now = DateTime.utc(2026, 1, 1);
      final store = SponsorRepository(db, now: () => now);
      final id = await store.saveTopic('  Feladat  ');
      final pending = await store.saveTopic('Másik');
      await expectLater(
        store.discussTopic(id, 'tanulság', null),
        throwsStateError,
      );
      expect(
        (await store.watchTopics().first)
            .firstWhere((t) => t.id == id)
            .discussedAtUtc,
        isNull,
      );
      await db.customStatement(
        "INSERT INTO recovery_periods (start_local_date,created_at_utc) VALUES ('2026-01-01', 1)",
      );
      await store.discussTopic(id, 'tanulság', '{"ops":[]}');
      now = DateTime.utc(2026, 1, 2);
      await store.discussTopic(id, 'nem ismétlődik', null);
      await store.updateTakeaway(id, 'Új cím', 'javítva', null);
      final topic = (await store.watchTopics().first).firstWhere(
        (t) => t.id == id,
      );
      expect(topic.title, 'Új cím');
      expect(topic.discussedAtUtc, DateTime.utc(2026, 1, 1));
      expect(topic.discussedPeriodId, 1);
      expect(topic.takeaway, 'javítva');
      await store.deleteDiscussedForPeriod(1);
      expect((await store.watchTopics().first).single.id, pending);
      await store.clearTopics();
      expect(await store.watchTopics().first, isEmpty);
      await db.close();
    },
  );

  test('v11 upgrade preserves existing sponsor and recovery records', () async {
    final dir = await Directory.systemTemp.createTemp('hajnal-sponsor-v11-');
    final file = File('${dir.path}/data.db');
    var db = HajnalDatabase(NativeDatabase(file));
    await SponsorRepository(db).save('Régi név', '123');
    await db.customStatement(
      "INSERT INTO recovery_periods (start_local_date,created_at_utc) VALUES ('2026-01-01', 1)",
    );
    await db.customStatement(
      "INSERT INTO onboarding_profiles (id, motivation, modules, completed) VALUES (1, 'ok', 7, 1)",
    );
    await db.customStatement(
      "INSERT INTO meetings (name, start_local_date, start_minute, end_minute) VALUES ('Gyűlés', '2026-01-02', 600, 660)",
    );
    await db.customStatement(
      "INSERT INTO daily_reflections (period_id, local_date, body) VALUES (1, '2026-01-02', 'régi reflexió')",
    );
    await db.customStatement(
      "INSERT INTO voice_memos (memo_id, reflection_id, created_at_utc, duration_ms, byte_length, state) VALUES ('memo-1', 1, 10, 100, 50, 'ready')",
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
    old.execute('DROP TABLE sponsor_topics');
    old.execute('DROP TABLE sponsor_appointments');
    old.execute('DROP TABLE sponsor_backup_contacts');
    old.execute('DROP TABLE sponsor_availability');
    old.execute('ALTER TABLE sponsor_contacts DROP COLUMN since_local_date');
    old.execute('ALTER TABLE sponsor_contacts DROP COLUMN anytime');
    old.execute('DROP TABLE IF EXISTS water_game');
    old.execute('DROP TABLE IF EXISTS water_milestones');
    old.execute('DROP TABLE IF EXISTS water_rewards');
    old.execute('DROP TABLE IF EXISTS water_tiles');
    old.execute('DROP TABLE IF EXISTS water_inventory');
    old.execute('ALTER TABLE voice_memos DROP COLUMN display_title');
    old.execute('DROP TABLE reflection_practice_answers');
    old.execute('ALTER TABLE daily_reflections DROP COLUMN title');
    old.execute('PRAGMA user_version=11');
    old.dispose();
    db = HajnalDatabase(NativeDatabase(file));
    final contact = (await SponsorRepository(db).watchContact().first)!;
    expect(contact.name, 'Régi név');
    expect(contact.phone, '123');
    expect(contact.anytime, isTrue);
    expect((await db.select(db.recoveryPeriods).get()).length, 1);
    expect((await db.select(db.onboardingProfiles).getSingle()).modules, 7);
    expect((await db.select(db.meetings).getSingle()).name, 'Gyűlés');
    expect(
      (await db.select(db.dailyReflections).getSingle()).body,
      'régi reflexió',
    );
    expect((await db.select(db.voiceMemos).getSingle()).memoId, 'memo-1');
    await db.close();
    await dir.delete(recursive: true);
  });
}
