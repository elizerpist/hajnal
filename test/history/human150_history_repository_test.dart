import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/history/data/history_deletion_repository.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/sponsor/data/sponsor_repository.dart';
import 'package:hajnal/features/meetings/data/meeting_repository.dart';
import 'history_deletion_test.dart' show populate, count;

void main() {
  test(
    'summary counts exact period records; read/cancel writes nothing; confirmed deletion preserves other owners',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await populate(db);
      await db.customStatement(
        "INSERT INTO meeting_occurrences (id, meeting_id, local_date, start_minute, end_minute) VALUES (2, 1, '2024-02-10', 600, 660)",
      );
      await db.customStatement(
        'INSERT INTO meeting_attendances (occurrence_id, period_id) VALUES (2, 2)',
      );
      await db.customStatement(
        "INSERT INTO sponsor_topics (id, title, created_at_utc, updated_at_utc, discussed_at_utc, discussed_period_id) VALUES (1, 'Régi', 1705000000, 1705000000, 1705000000, 1), (2, 'Másik', 1707000000, 1707000000, 1707000000, 2), (3, 'Régi második', 1705000000, 1705000000, 1705000000, 1)",
      );
      await db.customStatement(
        "INSERT INTO sponsor_contacts (id, name) VALUES (1, 'Globális kontakt')",
      );
      await db.customStatement(
        "INSERT INTO meeting_occurrences (id, meeting_id, local_date, start_minute, end_minute) VALUES (3, 1, '2024-01-20', 600, 660), (4, 1, '2024-02-20', 600, 660)",
      );
      await db.customStatement(
        "INSERT INTO meeting_memories (id, occurrence_id, period_resolved, body) VALUES (3, 3, 0, 'Régi feloldatlan'), (4, 4, 0, 'Másik feloldatlan')",
      );
      final repository = HistoryRepository(db);
      final before = await db
          .customSelect('SELECT total_changes() AS n')
          .getSingle();
      final summary = await repository.readPeriodSummary(1);
      expect(
        summary.meetings,
        2,
        reason:
            'attendance plus memory is one meeting; unresolved due memory is included',
      );
      expect(summary.sponsorTopics, 2);
      final after = await db
          .customSelect('SELECT total_changes() AS n')
          .getSingle();
      expect(after.read<int>('n'), before.read<int>('n'));
      await expectLater(
        repository.readPeriodSummary(2),
        throwsStateError,
        reason: 'active period cannot be deleted',
      );
      expect(
        (await (db.select(
          db.meetingMemories,
        )..where((m) => m.id.equals(3))).getSingle()).periodResolved,
        isFalse,
      );
      final sponsor = SponsorRepository(db);
      final meetings = MeetingRepository(db);
      await HistoryDeletionRepository(
        db,
        resolveDueMemoriesForPeriod: meetings.resolveDueMemoriesForPeriod,
        deleteDiscussedForPeriod: sponsor.deleteDiscussedForPeriod,
      ).deletePeriod(1);
      expect(await count(db, 'recovery_periods'), 1);
      expect(await count(db, 'meeting_attendances'), 1);
      expect(await count(db, 'sponsor_topics'), 1);
      final remainingMemory = await db.select(db.meetingMemories).getSingle();
      expect(remainingMemory.id, 4);
      expect(remainingMemory.periodResolved, isFalse);
      expect(remainingMemory.periodId, isNull);
      expect(await count(db, 'meetings'), 1);
      expect(await count(db, 'sponsor_contacts'), 1);
      expect(await count(db, 'daily_reflections'), 1);
    },
  );
}
