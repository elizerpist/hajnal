import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';

class FakeStore implements VoiceStore {
  final pendingItems = <String, VoiceMemo>{};
  final ready = <String, VoiceMemo>{};
  final startingIds = <String>{};
  final cleanup = <String>[];
  bool failReady = false;
  @override
  Future<void> createPendingFor(
    String id,
    VoiceOwner owner,
    DateTime now,
  ) async {
    startingIds.add(id);
    pendingItems[id] = VoiceMemo(
      id: id,
      owner: owner,
      createdAt: now,
      duration: Duration.zero,
      byteLength: 0,
    );
  }

  @override
  Future<bool> confirmStarted(String id) async => startingIds.remove(id);
  @override
  Future<List<VoiceMemo>> starting() async =>
      pendingItems.values.where((m) => startingIds.contains(m.id)).toList();
  @override
  Future<bool> markReady(String id, VoiceMedia media) async {
    if (failReady) throw StateError('disk');
    final pending = pendingItems.remove(id);
    if (pending == null) return false;
    ready[id] = VoiceMemo(
      id: id,
      owner: pending.owner,
      createdAt: pending.createdAt,
      duration: media.duration,
      byteLength: media.byteLength,
    );
    return true;
  }

  @override
  Future<List<VoiceMemo>> pending() async =>
      pendingItems.values.where((m) => !startingIds.contains(m.id)).toList();
  @override
  Future<void> discard(String id) async {
    pendingItems.remove(id);
    startingIds.remove(id);
    cleanup.add(id);
  }

  @override
  Future<bool> removeFor(String id, VoiceOwner owner) async {
    ready.remove(id);
    cleanup.add(id);
    return false;
  }

  @override
  Future<void> renameFor(String id, VoiceOwner owner, String title) async {
    final memo = ready[id];
    if (memo == null || memo.owner != owner) throw StateError('Missing memo');
    if (title.trim().isEmpty) throw ArgumentError('Empty memo title');
    ready[id] = VoiceMemo(
      id: memo.id,
      owner: memo.owner,
      createdAt: memo.createdAt,
      duration: memo.duration,
      byteLength: memo.byteLength,
      displayTitle: title.trim(),
    );
  }

  @override
  Future<List<String>> cleanupTasks() async => List.of(cleanup);
  @override
  Future<void> finishCleanup(String id) async {
    cleanup.remove(id);
  }

  @override
  Stream<List<VoiceMemo>> watchOwner(VoiceOwner owner) =>
      Stream.value(ready.values.where((m) => m.owner == owner).toList());
}

class FakePlatform implements VoicePlatform {
  String? copied;
  @override
  Future<void> copyDiagnostics(String snapshot) async {
    copied = snapshot;
  }

  bool permitted = true;
  bool failInspect = false;
  bool failStartAfterWriting = false;
  VoiceMedia media = const VoiceMedia(Duration(seconds: 2), 128);
  VoiceStopResult stopResult = VoiceStopResult.expected;
  int starts = 0, stops = 0, promotes = 0, plays = 0, pauses = 0, resumes = 0;
  final stage = <String>{};
  final finals = <String>{};
  String? active;
  final onInterrupt = StreamController<VoiceInterruption>.broadcast();
  final onFrames = StreamController<VoicePlaybackFrame>.broadcast();
  int? session;
  int seekRevision = 0;
  Duration playerPosition = Duration.zero;
  Duration? loadedDuration = const Duration(seconds: 2);
  VoicePlaybackState playerState = VoicePlaybackState.playing;
  final seeks = <Duration>[];

  void emitFrame({
    int? session,
    Duration? position,
    Duration? duration = const Duration(seconds: 2),
    VoicePlaybackState? state,
    int? seekRevision,
  }) {
    final targetSession = session ?? this.session;
    if (targetSession == null) return;
    final targetPosition = position ?? playerPosition;
    final targetState = state ?? playerState;
    if (targetSession == this.session &&
        (seekRevision ?? this.seekRevision) >= this.seekRevision) {
      this.seekRevision = seekRevision ?? this.seekRevision;
      playerPosition = targetPosition;
      loadedDuration = duration;
      playerState = targetState;
    }
    onFrames.add(
      VoicePlaybackFrame(
        session: targetSession,
        seekRevision: seekRevision ?? this.seekRevision,
        position: targetPosition,
        duration: duration,
        state: targetState,
      ),
    );
  }

  @override
  Future<bool> requestPermission() async => permitted;
  @override
  Future<VoiceStartResult> start(String id, int attempt) async {
    starts++;
    active = id;
    stage.add(id);
    if (failStartAfterWriting) throw StateError('Start failed after writing');
    return VoiceStartResult.confirmed;
  }

  @override
  Future<VoiceStopResult> stopRecording() async {
    stops++;
    active = null;
    return stopResult;
  }

  @override
  Future<VoiceMedia?> inspect(
    String id, {
    required bool finalFile,
    int attempt = 0,
  }) async {
    if (failInspect && (finalFile ? finals : stage).contains(id)) {
      throw StateError('Temporary read failure');
    }
    return (finalFile ? finals : stage).contains(id) ? media : null;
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
  Future<void> play(String id, int session) async {
    this.session = session;
    seekRevision = 0;
    plays++;
    emitFrame(
      position: Duration.zero,
      duration: media.duration,
      state: VoicePlaybackState.playing,
    );
  }

  @override
  Future<void> pausePlayback(int session) async {
    if (this.session != session) return;
    pauses++;
    emitFrame(duration: loadedDuration, state: VoicePlaybackState.paused);
  }

  @override
  Future<void> resumePlayback(int session) async {
    if (this.session != session) return;
    resumes++;
    emitFrame(duration: loadedDuration, state: VoicePlaybackState.playing);
  }

  @override
  Future<void> seekPlayback(
    int session,
    Duration position, {
    int revision = 0,
  }) async {
    if (this.session != session) return;
    seeks.add(position);
    emitFrame(
      seekRevision: revision,
      position: position,
      duration: loadedDuration,
      state: position == loadedDuration
          ? VoicePlaybackState.completed
          : playerState,
    );
  }

  @override
  Future<void> stopPlayback() async {
    session = null;
  }

  @override
  Stream<VoicePlaybackFrame> get playbackFrames => onFrames.stream;
  @override
  Stream<VoiceInterruption> get interruptions => onInterrupt.stream;
  @override
  Future<void> dispose() => Future.value();
}

class SlowRecoveryStore extends FakeStore {
  final entered = Completer<void>();
  final gate = Completer<void>();

  @override
  Future<List<VoiceMemo>> pending() async {
    if (!entered.isCompleted) {
      entered.complete();
      await gate.future;
    }
    return super.pending();
  }
}

class SlowRemovalStore extends FakeStore {
  bool fail = false;
  final entered = Completer<void>();
  final gate = Completer<void>();

  @override
  Future<bool> removeFor(String id, VoiceOwner owner) async {
    entered.complete();
    await gate.future;
    if (fail) throw StateError('failed removal');
    return super.removeFor(id, owner);
  }
}

class SlowPermissionPlatform extends FakePlatform {
  final entered = Completer<void>();
  final gate = Completer<void>();
  bool disposed = false;

  @override
  Future<bool> requestPermission() async {
    entered.complete();
    await gate.future;
    return true;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

class FailCleanupPlatform extends FakePlatform {
  @override
  Future<void> remove(String id) async => throw StateError('disk');
}

class FailsFirstRecordingStopPlatform extends FakePlatform {
  int attempts = 0;
  @override
  Future<VoiceStopResult> stopRecording() async {
    if (++attempts == 1) throw TimeoutException('native start pending');
    return super.stopRecording();
  }
}

class FailsFirstDisposePlatform extends FakePlatform {
  int playbackStops = 0;
  int disposals = 0;
  @override
  Future<void> stopPlayback() async => playbackStops++;
  @override
  Future<void> dispose() async {
    if (++disposals == 1) throw StateError('dispose failed');
  }
}

class FailsFirstStopPlatform extends FakePlatform {
  int attempts = 0;
  @override
  Future<void> stopPlayback() async {
    if (++attempts == 1) throw StateError('audio stop failed');
  }
}

class SlowPlaybackPlatform extends FakePlatform {
  final gate = Completer<void>();
  @override
  Future<void> play(String id, int session) async {
    this.session = session;
    await gate.future;
    if (this.session == session) await super.play(id, session);
  }
}

class SlowStartPlatform extends FakePlatform {
  final entered = Completer<void>();
  final gate = Completer<void>();
  @override
  Future<VoiceStartResult> start(String id, int attempt) async {
    await super.start(id, attempt);
    entered.complete();
    await gate.future;
    return VoiceStartResult.confirmed;
  }
}

class FailsFirstSlowStartPlatform extends SlowStartPlatform {
  int attempts = 0;
  @override
  Future<VoiceStopResult> stopRecording() async {
    if (++attempts == 1) throw TimeoutException('native start pending');
    return super.stopRecording();
  }
}

void main() {
  test('a previous memo position must not overwrite the next memo', () async {
    final platform = FakePlatform();
    final audio = VoiceCoordinator(FakeStore(), platform);
    await audio.play('a' * 32);
    platform.emitFrame(position: const Duration(seconds: 9));
    await Future<void>.delayed(Duration.zero);
    await audio.play('b' * 32);
    expect(audio.playback.value!.position, Duration.zero);
    await audio.close();
  });
  test('failed native stop keeps unconfirmed memo for retry', () async {
    final store = FakeStore();
    final platform = FailsFirstSlowStartPlatform();
    final audio = VoiceCoordinator(store, platform, newId: () => 'a' * 32);
    final start = audio.startFor(VoiceOwner.reflection(1));
    await platform.entered.future;
    await expectLater(audio.close(), throwsA(isA<TimeoutException>()));
    expect(store.pendingItems, contains('a' * 32));
    expect(platform.stage, contains('a' * 32));
    platform.gate.complete();
    await start;
    await audio.close();
    expect(store.pendingItems, isEmpty);
    expect(platform.stage, isEmpty);
  });

  test('failed recording stop reaches close and retry stops it', () async {
    final store = FakeStore();
    final platform = FailsFirstRecordingStopPlatform();
    final audio = VoiceCoordinator(store, platform, newId: () => 'a' * 32);
    await audio.startFor(VoiceOwner.reflection(1));
    await expectLater(audio.close(), throwsA(isA<TimeoutException>()));
    expect(platform.active, 'a' * 32);
    await audio.close();
    expect(platform.active, isNull);
    expect(platform.attempts, 2);
    expect(store.ready, isEmpty);
  });

  test('retry skips an already completed interruption', () async {
    final platform = FailsFirstDisposePlatform();
    final audio = VoiceCoordinator(FakeStore(), platform);
    await expectLater(audio.close(), throwsStateError);
    await audio.close();
    expect(platform.playbackStops, 1);
    expect(platform.disposals, 2);
  });

  test('failed close can be retried', () async {
    final platform = FailsFirstStopPlatform();
    final audio = VoiceCoordinator(FakeStore(), platform);
    await expectLater(audio.close(), throwsStateError);
    await audio.close();
    expect(platform.attempts, 2);
    await audio.startFor(VoiceOwner.reflection(1));
    expect(platform.starts, 0);
  });

  test('close waits for native start acknowledgement', () async {
    final store = FakeStore();
    final platform = SlowStartPlatform();
    final audio = VoiceCoordinator(store, platform, newId: () => 'a' * 32);
    final starting = audio.startFor(VoiceOwner.reflection(1));
    await platform.entered.future;
    var closed = false;
    final closing = audio.close().then((_) => closed = true);
    await Future<void>.delayed(Duration.zero);
    expect(closed, isFalse);
    platform.gate.complete();
    await Future.wait([starting, closing]);
    expect(closed, isTrue);
    expect(store.pendingItems, isEmpty);
    expect(store.ready, isEmpty);
    expect(platform.stage, isEmpty);
  });

  test('close waits for in-flight recovery', () async {
    final store = SlowRecoveryStore();
    final audio = VoiceCoordinator(store, FakePlatform());
    final recovery = audio.recover();
    await store.entered.future;
    var closed = false;
    final closing = audio.close().then((_) => closed = true);
    await Future<void>.delayed(Duration.zero);
    expect(closed, isFalse);
    store.gate.complete();
    await Future.wait([recovery, closing]);
    expect(closed, isTrue);
  });

  test('close waits for playback and rejects a new playback', () async {
    final platform = SlowPlaybackPlatform();
    final audio = VoiceCoordinator(FakeStore(), platform);
    final playing = audio.play('a' * 32);
    await Future<void>.delayed(Duration.zero);
    var closed = false;
    final closing = audio.close().then((_) => closed = true);
    await Future<void>.delayed(Duration.zero);
    expect(closed, isFalse);
    await audio.play('b' * 32);
    platform.gate.complete();
    await Future.wait([playing, closing]);
    expect(platform.plays, 0);
    expect(closed, isTrue);
  });

  test('close waits for blocked permission and forbids new starts', () async {
    final store = FakeStore();
    final platform = SlowPermissionPlatform();
    final audio = VoiceCoordinator(store, platform, newId: () => 'a' * 32);
    final start = audio.startFor(VoiceOwner.reflection(1));
    await platform.entered.future;
    var closed = false;
    final closing = audio.close().then((_) => closed = true);
    await Future<void>.delayed(Duration.zero);
    expect(closed, isFalse);
    expect(platform.disposed, isFalse);
    await audio.startFor(VoiceOwner.reflection(2));
    platform.gate.complete();
    await Future.wait([start, closing]);
    expect(platform.starts, 0);
    expect(store.pendingItems, isEmpty);
    expect(closed, isTrue);
  });

  test('close disposes after a pending deletion fails', () async {
    final store = SlowRemovalStore()..fail = true;
    final platform = SlowPermissionPlatform();
    final audio = VoiceCoordinator(store, platform);
    final removal = audio.removeFor('a' * 32, VoiceOwner.reflection(1));
    final expectedError = expectLater(removal, throwsStateError);
    await store.entered.future;
    final closing = audio.close();
    store.gate.complete();
    await expectedError;
    await closing;
    expect(platform.disposed, isTrue);
  });

  test('close waits for deletion and rejects another deletion', () async {
    final store = SlowRemovalStore();
    final platform = FakePlatform();
    final audio = VoiceCoordinator(store, platform);
    final removal = audio.removeFor('a' * 32, VoiceOwner.reflection(1));
    await store.entered.future;
    var closed = false;
    final closing = audio.close().then((_) => closed = true);
    await Future<void>.delayed(Duration.zero);
    expect(closed, isFalse);
    expect(await audio.removeFor('b' * 32, VoiceOwner.reflection(1)), isFalse);
    store.gate.complete();
    await Future.wait([removal, closing]);
    expect(closed, isTrue);
  });

  test(
    'interrupt during startup does not wait for start confirmation',
    () async {
      final store = FakeStore();
      final platform = SlowStartPlatform();
      final audio = VoiceCoordinator(store, platform, newId: () => 'd' * 32);
      final starting = audio.startFor(VoiceOwner.reflection(1));
      await platform.entered.future;
      final stopped = audio.interrupt();
      final completed = await Future.any([
        stopped.then((_) => true),
        Future<void>.delayed(
          const Duration(milliseconds: 100),
        ).then((_) => false),
      ]);
      platform.gate.complete();
      await Future.wait([starting, stopped]);
      expect(completed, isTrue);
      expect(audio.recording, isFalse);
      expect(store.ready, isEmpty);
      await audio.close();
    },
  );
  test(
    'deletion waits for startup, blocks new audio and drains queued files',
    () async {
      final store = FakeStore();
      final platform = SlowStartPlatform();
      final audio = VoiceCoordinator(store, platform, newId: () => 'd' * 32);
      final starting = audio.startFor(VoiceOwner.reflection(1));
      await platform.entered.future;
      var suspended = false;
      final stopping = audio.suspendForDeletion().then((_) {
        suspended = true;
      });
      await Future<void>.delayed(Duration.zero);
      expect(suspended, isFalse);
      await audio.play('a' * 32);
      expect(platform.plays, 0);
      platform.gate.complete();
      await Future.wait([starting, stopping]);
      expect(suspended, isTrue);
      expect(store.ready, isEmpty);
      final oldId = 'c' * 32;
      store.cleanup.add(oldId);
      platform.finals.add(oldId);
      await audio.resumeAfterDeletion();
      expect(store.cleanup, isEmpty);
      expect(platform.finals, isNot(contains(oldId)));
      await audio.play('a' * 32);
      expect(platform.plays, 1);
      await audio.close();
    },
  );
  test(
    'failed post-deletion cleanup retains queue and releases audio',
    () async {
      final store = FakeStore()..cleanup.add('a' * 32);
      final platform = FailCleanupPlatform();
      final audio = VoiceCoordinator(store, platform);
      await audio.suspendForDeletion();
      await expectLater(audio.resumeAfterDeletion(), throwsStateError);
      expect(store.cleanup, ['a' * 32]);
      await audio.play('a' * 32);
      expect(platform.plays, 1);
      await audio.close();
    },
  );
  test('unconfirmed pending start is discarded after restart', () async {
    final store = FakeStore();
    final platform = FakePlatform()..stage.add('a' * 32);
    await store.createPendingFor(
      'a' * 32,
      VoiceOwner.reflection(1),
      DateTime.utc(2026),
    );
    final audio = VoiceCoordinator(store, platform);
    await audio.recover();
    expect(store.ready, isEmpty);
    expect(platform.stage, isEmpty);
    await audio.close();
  });
  test('native failure before start result discards the attempt', () async {
    final store = FakeStore();
    final platform = SlowStartPlatform();
    final diagnostics = VoiceDiagnostics(enabled: true);
    final audio = VoiceCoordinator(
      store,
      platform,
      newId: () => 'd' * 32,
      diagnostics: diagnostics,
    );
    final starting = audio.startFor(VoiceOwner.reflection(1));
    await platform.entered.future;
    platform.onInterrupt.add(
      const VoiceInterruption(1, VoiceOutcome.nativeError),
    );
    await Future<void>.delayed(Duration.zero);
    platform.gate.complete();
    await starting;
    await Future<void>.delayed(Duration.zero);
    expect(store.ready, isEmpty);
    expect(audio.recording, isFalse);
    expect(
      diagnostics.snapshot
          .where((e) => e.event == VoiceEvent.stopRequest)
          .first
          .outcome,
      VoiceOutcome.nativeError,
    );
    await audio.close();
  });
  test(
    'late prior event cannot stop the next attempt; first cause wins',
    () async {
      final platform = FakePlatform();
      final diagnostics = VoiceDiagnostics(enabled: true);
      var n = 0;
      final audio = VoiceCoordinator(
        FakeStore(),
        platform,
        diagnostics: diagnostics,
        newId: () => '${++n}' * 32,
      );
      await audio.startFor(VoiceOwner.reflection(1));
      await audio.stop();
      await audio.startFor(VoiceOwner.reflection(1));
      platform.onInterrupt.add(
        const VoiceInterruption(1, VoiceOutcome.nativeStop),
      );
      await Future<void>.delayed(Duration.zero);
      expect(audio.recording, isTrue);
      await Future.wait([
        audio.interrupt(VoiceOutcome.focus),
        audio.interrupt(VoiceOutcome.lifecycle),
      ]);
      final stops = diagnostics.snapshot.where(
        (e) => e.event == VoiceEvent.stopRequest && e.attempt == 2,
      );
      expect(stops.single.outcome, VoiceOutcome.focus);
      await audio.close();
    },
  );
  test('zero duration files cannot become ready', () async {
    final store = FakeStore();
    final platform = FakePlatform()
      ..media = const VoiceMedia(Duration.zero, 128);
    final audio = VoiceCoordinator(store, platform, newId: () => 'f' * 32);
    await audio.startFor(VoiceOwner.reflection(1));
    await audio.stop();
    expect(store.ready, isEmpty);
    expect(audio.failure, VoiceFailure.start);
    await audio.close();
  });
  test('unexpected stop retains a confirmed recording for recovery', () async {
    final store = FakeStore();
    final platform = FakePlatform()..stopResult = VoiceStopResult.missing;
    final audio = VoiceCoordinator(store, platform, newId: () => 'f' * 32);
    await audio.startFor(VoiceOwner.reflection(1));
    await audio.stop();
    expect(store.ready, isEmpty);
    expect(store.pendingItems, contains('f' * 32));
    expect(platform.stage, contains('f' * 32));
    expect(audio.failure, VoiceFailure.saving);
    await audio.recover();
    expect(store.ready, contains('f' * 32));
    await audio.close();
  });
  test('concurrent stops finalize once for the original reflection', () async {
    final store = FakeStore();
    final platform = FakePlatform();
    final audio = VoiceCoordinator(store, platform, newId: () => 'a' * 32);
    await audio.startFor(VoiceOwner.reflection(7));
    await Future.wait([audio.stop(), audio.stop()]);
    expect(platform.stops, 1);
    expect(platform.promotes, 1);
    expect(store.ready.values.single.owner, const VoiceOwner.reflection(7));
    expect(store.ready.values.single.duration, const Duration(seconds: 2));
    await audio.close();
  });

  test(
    'failed finalization keeps recoverable file and retries the same id',
    () async {
      final store = FakeStore()..failReady = true;
      final platform = FakePlatform();
      final audio = VoiceCoordinator(store, platform, newId: () => 'b' * 32);
      await audio.startFor(VoiceOwner.reflection(9));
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
    await audio.startFor(VoiceOwner.reflection(1));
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
    await audio.startFor(VoiceOwner.reflection(1));
    await Future.wait([audio.interrupt(), audio.interrupt()]);
    expect(store.ready.keys, contains('1' * 32));
    expect(platform.stops, 1);
    await audio.startFor(VoiceOwner.reflection(1));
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
      await store.createPendingFor(
        'a' * 32,
        VoiceOwner.reflection(1),
        DateTime.utc(2026),
      );
      await store.confirmStarted('a' * 32);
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
  test('focus loss stops playback when no recording attempt exists', () async {
    final platform = FakePlatform();
    final audio = VoiceCoordinator(FakeStore(), platform);
    await audio.play('a' * 32);
    platform.onInterrupt.add(const VoiceInterruption(0, VoiceOutcome.focus));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(audio.isPlaying, isFalse);
    expect(audio.playingId, isNull);
    await audio.close();
  });
  test(
    'native failure after confirmation reports interruption and keeps valid audio',
    () async {
      final store = FakeStore();
      final platform = FakePlatform();
      final audio = VoiceCoordinator(store, platform, newId: () => 'a' * 32);
      await audio.startFor(VoiceOwner.reflection(1));
      platform.onInterrupt.add(
        const VoiceInterruption(1, VoiceOutcome.nativeError),
      );
      for (var i = 0; i < 10 && store.ready.isEmpty; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(store.ready, contains('a' * 32));
      expect(audio.failure, VoiceFailure.interrupted);
      expect(audio.error, contains('megszakadt'));
      await audio.close();
    },
  );
  test(
    'pending playback switches to the latest memo and still blocks recording',
    () async {
      final store = FakeStore();
      final platform = SlowPlaybackPlatform();
      final audio = VoiceCoordinator(store, platform);
      final first = audio.play('a' * 32);
      await Future<void>.delayed(Duration.zero);
      final second = audio.play('b' * 32);
      await Future<void>.delayed(Duration.zero);
      await audio.startFor(VoiceOwner.reflection(1));
      expect(store.pendingItems, isEmpty);
      expect(platform.starts, 0);
      platform.gate.complete();
      await Future.wait([first, second]);
      expect(platform.plays, 1);
      expect(audio.playingId, 'b' * 32);
      await audio.interrupt();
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
      platform.emitFrame(state: VoicePlaybackState.failed);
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
      await audio.startFor(VoiceOwner.reflection(1));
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

  test('failed startup cannot be recovered as a ready memo', () async {
    final store = FakeStore();
    final platform = FakePlatform()..failStartAfterWriting = true;
    final audio = VoiceCoordinator(store, platform, newId: () => 'e' * 32);
    await audio.startFor(VoiceOwner.reflection(1));
    expect(store.pendingItems, isEmpty);
    expect(audio.recording, isFalse);
    expect(audio.failure, VoiceFailure.start);
    platform.failStartAfterWriting = false;
    await audio.recover();
    expect(store.ready, isEmpty);
    await audio.close();
  });
  test(
    'playback error during startup cannot be overwritten by completion',
    () async {
      final platform = SlowPlaybackPlatform();
      final audio = VoiceCoordinator(FakeStore(), platform);
      final playing = audio.play('a' * 32);
      await Future<void>.delayed(Duration.zero);
      platform.emitFrame(state: VoicePlaybackState.failed);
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
