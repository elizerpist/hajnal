import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;

class AckPlatform extends FakePlatform {
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<void> seekPlayback(
    int session,
    Duration position, {
    int revision = 0,
  }) async {
    seeks.add(position);
    entered.complete();
    await release.future;
    emitFrame(
      position: position,
      duration: loadedDuration,
      seekRevision: revision,
    );
  }
}

class FutureBeforeFramePlatform extends FakePlatform {
  final entered = Completer<void>();
  int revision = 0;
  Duration target = Duration.zero;
  @override
  Future<void> seekPlayback(
    int session,
    Duration position, {
    int revision = 0,
  }) async {
    seeks.add(position);
    target = position;
    this.revision = revision;
    entered.complete();
  }

  void confirm() => emitFrame(
    position: target,
    duration: loadedDuration,
    seekRevision: revision,
  );
}

class FailedSeekPlatform extends FakePlatform {
  @override
  Future<void> seekPlayback(
    int session,
    Duration position, {
    int revision = 0,
  }) async {
    throw StateError('synthetic seek failure');
  }
}

void main() {
  test(
    'seek failure releases the session and never resumes the drag',
    () async {
      final platform = FailedSeekPlatform();
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final drag = voice.beginSeekDrag(voice.playback.value!.session)!;
      await voice.finishSeekDrag(drag, const Duration(seconds: 1));
      expect(voice.playback.value, isNull);
      expect(voice.failure, VoiceFailure.playback);
      expect(platform.resumes, 0);
      await voice.close();
    },
  );

  testWidgets('missing frame ACK times out without a stuck session or resume', (
    tester,
  ) async {
    final platform = FutureBeforeFramePlatform();
    final voice = VoiceCoordinator(FakeStore(), platform);
    await voice.play('a' * 32);
    final drag = voice.beginSeekDrag(voice.playback.value!.session)!;
    final drop = voice.finishSeekDrag(drag, const Duration(seconds: 1));
    await platform.entered.future;
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await drop;
    expect(voice.playback.value, isNull);
    expect(voice.failure, VoiceFailure.playback);
    expect(platform.resumes, 0);
    await tester.runAsync(voice.close);
  });

  test(
    'a completed native Future still waits for the matching session revision frame',
    () async {
      final platform = FutureBeforeFramePlatform()
        ..media = const VoiceMedia(Duration(seconds: 90), 20);
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final drag = voice.beginSeekDrag(voice.playback.value!.session)!;
      var finished = false;
      final drop = voice
          .finishSeekDrag(drag, const Duration(seconds: 30))
          .then((_) => finished = true);
      await platform.entered.future;
      await Future<void>.delayed(Duration.zero);
      expect(finished, isFalse);
      expect(platform.resumes, 0);
      platform.confirm();
      await drop;
      expect(platform.resumes, 1);
      await voice.close();
    },
  );

  test(
    'playing tap and backward seek preserve playback and allow lower real positions',
    () async {
      final platform = FakePlatform()
        ..media = const VoiceMedia(Duration(seconds: 90), 20);
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final session = voice.playback.value!.session;
      await voice.seek(const Duration(seconds: 30), session: session);
      await voice.seek(const Duration(seconds: 3), session: session);
      expect(voice.playback.value!.position, const Duration(seconds: 3));
      expect(voice.isPlaying, isTrue);
      expect(platform.pauses, 0);
      expect(platform.resumes, 0);
      await voice.close();
    },
  );

  test(
    'native Future alone cannot release seek preview or resume audio',
    () async {
      final platform = AckPlatform()
        ..media = const VoiceMedia(Duration(seconds: 90), 20);
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final session = voice.playback.value!.session;
      final drag = voice.beginSeekDrag(session)!;
      final drop = voice.finishSeekDrag(drag, const Duration(seconds: 30));
      await platform.entered.future;
      platform.emitFrame(
        position: const Duration(seconds: 1),
        duration: platform.loadedDuration,
        seekRevision: 0,
      );
      await Future<void>.delayed(Duration.zero);
      expect(platform.resumes, 0);
      platform.release.complete();
      await drop;
      expect(voice.playback.value!.seekRevision, 1);
      expect(voice.playback.value!.position, const Duration(seconds: 30));
      platform.emitFrame(
        position: const Duration(seconds: 1),
        duration: platform.loadedDuration,
        seekRevision: 0,
      );
      await Future<void>.delayed(Duration.zero);
      expect(voice.playback.value!.position, const Duration(seconds: 30));
      expect(platform.resumes, 1);
      await voice.close();
    },
  );

  test(
    'source switch while seek waits invalidates drag and late ACK',
    () async {
      final platform = AckPlatform()
        ..media = const VoiceMedia(Duration(seconds: 90), 20);
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final session = voice.playback.value!.session;
      final drag = voice.beginSeekDrag(session)!;
      final drop = voice.finishSeekDrag(drag, const Duration(seconds: 30));
      await platform.entered.future;
      await voice.play('b' * 32);
      platform.release.complete();
      await drop;
      expect(voice.playingId, 'b' * 32);
      expect(voice.playback.value!.session, isNot(session));
      expect(voice.playback.value!.position, Duration.zero);
      expect(platform.resumes, 0);
      await voice.close();
    },
  );

  test(
    'playing drag pauses once, seeks once, resumes only after confirmation',
    () async {
      final platform = FakePlatform()
        ..media = const VoiceMedia(Duration(seconds: 90), 20);
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final drag = voice.beginSeekDrag(voice.playback.value!.session)!;
      await Future<void>.delayed(Duration.zero);
      expect(platform.pauses, 1);
      expect(platform.seeks, isEmpty);
      await voice.finishSeekDrag(drag, const Duration(seconds: 30));
      expect(platform.seeks, [const Duration(seconds: 30)]);
      expect(platform.resumes, 1);
      expect(voice.playback.value!.position, const Duration(seconds: 30));
      expect(voice.isPlaying, isTrue);
      await voice.close();
    },
  );

  test(
    'cancel restores playing state without seek; interruption never resumes',
    () async {
      final platform = FakePlatform();
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final drag = voice.beginSeekDrag(voice.playback.value!.session)!;
      await voice.finishSeekDrag(drag, null);
      expect(platform.seeks, isEmpty);
      expect(platform.resumes, 1);
      final interrupted = voice.beginSeekDrag(voice.playback.value!.session)!;
      await voice.interrupt();
      await voice.finishSeekDrag(interrupted, null);
      expect(platform.resumes, 1);
      await voice.close();
    },
  );

  test(
    'paused drag stays paused and a playing drop at end never resumes',
    () async {
      final platform = FakePlatform();
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      await voice.play('a' * 32);
      var drag = voice.beginSeekDrag(voice.playback.value!.session)!;
      await voice.finishSeekDrag(drag, const Duration(seconds: 1));
      expect(platform.pauses, 1);
      expect(platform.resumes, 0);
      await voice.play('a' * 32);
      drag = voice.beginSeekDrag(voice.playback.value!.session)!;
      await voice.finishSeekDrag(drag, const Duration(seconds: 900));
      expect(platform.seeks.last, const Duration(seconds: 2));
      expect(platform.resumes, 1);
      expect(voice.isPlaying, isFalse);
      await voice.close();
    },
  );
}
