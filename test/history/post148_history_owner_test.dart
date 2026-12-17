import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/database/history_scroll_fixture.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/data/history_deletion_repository.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/history/presentation/history_event_actions.dart';

void main() {
  test(
    'a wrong event-period pair cannot rename or delete another owner',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hajnal-post148-pair-',
      );
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await db.close();
        await directory.delete(recursive: true);
      });
      await HistoryScrollFixture.install(db, directory);
      final repository = HistoryRepository(db, includeScrollFixture: true);
      final deletion = HistoryDeletionRepository(
        db,
        resolveDueMemoriesForPeriod: (_) async {},
        deleteDiscussedForPeriod: (_) async {},
      );
      final original = (await db.select(db.survivalNotes).get()).first;
      final wrong = HistoryEvent(
        HistoryEventType.note,
        original.createdAtUtc.toLocal(),
        original.body,
        noteId: original.id,
        periodId: 123,
      );
      await expectLater(
        repository.renameEvent(wrong, 'Nem menthető'),
        throwsStateError,
      );
      await expectLater(deletion.deleteEvent(wrong), throwsStateError);
      final preserved = await (db.select(
        db.survivalNotes,
      )..where((n) => n.id.equals(original.id))).getSingle();
      expect(preserved, original);
    },
  );

  test(
    'generated events stay read-only and existing owners share exact actions',
    () {
      final edits = <String>[];
      for (final type in HistoryEventType.values) {
        final event = HistoryEvent(
          type,
          DateTime(2025),
          '',
          reflectionId: type == HistoryEventType.reflection ? -31 : null,
          noteId: type == HistoryEventType.note ? -32 : null,
          practiceEntryId: type == HistoryEventType.practice ? 33 : null,
          meetingOccurrenceId: type == HistoryEventType.meeting ? 34 : null,
          meetingMemoryId: type == HistoryEventType.meeting ? 35 : null,
          sponsorTopicId: type == HistoryEventType.sponsor ? 36 : null,
        );
        final actions = HistoryEventActions.resolve(
          event,
          onReflection: (id) => edits.add('reflection:$id'),
          onPanicNote: (id) => edits.add('note:$id'),
          onPractice: (id) => edits.add('practice:$id'),
          onMeeting: (occurrence, memory) =>
              edits.add('meeting:$occurrence:$memory'),
          onRename: (_, _) async {},
          onDelete: (_) async {},
        );
        if (type == HistoryEventType.start || type == HistoryEventType.close) {
          expect(
            (actions.edit, actions.rename, actions.delete, actions.voiceOwner),
            (null, null, null, null),
          );
        } else {
          expect(actions.delete, isNotNull);
          actions.edit?.call();
        }
      }
      expect(edits, [
        'note:-32',
        'reflection:-31',
        'meeting:34:35',
        'practice:33',
      ]);
    },
  );
}
