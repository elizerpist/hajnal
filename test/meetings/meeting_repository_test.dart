import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart'
    hide MeetingOccurrence;
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/meetings/application/meeting_store.dart';
import 'package:hajnal/features/meetings/data/meeting_repository.dart';

void main() {
  late HajnalDatabase db;
  late MeetingRepository meetings;
  setUp(() async {
    db = HajnalDatabase(NativeDatabase.memory());
    final closed =
        DateTime(2026, 1, 5, 12).toUtc().millisecondsSinceEpoch ~/ 1000;
    final created = DateTime(2026, 1, 1).toUtc().millisecondsSinceEpoch ~/ 1000;
    await db.customStatement(
      "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES (1,'2026-01-01',$created,$closed)",
    );
    await db.customStatement(
      "INSERT INTO recovery_periods(id,start_local_date,created_at_utc) VALUES (2,'2026-01-05',$closed)",
    );
    meetings = MeetingRepository(db, now: () => DateTime(2026, 3, 1));
  });
  tearDown(() => db.close());

  test(
    'weekly range has stable independent occurrences, period and memory',
    () async {
      final id = await meetings.saveMeeting(
        MeetingDraft(
          name: 'Heti',
          startDay: DateTime(2026, 1, 5),
          startMinute: 600,
          endMinute: 660,
          weekdays: {1},
        ),
      );
      final range = await meetings
          .watchRange(DateTime(2026, 1, 1), DateTime(2026, 1, 20))
          .first;
      expect(range.map((e) => e.day.day), [5, 12, 19]);
      final a = await meetings.ensureOccurrence(id, DateTime(2026, 1, 5));
      final b = await meetings.ensureOccurrence(id, DateTime(2026, 1, 12));
      expect(await meetings.ensureOccurrence(id, DateTime(2026, 1, 5)), a);
      expect(a, isNot(b));
      final memory = await meetings.ensureMemory(a);
      await meetings.saveMemory(
        a,
        'Régi emlék',
        '[{"insert":"Régi emlék\\n"}]',
        expectedMemoryId: memory,
      );
      await meetings.setAttendance(a, true);
      await meetings.setAttendance(a, true);
      expect((await meetings.getOccurrence(a)).periodId, 1);
      await meetings.setAttendance(b, true);
      expect((await meetings.getOccurrence(b)).periodId, 2);
      await meetings.setAttendance(a, false);
      final retained = await meetings.getOccurrence(a);
      expect(retained.attended, false);
      expect(retained.memoryId, memory);
      expect(retained.body, 'Régi emlék');
      final edited = MeetingDraft(
        name: 'Heti változott',
        startDay: DateTime(2026, 1, 12),
        startMinute: 900,
        endMinute: 960,
        weekdays: {2},
      );
      await meetings.saveMeeting(edited, id: id);
      final after = await meetings.getOccurrence(a);
      expect(after.day, DateTime(2026, 1, 5));
      expect(after.startMinute, 600);
      expect(after.memoryId, memory);
      await (db.delete(
        db.meetingMemories,
      )..where((m) => m.id.equals(memory))).go();
      await expectLater(
        meetings.saveMemory(a, 'késői mentés', null, expectedMemoryId: memory),
        throwsStateError,
      );
      expect((await meetings.getOccurrence(a)).memoryId, isNull);
    },
  );

  test(
    'editing a series updates or drops only unrecorded occurrences',
    () async {
      MeetingDraft series({required Set<int> days, required int minute}) =>
          MeetingDraft(
            name: 'Heti',
            startDay: DateTime(2026, 1, 5),
            startMinute: minute,
            endMinute: minute + 60,
            weekdays: days,
          );
      final seriesId = await meetings.saveMeeting(
        series(days: {1}, minute: 600),
      );
      final visited = await meetings.ensureOccurrence(
        seriesId,
        DateTime(2026, 1, 5),
      );
      final openedOnly = await meetings.ensureOccurrence(
        seriesId,
        DateTime(2026, 1, 12),
      );
      final emptyMemory = await meetings.ensureOccurrence(
        seriesId,
        DateTime(2026, 1, 19),
      );
      await meetings.setAttendance(visited, true);
      final memory = await meetings.ensureMemory(emptyMemory);
      await meetings.saveMeeting(series(days: {1}, minute: 900), id: seriesId);
      expect((await meetings.getOccurrence(openedOnly)).startMinute, 900);
      expect((await meetings.getOccurrence(visited)).startMinute, 600);
      expect((await meetings.getOccurrence(emptyMemory)).memoryId, memory);
      await meetings.saveMeeting(series(days: {2}, minute: 900), id: seriesId);
      await expectLater(meetings.getOccurrence(openedOnly), throwsStateError);
      expect((await meetings.getOccurrence(visited)).startMinute, 600);
      expect((await meetings.getOccurrence(emptyMemory)).memoryId, memory);
    },
  );

  test(
    'a previously unassigned attendance keeps its stable null period',
    () async {
      final seriesId = await meetings.saveMeeting(
        MeetingDraft(
          name: 'Régi',
          startDay: DateTime(2025, 12, 31),
          startMinute: 600,
          endMinute: 660,
        ),
      );
      final occurrence = await meetings.ensureOccurrence(
        seriesId,
        DateTime(2025, 12, 31),
      );
      await meetings.setAttendance(occurrence, true);
      final memory = await meetings.ensureMemory(occurrence);
      expect((await meetings.getOccurrence(occurrence)).periodId, isNull);
      await db.customStatement(
        "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES (9,'2025-01-01',1,1767225600)",
      );
      await meetings.setAttendance(occurrence, true);
      await meetings.saveMemory(
        occurrence,
        'Régi emlék',
        null,
        expectedMemoryId: memory,
      );
      expect((await meetings.getOccurrence(occurrence)).periodId, isNull);
      expect(
        (await (db.select(
          db.meetingMemories,
        )..where((m) => m.id.equals(memory))).getSingle()).periodId,
        isNull,
      );
    },
  );

  test(
    'future memory acquires its period when attendance becomes possible',
    () async {
      var now = DateTime(2026, 1, 4);
      final repo = MeetingRepository(db, now: () => now);
      final series = await repo.saveMeeting(
        MeetingDraft(
          name: 'Jövő',
          startDay: DateTime(2026, 1, 5),
          startMinute: 780,
          endMinute: 840,
        ),
      );
      final occurrence = await repo.ensureOccurrence(
        series,
        DateTime(2026, 1, 5),
      );
      final memory = await repo.ensureMemory(occurrence);
      await repo.saveMemory(
        occurrence,
        'Előre írt',
        null,
        expectedMemoryId: memory,
      );
      expect((await repo.getOccurrence(occurrence)).periodId, isNull);
      now = DateTime(2026, 1, 6);
      await repo.setAttendance(occurrence, true);
      final saved = await repo.getOccurrence(occurrence);
      expect(saved.periodId, 2);
      expect(saved.body, 'Előre írt');
    },
  );

  test(
    'due future memories resolve only for selected period within its transaction',
    () async {
      var now = DateTime(2026, 1, 4);
      final repo = MeetingRepository(db, now: () => now);
      Future<int> memoryAt(int minute) async {
        final series = await repo.saveMeeting(
          MeetingDraft(
            name: 'Előre',
            startDay: DateTime(2026, 1, 5),
            startMinute: minute,
            endMinute: minute + 30,
          ),
        );
        return repo.ensureMemory(
          await repo.ensureOccurrence(series, DateTime(2026, 1, 5)),
        );
      }

      final old = await memoryAt(600), active = await memoryAt(780);
      now = DateTime(2026, 1, 6);
      await expectLater(
        db.transaction(() async {
          await repo.resolveDueMemoriesForPeriod(1);
          throw StateError('rollback');
        }),
        throwsStateError,
      );
      Future<MeetingMemory> memory(int id) => (db.select(
        db.meetingMemories,
      )..where((m) => m.id.equals(id))).getSingle();
      expect((await memory(old)).periodId, isNull);
      await db.transaction(() => repo.resolveDueMemoriesForPeriod(1));
      expect((await memory(old)).periodId, 1);
      expect((await memory(active)).periodId, isNull);
      expect((await memory(active)).periodResolved, false);
    },
  );

  test(
    'relapse day uses closing instant and before-period meetings stay unassigned',
    () async {
      Future<MeetingOccurrence> attended(DateTime day, int minute) async {
        final id = await meetings.saveMeeting(
          MeetingDraft(
            name: 'Alkalom',
            startDay: day,
            startMinute: minute,
            endMinute: minute + 30,
          ),
        );
        final occurrence = await meetings.ensureOccurrence(id, day);
        await meetings.setAttendance(occurrence, true);
        return meetings.getOccurrence(occurrence);
      }

      expect((await attended(DateTime(2026, 1, 5), 11 * 60)).periodId, 1);
      expect((await attended(DateTime(2026, 1, 5), 13 * 60)).periodId, 2);
      await db.customStatement(
        "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES (-20250101,'2025-01-01',1,1767225600)",
      );
      final earlier = await attended(DateTime(2025, 12, 31), 10 * 60);
      expect(earlier.attended, isTrue);
      expect(earlier.periodId, isNull);
    },
  );

  test(
    'future attendance is rejected and voice owners with equal ids remain isolated',
    () async {
      final id = await meetings.saveMeeting(
        MeetingDraft(
          name: 'Jövő',
          startDay: DateTime(2027, 1, 1),
          startMinute: 600,
          endMinute: 660,
        ),
      );
      final occurrence = await meetings.ensureOccurrence(
        id,
        DateTime(2027, 1, 1),
      );
      expect(() => meetings.setAttendance(occurrence, true), throwsStateError);
      final memory = await meetings.ensureMemory(occurrence);
      expect((await meetings.getOccurrence(occurrence)).periodId, isNull);
      await db.customStatement(
        "INSERT INTO daily_reflections(id,period_id,local_date) VALUES ($memory,1,'2026-01-02')",
      );
      final voice = VoiceRepository(db, (_) async => false);
      await voice.createPendingFor(
        'a' * 32,
        VoiceOwner.reflection(memory),
        DateTime.utc(2026),
      );
      await voice.createPendingFor(
        'b' * 32,
        VoiceOwner.meeting(memory),
        DateTime.utc(2026),
      );
      await voice.confirmStarted('a' * 32);
      await voice.confirmStarted('b' * 32);
      await voice.markReady(
        'a' * 32,
        const VoiceMedia(Duration(seconds: 1), 10),
      );
      await voice.markReady(
        'b' * 32,
        const VoiceMedia(Duration(seconds: 1), 10),
      );
      expect(
        (await voice.watchOwner(VoiceOwner.reflection(memory)).first).single.id,
        'a' * 32,
      );
      expect(
        (await voice.watchOwner(VoiceOwner.meeting(memory)).first).single.id,
        'b' * 32,
      );
      await voice.removeFor('b' * 32, VoiceOwner.meeting(memory));
      expect(
        (await voice.watchOwner(VoiceOwner.reflection(memory)).first).single.id,
        'a' * 32,
      );
      expect(await voice.cleanupTasks(), contains('b' * 32));
    },
  );
}
