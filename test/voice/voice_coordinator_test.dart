import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';

class FakeStore implements VoiceStore {
  final pendingItems = <String, VoiceMemo>{};
  final ready = <String, VoiceMemo>{};
  final cleanup = <String>[];
  bool failReady = false;
  @override
  Future<void> createPending(String id, int reflectionId, DateTime now) async =>
      pendingItems[id] = VoiceMemo(
        id: id,
        reflectionId: reflectionId,
        createdAt: now,
        duration: Duration.zero,
        byteLength: 0,
      );
  @override
  Future<bool> markReady(String id, VoiceMedia media) async {
    if (failReady) throw StateError('disk');
    final pending = pendingItems.remove(id);
    if (pending == null) return false;
    ready[id] = VoiceMemo(
      id: id,
      reflectionId: pending.reflectionId,
      createdAt: pending.createdAt,
      duration: media.duration,
      byteLength: media.byteLength,
    );
    return true;
  }

  @override
  Future<List<VoiceMemo>> pending() async => pendingItems.values.toList();
  @override
  Future<void> discard(String id) async {
    pendingItems.remove(id);
    cleanup.add(id);
  }

  @override
  Future<bool> removeMemo(String id, int reflectionId) async {
    ready.remove(id);
    cleanup.add(id);
    return false;
  }

  @override
  Future<List<String>> cleanupTasks() async => List.of(cleanup);
  @override
  Future<void> finishCleanup(String id) async {
    cleanup.remove(id);
  }

  @override
  Stream<List<VoiceMemo>> watchReady(int reflectionId) => Stream.value(
    ready.values.where((m) => m.reflectionId == reflectionId).toList(),
  );
}

class FakePlatform implements VoicePlatform {
  bool permitted = true;
  bool failInspect = false;
  bool failStartAfterWriting = false;
  int starts = 0, stops = 0, promotes = 0, plays = 0, pauses = 0, resumes = 0;
  final stage = <String>{};
  final finals = <String>{};
  String? active;
  final onInterrupt = StreamController<void>.broadcast();
  final onPlaybackFailure = StreamController<void>.broadcast();
  @override
  Future<bool> requestPermission() async => permitted;
  @override
  Future<void> start(String id) async {
    starts++;
    active = id;
    stage.add(id);
    if (failStartAfterWriting) throw StateError('Start failed after writing');
  }

  @override
  Future<void> stopRecording() async {
    stops++;
    active = null;
  }

  @override
  Future<VoiceMedia?> inspect(String id, {required bool finalFile}) async {
    if (failInspect && (finalFile ? finals : stage).contains(id)) {
      throw StateError('Temporary read failure');
    }
    return (finalFile ? finals : stage).contains(id)
        ? const VoiceMedia(Duration(seconds: 2), 128)
        : null;
  }

  @override
  Future<void> promote(String id) async {
    promotes++;
    stage.remove(id);
    finals.add(id);
  }

  @override
  Future<List<String>> stagingIds() async => stage.toList();
  @override
  Future<void> removeStaging(String id) async {
    stage.remove(id);
  }

  @override
  Future<void> remove(String id) async {
    stage.remove(id);
    finals.remove(id);
  }

  @override
  Future<void> play(String id) async {
    plays++;
  }

  @override
  Future<void> pausePlayback() async {
    pauses++;
  }

  @override
  Future<void> resumePlayback() async {
    resumes++;
  }

  @override
  Future<void> stopPlayback() async {}
  @override
  Stream<Duration> get positions => const Stream.empty();
  @override
  Stream<void> get interruptions => onInterrupt.stream;
  @override
  Stream<void> get playbackFinished => const Stream.empty();
  @override
  Stream<void> get playbackFailures => onPlaybackFailure.stream;
  @override
  Future<void> dispose() => Future.value();
}

class SlowPlaybackPlatform extends FakePlatform {
  final gate = Completer<void>();
  @override
  Future<void> play(String id) async {
    await gate.future;
    await super.play(id);
  }
}

void main() {
  test('concurrent stops finalize once for the original reflection', () async {
    final store = FakeStore();
    final platform = FakePlatform();
    final audio = VoiceCoordinator(store, platform, newId: () => 'a' * 32);
    await audio.start(7);
    await Future.wait([audio.stop(), audio.stop()]);
    expect(platform.stops, 1);
    expect(platform.promotes, 1);
    expect(store.ready.values.single.reflectionId, 7);
    expect(store.ready.values.single.duration, const Duration(seconds: 2));
    await audio.close();
  });

  test(
    'failed finalization keeps recoverable file and retries the same id',
    () async {
      final store = FakeStore()..failReady = true;
      final platform = FakePlatform();
      final audio = VoiceCoordinator(store, platform, newId: () => 'b' * 32);
      await audio.start(9);
      await audio.stop();
      expect(store.pendingItems, contains('b' * 32));
      expect(platform.finals, contains('b' * 32));
      store.failReady = false;
      await audio.recover();
      expect(store.ready.keys.single, 'b' * 32);
      await audio.close();
    },
  );

  test('denied permission leaves previous audio untouched', () async {
    final store = FakeStore();
    final platform = FakePlatform()..permitted = false;
    final audio = VoiceCoordinator(store, platform, newId: () => 'c' * 32);
    await audio.start(1);
    expect(platform.starts, 0);
    expect(store.pendingItems, isEmpty);
    await audio.close();
  });

  test('interruption saves once and permits a fresh recording', () async {
    final store = FakeStore();
    final platform = FakePlatform();
    var next = 0;
    final audio = VoiceCoordinator(
      store,
      platform,
      newId: () => '${++next}' * 32,
    );
    await audio.start(1);
    await Future.wait([audio.interrupt(), audio.interrupt()]);
    expect(store.ready.keys, contains('1' * 32));
    expect(platform.stops, 1);
    await audio.start(1);
    expect(audio.recording, isTrue);
    await audio.stop();
    expect(store.ready, hasLength(2));
    await audio.close();
  });

  test(
    'recovery removes orphan staging but retains recoverable recordings',
    () async {
      final store = FakeStore();
      final platform = FakePlatform()..stage.addAll(['a' * 32, 'b' * 32]);
      await store.createPending('a' * 32, 1, DateTime.utc(2026));
      final audio = VoiceCoordinator(store, platform);
      await audio.recover();
      expect(store.ready, contains('a' * 32));
      expect(platform.stage, isEmpty);
      expect(platform.finals, contains('a' * 32));
      await audio.close();
    },
  );

  test('one player pauses, resumes, and switches memos', () async {
    final platform = FakePlatform();
    final audio = VoiceCoordinator(FakeStore(), platform);
    await audio.play('a' * 32);
    await audio.play('a' * 32);
    expect(audio.isPlaying, isFalse);
    await audio.play('a' * 32);
    await audio.play('b' * 32);
    expect(audio.playingId, 'b' * 32);
    expect(platform.plays, 2);
    expect(platform.pauses, 1);
    expect(platform.resumes, 1);
    await audio.close();
  });
  test(
    'pending playback cannot race with a second play or recording',
    () async {
      final store = FakeStore();
      final platform = SlowPlaybackPlatform();
      final audio = VoiceCoordinator(store, platform);
      final first = audio.play('a' * 32);
      await Future<void>.delayed(Duration.zero);
      await audio.play('b' * 32);
      await audio.start(1);
      expect(store.pendingItems, isEmpty);
      expect(platform.starts, 0);
      final interruption = audio.interrupt();
      platform.gate.complete();
      await Future.wait([first, interruption]);
      expect(platform.plays, 1);
      expect(audio.playingId, isNull);
      await audio.close();
    },
  );
  test(
    'asynchronous playback failure exposes the affected memo for retry',
    () async {
      final platform = FakePlatform();
      final audio = VoiceCoordinator(FakeStore(), platform);
      await audio.play('a' * 32);
      platform.onPlaybackFailure.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(audio.failure, VoiceFailure.playback);
      expect(audio.retryId, 'a' * 32);
      expect(audio.isPlaying, isFalse);
      await audio.close();
    },
  );
  test('recovery stops playback before inspecting pending files', () async {
    final audio = VoiceCoordinator(FakeStore(), FakePlatform());
    await audio.play('a' * 32);
    expect(audio.isPlaying, isTrue);
    await audio.recover();
    expect(audio.playingId, isNull);
    expect(audio.isPlaying, isFalse);
    await audio.close();
  });
  test(
    'unreadable non-empty staging file remains available for retry',
    () async {
      final store = FakeStore();
      final platform = FakePlatform()..failInspect = true;
      final audio = VoiceCoordinator(store, platform, newId: () => 'f' * 32);
      await audio.start(1);
      await audio.stop();
      expect(store.pendingItems, contains('f' * 32));
      expect(platform.stage, contains('f' * 32));
      expect(store.cleanup, isEmpty);
      platform.failInspect = false;
      await audio.recover();
      expect(store.ready, contains('f' * 32));
      await audio.close();
    },
  );

  test('a start error never discards audio that was already written', () async {
    final store = FakeStore();
    final platform = FakePlatform()..failStartAfterWriting = true;
    final audio = VoiceCoordinator(store, platform, newId: () => 'e' * 32);
    await audio.start(1);
    expect(store.pendingItems, contains('e' * 32));
    expect(platform.stage, contains('e' * 32));
    expect(store.cleanup, isEmpty);
    platform.failStartAfterWriting = false;
    await audio.recover();
    expect(store.ready, contains('e' * 32));
    await audio.close();
  });
  test(
    'playback error during startup cannot be overwritten by completion',
    () async {
      final platform = SlowPlaybackPlatform();
      final audio = VoiceCoordinator(FakeStore(), platform);
      final playing = audio.play('a' * 32);
      await Future<void>.delayed(Duration.zero);
      platform.onPlaybackFailure.add(null);
      await Future<void>.delayed(Duration.zero);
      platform.gate.complete();
      await playing;
      expect(audio.failure, VoiceFailure.playback);
      expect(audio.retryId, 'a' * 32);
      expect(audio.isPlaying, isFalse);
      await audio.close();
    },
  );
}
