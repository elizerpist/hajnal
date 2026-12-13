import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';

import 'voice_coordinator_test.dart' show FakeStore;
import 'voice_playback_test.dart' show HeldSeekPlatform;

class _CloseProbe extends HeldSeekPlatform {
  int disposals = 0;

  @override
  Future<void> dispose() async {
    disposals++;
    await onInterrupt.close();
    await onFrames.close();
  }
}

void main() {
  const deadline = Duration(seconds: 3);
  const memo = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

  test(
    'real async interrupt and close join after completed play and seek',
    () async {
      final platform = _CloseProbe()
        ..media = const VoiceMedia(Duration(seconds: 90), 20);
      platform.gate.complete();
      final voice = VoiceCoordinator(FakeStore(), platform);
      addTearDown(() => voice.close().timeout(deadline));

      await voice.play(memo).timeout(deadline);
      await voice
          .seek(const Duration(seconds: 45), session: platform.session!)
          .timeout(deadline);
      expect(platform.seeks, [const Duration(seconds: 45)]);
      expect(voice.busy, isFalse);

      final interrupted = voice.interrupt();
      final closed = voice.close();
      await Future.wait([interrupted, closed]).timeout(deadline);

      expect(platform.session, isNull);
      expect(platform.disposals, 1);
      expect(voice.playingId, isNull);
      expect(voice.isPlaying, isFalse);
      expect(voice.canPlay(memo), isFalse);
    },
  );

  test('real async close joins interruption and drains a held seek', () async {
    final platform = _CloseProbe()
      ..media = const VoiceMedia(Duration(seconds: 90), 20);
    final voice = VoiceCoordinator(FakeStore(), platform);
    addTearDown(() async {
      if (!platform.gate.isCompleted) platform.gate.complete();
      await voice.close().timeout(deadline);
    });

    await voice.play(memo).timeout(deadline);
    final seeking = voice.seek(
      const Duration(seconds: 30),
      session: platform.session!,
    );
    await platform.entered.future.timeout(deadline);

    final interrupted = voice.interrupt();
    var closeCompleted = false;
    final closed = voice.close().then((_) => closeCompleted = true);
    await Future<void>.delayed(Duration.zero);

    expect(platform.session, isNull);
    expect(voice.isPlaying, isFalse);
    expect(closeCompleted, isFalse);
    expect(platform.disposals, 0);
    expect(voice.canPlay(memo), isFalse);

    platform.gate.complete();
    await Future.wait([seeking, interrupted, closed]).timeout(deadline);

    expect(closeCompleted, isTrue);
    expect(platform.disposals, 1);
    expect(platform.seeks, isEmpty);
    expect(voice.playingId, isNull);
  });
}
