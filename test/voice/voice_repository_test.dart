import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/history/data/history_repository.dart';

void main() {
  test(
    'voice-only completion produces one event and last deletion returns to draft',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final period = await RecoveryRepository(
        db,
      ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
      final reflections = ReflectionRepository(db, PracticeRepository(db));
      final entry = await reflections.open(period.id, DateTime(2026, 1, 2));
      final voices = VoiceRepository(db, reflections.afterVoiceDeletion);
      final before = await HistoryRepository(db).watch().first;
      expect(before.single.reflections, isEmpty);
      await voices.createPendingFor(
        'a' * 32,
        VoiceOwner.reflection(entry.id),
        DateTime.utc(2026),
      );
      expect((await voices.starting()).single.id, 'a' * 32);
      expect(await voices.pending(), isEmpty);
      expect(
        await voices.markReady(
          'a' * 32,
          const VoiceMedia(Duration(seconds: 1), 256),
        ),
        isFalse,
      );
      expect(await voices.confirmStarted('a' * 32), isTrue);
      expect((await voices.pending()).single.id, 'a' * 32);
      expect(
        await voices.watchOwner(VoiceOwner.reflection(entry.id)).first,
        isEmpty,
      );
      expect(
        await voices.markReady(
          'a' * 32,
          const VoiceMedia(Duration(seconds: 1), 256),
        ),
        isTrue,
      );
      await reflections.finish(entry);
      final complete = await reflections.openById(entry.id);
      expect(complete.completed, isTrue);
      expect(
        (await HistoryRepository(
          db,
        ).watch().first).single.reflections.single.id,
        entry.id,
      );
      expect(
        await voices.removeFor('a' * 32, VoiceOwner.reflection(entry.id)),
        isFalse,
      );
      expect((await reflections.openById(entry.id)).completed, isFalse);
      expect(
        (await HistoryRepository(db).watch().first).single.reflections,
        isEmpty,
      );
      expect(await voices.cleanupTasks(), contains('a' * 32));
      await db.close();
    },
  );

  test(
    'deleting a parent queues every memo for cleanup and cannot resurrect it',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final period = await RecoveryRepository(
        db,
      ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
      final reflections = ReflectionRepository(db, PracticeRepository(db));
      final entry = await reflections.open(period.id, DateTime(2026, 1, 2));
      final voices = VoiceRepository(db, reflections.afterVoiceDeletion);
      await voices.createPendingFor(
        'b' * 32,
        VoiceOwner.reflection(entry.id),
        DateTime.utc(2026),
      );
      await voices.createPendingFor(
        'c' * 32,
        VoiceOwner.reflection(entry.id),
        DateTime.utc(2026),
      );
      await db.customStatement('DELETE FROM daily_reflections WHERE id = ?', [
        entry.id,
      ]);
      expect(await voices.cleanupTasks(), containsAll(['b' * 32, 'c' * 32]));
      expect(
        await voices.markReady(
          'b' * 32,
          const VoiceMedia(Duration(seconds: 1), 5),
        ),
        isFalse,
      );
      await db.close();
    },
  );

  test('memo deletion keeps other days, memos, and text', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    final period = await RecoveryRepository(
      db,
    ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
    final reflections = ReflectionRepository(db, PracticeRepository(db));
    final first = await reflections.open(period.id, DateTime(2026, 1, 2));
    final second = await reflections.open(period.id, DateTime(2026, 1, 3));
    final voices = VoiceRepository(db, reflections.afterVoiceDeletion);
    for (final (id, parent) in [
      ('a' * 32, first.id),
      ('b' * 32, first.id),
      ('c' * 32, second.id),
    ]) {
      await voices.createPendingFor(
        id,
        VoiceOwner.reflection(parent),
        DateTime.utc(2026),
      );
      await voices.confirmStarted(id);
      await voices.markReady(id, const VoiceMedia(Duration(seconds: 2), 128));
    }
    await reflections.finish(first.copyWith(text: 'Megmarad a szöveg'));
    await reflections.finish(second);
    expect(
      await voices.removeFor('a' * 32, VoiceOwner.reflection(first.id)),
      isTrue,
    );
    expect(
      (await voices.watchOwner(VoiceOwner.reflection(first.id)).first)
          .single
          .id,
      'b' * 32,
    );
    expect(
      (await voices.watchOwner(VoiceOwner.reflection(second.id)).first)
          .single
          .id,
      'c' * 32,
    );
    expect(
      await voices.removeFor('b' * 32, VoiceOwner.reflection(first.id)),
      isTrue,
    );
    final reopened = await reflections.openById(first.id);
    expect(reopened.text, 'Megmarad a szöveg');
    expect(reopened.completed, isTrue);
    expect(
      (await HistoryRepository(db).watch().first).single.reflections,
      hasLength(2),
    );
    await expectLater(
      voices.createPendingFor(
        '../outside',
        VoiceOwner.reflection(first.id),
        DateTime.utc(2026),
      ),
      throwsArgumentError,
    );
    await db.close();
  });
}
