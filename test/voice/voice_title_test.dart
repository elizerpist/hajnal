import 'dart:async';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide VoiceMemo;
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'voice_coordinator_test.dart' show FakeStore, FakePlatform;
import '../reflection/reflection_widget_test.dart' show MemoryReflection;

class TitleStore extends FakeStore {
  final entered = Completer<void>();
  final gate = Completer<void>();
  bool fail = false;
  @override
  Future<void> renameFor(String id, VoiceOwner owner, String title) async {
    entered.complete();
    await gate.future;
    if (fail) throw StateError('disk');
    await super.renameFor(id, owner, title);
  }
}

void main() {
  test(
    'rename persists through reopen and rejects wrong owner, pending and blank title',
    () async {
      final dir = await Directory.systemTemp.createTemp('voice-title-store-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/data.db');
      var db = HajnalDatabase(NativeDatabase(file));
      final period = await RecoveryRepository(
        db,
      ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
      var reflections = ReflectionRepository(db, PracticeRepository(db));
      final entry = await reflections.open(period.id, DateTime(2026, 1, 2));
      final other = await reflections.open(period.id, DateTime(2026, 1, 3));
      final owner = VoiceOwner.reflection(entry.id);
      var store = VoiceRepository(db, reflections.afterVoiceDeletion);
      final id = 'a' * 32;
      final audio = File('${dir.path}/$id.m4a');
      await audio.writeAsBytes([1, 2, 3, 4]);
      await store.createPendingFor(id, owner, DateTime.utc(2026));
      await store.confirmStarted(id);
      await expectLater(
        store.renameFor(id, owner, 'Még nem kész'),
        throwsStateError,
      );
      await store.markReady(id, const VoiceMedia(Duration(seconds: 24), 512));
      final before = (await db.select(db.voiceMemos).get()).single.toJson();
      expect((await store.watchOwner(owner).first).single.displayTitle, isNull);
      await expectLater(
        store.renameFor(id, VoiceOwner.reflection(other.id), 'Másik'),
        throwsStateError,
      );
      await expectLater(
        store.renameFor(id, VoiceOwner.meeting(entry.id), 'Másfajta'),
        throwsStateError,
      );
      await expectLater(store.renameFor(id, owner, '  '), throwsArgumentError);
      await store.renameFor(id, owner, '  Jegyzet estére  ');
      final after = (await db.select(db.voiceMemos).get()).single.toJson();
      expect(after, {...before, 'displayTitle': 'Jegyzet estére'});
      expect((await reflections.openById(entry.id)).completed, isFalse);
      await db.close();
      db = HajnalDatabase(NativeDatabase(file));
      reflections = ReflectionRepository(db, PracticeRepository(db));
      store = VoiceRepository(db, reflections.afterVoiceDeletion);
      final reopened = (await store.watchOwner(owner).first).single;
      expect(reopened.id, id);
      expect(reopened.owner, owner);
      expect(reopened.displayTitle, 'Jegyzet estére');
      expect(reopened.duration, const Duration(seconds: 24));
      expect(await audio.readAsBytes(), [1, 2, 3, 4]);
      expect(
        dir.listSync().whereType<File>().where((f) => f.path.endsWith('.m4a')),
        hasLength(1),
      );
      await store.removeFor(id, owner);
      expect(await store.watchOwner(owner).first, isEmpty);
      expect(await store.cleanupTasks(), contains(id));
      await db.close();
    },
  );

  test(
    'rename keeps the same playback and does not touch audio operations',
    () async {
      final store = FakeStore();
      final platform = FakePlatform();
      final voice = VoiceCoordinator(store, platform);
      final id = 'a' * 32;
      const owner = VoiceOwner.reflection(1);
      store.ready[id] = VoiceMemo(
        id: id,
        owner: owner,
        createdAt: DateTime.utc(2026),
        duration: const Duration(seconds: 24),
        byteLength: 512,
      );
      await voice.play(id);
      expect(await voice.renameFor(id, owner, 'Új név'), isTrue);
      expect(voice.playingId, id);
      expect(voice.isPlaying, isTrue);
      expect(voice.busy, isFalse);
      expect(platform.plays, 1);
      expect(platform.promotes, 0);
      expect(store.cleanup, isEmpty);
      await voice.close();
    },
  );

  for (final fail in [false, true]) {
    test(
      'reflection title save flushes its draft and reports ${fail ? 'failure' : 'success'}',
      () async {
        final memos = TitleStore()..fail = fail;
        final platform = FakePlatform();
        final voice = VoiceCoordinator(memos, platform);
        final drafts = MemoryReflection();
        final controller = ReflectionController(drafts, voice: voice);
        await controller.open(1, drafts.entry.date);
        final id = 'a' * 32;
        final owner = VoiceOwner.reflection(controller.entry!.id);
        memos.ready[id] = VoiceMemo(
          id: id,
          owner: owner,
          createdAt: DateTime.utc(2026),
          duration: const Duration(seconds: 1),
          byteLength: 64,
        );
        controller.update(controller.entry!.copyWith(text: 'Legutolsó mondat'));
        final rename = controller.renameVoice(id, 'Megőrzött név');
        await memos.entered.future;
        expect(controller.saving, isTrue);
        expect(await controller.navigateTo(1), isFalse);
        await controller.startVoice();
        expect(platform.starts, 0);
        memos.gate.complete();
        expect(await rename, !fail);
        expect(controller.saving, isFalse);
        expect(controller.error, fail ? isNotNull : isNull);
        expect(drafts.entry.text, 'Legutolsó mondat');
        expect(drafts.entry.completed, isFalse);
        expect(memos.ready[id]!.displayTitle, fail ? null : 'Megőrzött név');
        await voice.startFor(owner);
        expect(await controller.renameVoice(id, 'Felvétel közben'), isFalse);
        expect(await voice.renameFor(id, owner, 'Felvétel közben'), isFalse);
        expect(voice.recording, isTrue);
        await voice.stop();
        await controller.idle;
        controller.dispose();
        await voice.close();
        await drafts.enabled.close();
      },
    );
  }

  for (final fail in [false, true]) {
    test(
      'rename drains and releases busy after ${fail ? 'failure' : 'success'}',
      () async {
        final store = TitleStore()..fail = fail;
        final platform = FakePlatform();
        final voice = VoiceCoordinator(store, platform);
        final id = 'a' * 32;
        const owner = VoiceOwner.reflection(1);
        store.ready[id] = VoiceMemo(
          id: id,
          owner: owner,
          createdAt: DateTime.utc(2026),
          duration: const Duration(seconds: 1),
          byteLength: 64,
        );
        await voice.play(id);
        final rename = voice.renameFor(id, owner, 'Új név');
        final finished = fail
            ? expectLater(rename, throwsStateError)
            : expectLater(rename, completion(isTrue));
        await store.entered.future;
        expect(voice.busy, isTrue);
        expect(await voice.renameFor(id, owner, 'Párhuzamos'), isFalse);
        await voice.startFor(owner);
        expect(platform.starts, 0);
        final close = voice.close();
        var closed = false;
        unawaited(close.then((_) => closed = true));
        await Future<void>.delayed(Duration.zero);
        expect(closed, isFalse);
        store.gate.complete();
        await finished;
        await close;
        expect(store.ready[id]!.displayTitle, fail ? null : 'Új név');
        expect(platform.plays, 1);
        expect(platform.promotes, 0);
        expect(store.cleanup, isEmpty);
      },
    );
  }
}
