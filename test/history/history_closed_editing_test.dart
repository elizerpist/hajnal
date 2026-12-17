import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/editor/domain/editor_document.dart';
import 'package:hajnal/features/meetings/application/meeting_memory_controller.dart';
import 'package:hajnal/features/meetings/application/meeting_store.dart';
import 'package:hajnal/features/meetings/data/meeting_repository.dart';
import 'package:hajnal/features/panic/data/panic_repository.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/reflection/data/practice_entry_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';

void main() {
  test(
    'closed-period edits keep all four exact owners and historical fields',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final closed = await db
          .into(db.recoveryPeriods)
          .insert(
            RecoveryPeriodsCompanion.insert(
              startLocalDate: '2025-01-01',
              createdAtUtc: DateTime.utc(2025, 1, 1),
              closedAtUtc: drift.Value(DateTime.utc(2025, 3, 1)),
            ),
          );
      final active = await db
          .into(db.recoveryPeriods)
          .insert(
            RecoveryPeriodsCompanion.insert(
              startLocalDate: '2025-03-01',
              createdAtUtc: DateTime.utc(2025, 3, 1),
            ),
          );
      final reflectionId = await db
          .into(db.dailyReflections)
          .insert(
            DailyReflectionsCompanion.insert(
              periodId: closed,
              localDate: '2025-02-05',
              body: const drift.Value('Eredeti reflexió'),
              completed: const drift.Value(true),
            ),
          );
      final practiceId = await db
          .into(db.practiceEntries)
          .insert(
            PracticeEntriesCompanion.insert(
              periodId: closed,
              localDate: '2025-02-05',
              cardId: const drift.Value(7),
              cardTitle: const drift.Value('Történeti kártya'),
              cardText: 'Történeti tartalom',
              answer: const drift.Value('applied'),
              note: const drift.Value('Eredeti gyakorlat'),
              completed: const drift.Value(true),
            ),
          );
      final noteId = await db
          .into(db.survivalNotes)
          .insert(
            SurvivalNotesCompanion.insert(
              periodId: drift.Value(closed),
              createdAtUtc: DateTime.utc(2025, 2, 5),
              localDate: const drift.Value('2025-02-05'),
              body: 'Eredeti pánik',
              published: const drift.Value(true),
            ),
          );
      final reflections = ReflectionRepository(db, PracticeRepository(db));
      final reflection = await reflections.openById(reflectionId);
      await reflections.saveWriting(
        reflection.copyWith(text: 'Javított reflexió', title: 'Saját cím'),
      );
      final practices = PracticeEntryRepository(db);
      final practice = await practices.openById(practiceId);
      await practices.save(
        practice.copyWith(note: 'Javított gyakorlat', title: 'Másik saját cím'),
      );
      final panic = PanicRepository(db);
      final note = (await panic.loadPublishedNote(noteId))!;
      await panic.updatePublishedNote(
        note.copyWith(note: 'Javított pánik', title: 'Pánik cím'),
        DateTime(2026, 12, 17),
      );

      final meetings = MeetingRepository(db, now: () => DateTime(2025, 3, 5));
      final meetingId = await meetings.saveMeeting(
        MeetingDraft(
          name: 'Történeti gyűlés',
          startDay: DateTime(2025, 2, 5),
          startMinute: 600,
          endMinute: 660,
        ),
      );
      final occurrenceId = await meetings.ensureOccurrence(
        meetingId,
        DateTime(2025, 2, 5),
      );
      await meetings.setAttendance(occurrenceId, true);
      final memoryId = await meetings.ensureMemory(occurrenceId);
      final memory = MeetingMemoryController(
        meetings,
        occurrenceId,
        null,
        expectedMemoryId: memoryId,
      );
      await memory.open();
      expect(memory.error, isNull);
      memory.update(EditorDocument.open(null, 'Javított gyűlésemlék'));
      expect(await memory.flush(), isTrue);
      await memory.close();
      memory.dispose();

      final r = await db.select(db.dailyReflections).getSingle();
      expect(
        (r.id, r.periodId, r.localDate, r.body, r.title),
        (reflectionId, closed, '2025-02-05', 'Javított reflexió', 'Saját cím'),
      );
      final p = await db.select(db.practiceEntries).getSingle();
      expect(
        (
          p.id,
          p.periodId,
          p.localDate,
          p.cardId,
          p.cardTitle,
          p.cardText,
          p.answer,
          p.note,
        ),
        (
          practiceId,
          closed,
          '2025-02-05',
          7,
          'Történeti kártya',
          'Történeti tartalom',
          'applied',
          'Javított gyakorlat',
        ),
      );
      final n = await db.select(db.survivalNotes).getSingle();
      expect(
        (n.id, n.periodId, n.localDate, n.createdAtUtc, n.body),
        (
          noteId,
          closed,
          '2025-02-05',
          DateTime.utc(2025, 2, 5),
          'Javított pánik',
        ),
      );
      final m = await db.select(db.meetingMemories).getSingle();
      expect(
        (m.id, m.occurrenceId, m.periodId, m.body),
        (memoryId, occurrenceId, closed, 'Javított gyűlésemlék'),
      );
      expect(
        (await (db.select(
          db.recoveryPeriods,
        )..where((p) => p.id.equals(closed))).getSingle()).closedAtUtc,
        DateTime.utc(2025, 3, 1),
      );
      expect(
        (await (db.select(
          db.recoveryPeriods,
        )..where((p) => p.id.equals(active))).getSingle()).closedAtUtc,
        isNull,
      );
    },
  );

  test(
    'history memory edit fails closed rather than recreating a deleted owner',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final meetings = MeetingRepository(db, now: () => DateTime(2025, 3, 5));
      final meetingId = await meetings.saveMeeting(
        MeetingDraft(
          name: 'Törölt emlék',
          startDay: DateTime(2025, 2, 5),
          startMinute: 600,
          endMinute: 660,
        ),
      );
      final occurrenceId = await meetings.ensureOccurrence(
        meetingId,
        DateTime(2025, 2, 5),
      );
      final memoryId = await meetings.ensureMemory(occurrenceId);
      await (db.delete(
        db.meetingMemories,
      )..where((m) => m.id.equals(memoryId))).go();
      final controller = MeetingMemoryController(
        meetings,
        occurrenceId,
        null,
        expectedMemoryId: memoryId,
      );
      await controller.open();
      expect(controller.error, isA<StateError>());
      expect(controller.memoryId, isNull);
      expect(await db.select(db.meetingMemories).get(), isEmpty);
      await controller.close();
      controller.dispose();
    },
  );
}
