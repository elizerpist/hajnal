import 'dart:async';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/meetings/application/meeting_store.dart';
import 'package:hajnal/features/meetings/data/meeting_repository.dart';

void main() {
  test(
    'attendance changes update the right history chapter on relapse day',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final boundary = DateTime(2024, 2, 1, 12).toUtc();
      await db
          .into(db.recoveryPeriods)
          .insert(
            RecoveryPeriodsCompanion.insert(
              startLocalDate: '2024-01-01',
              createdAtUtc: DateTime(2024, 1, 1).toUtc(),
              closedAtUtc: drift.Value(boundary),
            ),
          );
      await db
          .into(db.recoveryPeriods)
          .insert(
            RecoveryPeriodsCompanion.insert(
              startLocalDate: '2024-02-01',
              createdAtUtc: boundary,
            ),
          );
      final meetings = MeetingRepository(db, now: () => DateTime(2024, 2, 3));
      Future<int> occurrence(String name, int minutes) async {
        final id = await meetings.saveMeeting(
          MeetingDraft(
            name: name,
            startDay: DateTime(2024, 2, 1),
            startMinute: minutes,
            endMinute: minutes + 30,
          ),
        );
        return meetings.ensureOccurrence(id, DateTime(2024, 2, 1));
      }

      final before = await occurrence('Délelőtti', 11 * 60);
      final after = await occurrence('Délutáni', 13 * 60);
      final stream = StreamIterator(HistoryRepository(db).watch());
      addTearDown(stream.cancel);
      expect(
        await stream.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(stream.current.map((p) => p.meetings.length), [0, 0]);

      await meetings.setAttendance(before, true);
      expect(
        await stream.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(stream.current.first.meetings.single.occurrenceId, before);
      expect(
        stream.current.first.meetings.single.date,
        DateTime(2024, 2, 1, 11),
      );
      expect(stream.current.first.meetings.single.name, 'Délelőtti');
      expect(stream.current.last.meetings, isEmpty);

      await meetings.setAttendance(after, true);
      expect(
        await stream.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(stream.current.first.meetings.single.occurrenceId, before);
      expect(stream.current.last.meetings.single.occurrenceId, after);
      expect(
        stream.current.last.meetings.single.date,
        DateTime(2024, 2, 1, 13),
      );

      await meetings.setAttendance(before, true);
      expect(
        await HistoryRepository(db).watch().first.then((p) => p.first.meetings),
        hasLength(1),
      );
      await meetings.setAttendance(before, false);
      expect(
        await stream.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      // Repeated attendance may produce a no-op notification before the withdrawal.
      if (stream.current.first.meetings.isNotEmpty) {
        expect(
          await stream.moveNext().timeout(const Duration(seconds: 5)),
          isTrue,
        );
      }
      expect(stream.current.first.meetings, isEmpty);
      expect(stream.current.last.meetings.single.occurrenceId, after);
      expect((await meetings.getOccurrence(before)).attended, isFalse);
    },
  );
}
