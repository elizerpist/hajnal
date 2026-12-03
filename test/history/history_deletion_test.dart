import 'dart:io';
import 'package:drift/native.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/history/application/history_deletion_coordinator.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/data/history_deletion_repository.dart';
import 'package:hajnal/features/meetings/data/meeting_repository.dart';

Future<void> populate(HajnalDatabase db) async {
  await db.customStatement(
    "INSERT INTO recovery_periods (id, start_local_date, created_at_utc, closed_at_utc) VALUES (1, '2024-01-01', 1704067200, 1706745600), (2, '2024-02-01', 1706745600, NULL)",
  );
  await db.customStatement(
    "INSERT INTO survival_notes (id, body, created_at_utc, period_id) VALUES (1, 'törlés', 1705000000, 1), (2, 'marad', 1707000000, 2)",
  );
  await db.customStatement(
    "INSERT INTO daily_reflections (id, period_id, local_date, body, completed) VALUES (1, 1, '2024-01-10', 'régi', 1), (2, 2, '2024-02-10', 'új', 1)",
  );
  await db.customStatement(
    "INSERT INTO meetings (id, name, start_local_date, start_minute, end_minute) VALUES (1, 'Gyűlés', '2024-01-10', 600, 660)",
  );
  await db.customStatement(
    "INSERT INTO meeting_occurrences (id, meeting_id, local_date, start_minute, end_minute) VALUES (1, 1, '2024-01-10', 600, 660)",
  );
  await db.customStatement(
    "INSERT INTO meeting_attendances (occurrence_id, period_id) VALUES (1, 1)",
  );
  await db.customStatement(
    "INSERT INTO meeting_memories (id, occurrence_id, period_id, body) VALUES (1, 1, 1, 'emlék')",
  );
  await db.customStatement(
    "INSERT INTO voice_memos (memo_id, reflection_id, created_at_utc, state) VALUES ('reflection', 1, 1705000000, 'ready')",
  );
  await db.customStatement(
    "INSERT INTO voice_memos (memo_id, meeting_memory_id, created_at_utc, state) VALUES ('meeting', 1, 1705000000, 'ready')",
  );
}

Future<int> count(HajnalDatabase db, String table) async =>
    (await db.customSelect('SELECT COUNT(*) AS n FROM $table').getSingle())
        .read<int>('n');

class FilePlatform implements VoicePlatform {
  FilePlatform(this.directory);
  final Directory directory;
  bool failRemoval = true;
  @override
  Stream<VoiceInterruption> get interruptions => const Stream.empty();
  @override
  Stream<void> get playbackFinished => const Stream.empty();
  @override
  Stream<void> get playbackFailures => const Stream.empty();
  @override
  Stream<Duration> get positions => const Stream.empty();
  @override
  Future<void> stopPlayback() async {}
  @override
  Future<List<String>> stagingIds() async => [];
  @override
  Future<void> dispose() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Future<void> remove(String id) async {
    if (failRemoval) {
      failRemoval = false;
      throw FileSystemException('temporary failure');
    }
    final file = File('${directory.path}/$id');
    if (await file.exists()) await file.delete();
  }
}

void main() {
  test(
    'individual deletion cascades only its audio and creates cleanup task',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await populate(db);
      final repository = HistoryDeletionRepository(
        db,
        resolveDueMemoriesForPeriod: (_) async {},
        deleteDiscussedForPeriod: (_) async {},
      );
      await repository.deleteEvent(
        HistoryEvent(
          HistoryEventType.reflection,
          DateTime(2024),
          '',
          reflectionId: 1,
        ),
      );
      expect(await count(db, 'daily_reflections'), 1);
      expect(await count(db, 'voice_memos'), 1);
      expect(
        (await db.select(db.voiceCleanup).get()).single.memoId,
        'reflection',
      );
      await repository.deleteEvent(
        HistoryEvent(HistoryEventType.note, DateTime(2024), '', noteId: 1),
      );
      expect(await count(db, 'survival_notes'), 1);
      await expectLater(
        repository.deleteEvent(
          HistoryEvent(HistoryEventType.note, DateTime(2024), '', noteId: 1),
        ),
        throwsStateError,
      );
    },
  );

  test(
    'closed period deletes its content atomically but preserves schedule and active period',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await populate(db);
      final repository = HistoryDeletionRepository(
        db,
        resolveDueMemoriesForPeriod: (_) async {},
        deleteDiscussedForPeriod: (_) async {},
      );
      await expectLater(repository.deletePeriod(2), throwsStateError);
      expect(await count(db, 'recovery_periods'), 2);
      await db.customStatement(
        "CREATE TRIGGER fail_delete BEFORE DELETE ON recovery_periods WHEN OLD.id = 1 BEGIN SELECT RAISE(ABORT, 'test'); END",
      );
      await expectLater(repository.deletePeriod(1), throwsA(anything));
      expect(await count(db, 'daily_reflections'), 2);
      expect(await count(db, 'meeting_memories'), 1);
      expect(await count(db, 'voice_cleanup'), 0);
      await db.customStatement('DROP TRIGGER fail_delete');
      await repository.deletePeriod(1);
      expect(await count(db, 'recovery_periods'), 1);
      expect(await count(db, 'daily_reflections'), 1);
      expect(await count(db, 'survival_notes'), 1);
      expect(await count(db, 'meeting_attendances'), 0);
      expect(await count(db, 'meeting_memories'), 0);
      expect(await count(db, 'meetings'), 1);
      expect(await count(db, 'meeting_occurrences'), 1);
      expect(
        (await db.select(db.voiceCleanup).get()).map((e) => e.memoId).toSet(),
        {'reflection', 'meeting'},
      );
    },
  );

  test(
    'attendance revocation uses shared meeting owner after stopping audio',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final calls = <String>[];
      final coordinator = HistoryDeletionCoordinator(
        HistoryDeletionRepository(
          db,
          resolveDueMemoriesForPeriod: (_) async {},
          deleteDiscussedForPeriod: (_) async {},
        ),
        stopAudio: () async => calls.add('stop'),
        cleanupAudio: () async => calls.add('cleanup'),
        revokeAttendance: (id) async => calls.add('revoke:$id'),
        deleteSponsorTopic: (_) async {},
      );
      await coordinator.deleteEvent(
        HistoryEvent(
          HistoryEventType.meeting,
          DateTime(2024),
          'Gyűlés',
          meetingOccurrenceId: 42,
        ),
      );
      expect(calls, ['stop', 'revoke:42', 'cleanup']);
    },
  );
  test('real meeting revocation preserves notes and voice', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await populate(db);
    final meeting = MeetingRepository(db);
    final deletion = HistoryDeletionCoordinator(
      HistoryDeletionRepository(
        db,
        resolveDueMemoriesForPeriod: (_) async {},
        deleteDiscussedForPeriod: (_) async {},
      ),
      stopAudio: () async {},
      cleanupAudio: () async {},
      revokeAttendance: (id) => meeting.setAttendance(id, false),
      deleteSponsorTopic: (_) async {},
    );
    await deletion.deleteEvent(
      HistoryEvent(
        HistoryEventType.meeting,
        DateTime(2024),
        'Gyűlés',
        meetingOccurrenceId: 1,
      ),
    );
    expect(await count(db, 'meeting_attendances'), 0);
    expect(await count(db, 'meeting_memories'), 1);
    expect(await count(db, 'voice_memos'), 2);
    expect(await count(db, 'voice_cleanup'), 0);
    expect(await count(db, 'meeting_occurrences'), 1);
  });
  test(
    'failed private audio cleanup remains queued and removes the file on retry',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'history-voice-cleanup',
      );
      addTearDown(() => directory.delete(recursive: true));
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await populate(db);
      final file = File('${directory.path}/reflection');
      await file.writeAsBytes([1, 2, 3]);
      final platform = FilePlatform(directory);
      final voice = VoiceCoordinator(
        VoiceRepository(db, (_) async => false),
        platform,
      );
      final deletion = HistoryDeletionCoordinator(
        HistoryDeletionRepository(
          db,
          resolveDueMemoriesForPeriod: (_) async {},
          deleteDiscussedForPeriod: (_) async {},
        ),
        stopAudio: () => voice.interrupt(),
        cleanupAudio: voice.recover,
        revokeAttendance: (_) async {},
        deleteSponsorTopic: (_) async {},
      );
      await deletion.deleteEvent(
        HistoryEvent(
          HistoryEventType.reflection,
          DateTime(2024),
          '',
          reflectionId: 1,
        ),
      );
      expect(await file.exists(), isTrue);
      expect((await db.select(db.voiceCleanup).get()).map((x) => x.memoId), [
        'reflection',
      ]);
      await voice.recover();
      expect(await file.exists(), isFalse);
      expect(await db.select(db.voiceCleanup).get(), isEmpty);
      await voice.close();
    },
  );
  test(
    'period delete resolves only due memories of that period inside the transaction',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'history-due-audio',
      );
      addTearDown(() => directory.delete(recursive: true));
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await populate(db);
      await db.customStatement(
        "UPDATE meeting_memories SET period_id = NULL, period_resolved = 0 WHERE id = 1",
      );
      await db.customStatement(
        "INSERT INTO meetings (id, name, start_local_date, start_minute, end_minute) VALUES (2, 'Másik', '2024-02-10', 600, 660)",
      );
      await db.customStatement(
        "INSERT INTO meeting_occurrences (id, meeting_id, local_date, start_minute, end_minute) VALUES (2, 2, '2024-02-10', 600, 660)",
      );
      await db.customStatement(
        "INSERT INTO meeting_memories (id, occurrence_id, period_id, period_resolved, body) VALUES (2, 2, NULL, 0, 'megőrzött')",
      );
      await db.customStatement(
        "INSERT INTO voice_memos (memo_id, meeting_memory_id, created_at_utc, state) VALUES ('other', 2, 1707500000, 'ready')",
      );
      final deletedFile = File('${directory.path}/meeting');
      final retainedFile = File('${directory.path}/other');
      await deletedFile.writeAsBytes([1]);
      await retainedFile.writeAsBytes([2]);
      final meeting = MeetingRepository(db, now: () => DateTime(2024, 3));
      final repository = HistoryDeletionRepository(
        db,
        resolveDueMemoriesForPeriod: meeting.resolveDueMemoriesForPeriod,
        deleteDiscussedForPeriod: (_) async {},
      );
      await db.customStatement(
        "CREATE TRIGGER fail_delete BEFORE DELETE ON recovery_periods WHEN OLD.id = 1 BEGIN SELECT RAISE(ABORT, 'test'); END",
      );
      await expectLater(repository.deletePeriod(1), throwsA(anything));
      final rolledBack = await (db.select(
        db.meetingMemories,
      )..where((m) => m.id.equals(1))).getSingle();
      expect(rolledBack.periodId, isNull);
      expect(rolledBack.periodResolved, isFalse);
      expect(await db.select(db.voiceCleanup).get(), isEmpty);
      expect(await deletedFile.exists(), isTrue);
      await db.customStatement('DROP TRIGGER fail_delete');
      await repository.deletePeriod(1);
      final remaining = await db.select(db.meetingMemories).get();
      expect(remaining.map((m) => m.id), [2]);
      expect(remaining.single.periodId, isNull);
      expect(remaining.single.periodResolved, isFalse);
      expect(
        (await db.select(db.voiceCleanup).get()).map((x) => x.memoId).toSet(),
        {'meeting', 'reflection'},
      );
      final platform = FilePlatform(directory)..failRemoval = false;
      final voice = VoiceCoordinator(
        VoiceRepository(db, (_) async => false),
        platform,
      );
      await voice.recover();
      expect(await deletedFile.exists(), isFalse);
      expect(await retainedFile.exists(), isTrue);
      expect(await db.select(db.voiceCleanup).get(), isEmpty);
      expect(await count(db, 'meeting_occurrences'), 2);
      await voice.close();
    },
  );
}
