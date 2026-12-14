import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;

class HeldSeekPlatform extends FakePlatform {
  final entered = Completer<void>();
  final gate = Completer<void>();
  int calls = 0;
  @override
  Future<void> seekPlayback(
    int session,
    Duration position, {
    int revision = 0,
  }) async {
    if (++calls == 1) {
      entered.complete();
      await gate.future;
    }
    await super.seekPlayback(session, position, revision: revision);
  }
}

void main() {
  test(
    'interruption completion publishes the restored idle controls',
    () async {
      final voice = VoiceCoordinator(FakeStore(), FakePlatform());
      await voice.play('a' * 32);
      bool? observedBusy;
      voice.addListener(() => observedBusy = voice.busy);
      await voice.interrupt();
      expect(observedBusy, isFalse);
      expect(voice.canPlay('a' * 32), isTrue);
      await voice.close();
    },
  );
  test(
    'lock stops the native source before a held seek acknowledgement',
    () async {
      final platform = HeldSeekPlatform()
        ..media = const VoiceMedia(Duration(seconds: 90), 20);
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final session = platform.session!;
      final seeking = voice.seek(const Duration(seconds: 10), session: session);
      await platform.entered.future;
      final locking = voice.interrupt();
      await Future<void>.delayed(Duration.zero);
      expect(platform.session, isNull);
      expect(voice.playback.value, isNull);
      platform.gate.complete();
      await Future.wait([seeking, locking]);
      platform.emitFrame(session: session, state: VoicePlaybackState.playing);
      await Future<void>.delayed(Duration.zero);
      expect(voice.playingId, isNull);
      expect(voice.isPlaying, isFalse);
      await voice.close();
    },
  );
  test(
    'an in-flight seek coalesces pending targets and delivers the final one',
    () async {
      final platform = HeldSeekPlatform()
        ..media = const VoiceMedia(Duration(seconds: 90), 20);
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final session = platform.session!;
      final first = voice.seek(const Duration(seconds: 10), session: session);
      await platform.entered.future;
      final middle = voice.seek(const Duration(seconds: 20), session: session);
      final last = voice.seek(const Duration(seconds: 35), session: session);
      platform.gate.complete();
      await Future.wait([first, middle, last]);
      expect(platform.seeks, [
        const Duration(seconds: 10),
        const Duration(seconds: 35),
      ]);
      expect(voice.playback.value!.position, const Duration(seconds: 35));
      await voice.close();
    },
  );
  test(
    'old source frame, failure and completion cannot change new playback',
    () async {
      final platform = FakePlatform();
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      final first = platform.session!;
      platform.emitFrame(position: const Duration(seconds: 9));
      await Future<void>.delayed(Duration.zero);
      await voice.play('b' * 32);
      final second = platform.session!;
      expect(second, isNot(first));
      expect(voice.playback.value!.position, Duration.zero);
      for (final state in VoicePlaybackState.values) {
        platform.emitFrame(
          session: first,
          position: const Duration(seconds: 80),
          state: state,
        );
      }
      await Future<void>.delayed(Duration.zero);
      expect(voice.playingId, 'b' * 32);
      expect(voice.failure, isNull);
      expect(voice.playback.value!.session, second);
      expect(voice.playback.value!.position, Duration.zero);
      await voice.close();
    },
  );

  test(
    'pause, paused seek and resume retain the real source duration and position',
    () async {
      final platform = FakePlatform();
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      platform.emitFrame(
        position: const Duration(seconds: 7),
        duration: const Duration(seconds: 90),
      );
      await Future<void>.delayed(Duration.zero);
      await voice.play('a' * 32);
      expect(voice.isPlaying, isFalse);
      final session = platform.session!;
      await voice.seek(const Duration(seconds: 45), session: session);
      expect(platform.seeks, [const Duration(seconds: 45)]);
      expect(voice.playback.value!.position, const Duration(seconds: 45));
      expect(voice.playback.value!.duration, const Duration(seconds: 90));
      expect(voice.isPlaying, isFalse);
      expect(platform.resumes, 0);
      await voice.play('a' * 32);
      expect(voice.isPlaying, isTrue);
      expect(voice.playback.value!.position, const Duration(seconds: 45));
      await voice.seek(const Duration(seconds: 900), session: session);
      expect(platform.seeks.last, const Duration(seconds: 90));
      await voice.close();
    },
  );

  test(
    'unknown length, stale seek, lock, removal and recording reject seek',
    () async {
      final platform = FakePlatform();
      final voice = VoiceCoordinator(
        FakeStore(),
        platform,
        newId: () => 'c' * 32,
      );
      await voice.play('a' * 32);
      final first = platform.session!;
      platform.emitFrame(duration: null);
      await Future<void>.delayed(Duration.zero);
      await voice.seek(const Duration(seconds: 1), session: first);
      expect(platform.seeks, isEmpty);
      await voice.play('b' * 32);
      await voice.seek(const Duration(seconds: 1), session: first);
      expect(platform.seeks, isEmpty);
      final second = platform.session!;
      await voice.interrupt();
      platform.emitFrame(session: second, state: VoicePlaybackState.playing);
      await Future<void>.delayed(Duration.zero);
      expect(voice.playingId, isNull);
      await voice.seek(const Duration(seconds: 1), session: second);
      await voice.play('a' * 32);
      final third = platform.session!;
      await voice.removeFor('a' * 32, const VoiceOwner.reflection(1));
      platform.emitFrame(session: third, state: VoicePlaybackState.completed);
      await Future<void>.delayed(Duration.zero);
      expect(voice.playingId, isNull);
      await voice.startFor(const VoiceOwner.reflection(1));
      await voice.seek(const Duration(seconds: 1), session: third);
      expect(platform.seeks, isEmpty);
      await voice.stop();
      await voice.close();
    },
  );

  test(
    'progress updates only the playback notifier, not the whole panel',
    () async {
      final platform = FakePlatform();
      final voice = VoiceCoordinator(FakeStore(), platform);
      await voice.play('a' * 32);
      var generalNotifications = 0, progressNotifications = 0;
      voice.addListener(() => generalNotifications++);
      voice.playback.addListener(() => progressNotifications++);
      for (var index = 1; index <= 5; index++) {
        platform.emitFrame(position: Duration(seconds: index));
      }
      await Future<void>.delayed(Duration.zero);
      expect(progressNotifications, 5);
      expect(generalNotifications, 0);
      await voice.close();
    },
  );
}
