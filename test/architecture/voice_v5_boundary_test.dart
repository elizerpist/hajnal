import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'V5 keeps one seek owner and the active recorder supplies amplitude',
    () {
      final port = File(
        'lib/core/voice/application/voice_ports.dart',
      ).readAsStringSync();
      expect(port, contains('seekRevision'));
      expect(port, contains('VoiceAmplitude'));
      final coordinator = File(
        'lib/core/voice/application/voice_coordinator.dart',
      ).readAsStringSync();
      expect(coordinator, contains('beginSeekDrag'));
      expect(coordinator, contains('finishSeekDrag'));
      final platform = File(
        'lib/core/voice/data/voice_platform.dart',
      ).readAsStringSync();
      expect(
        RegExp(r'_recorder\s*\.onAmplitudeChanged\s*\(').hasMatch(platform),
        isTrue,
      );
      expect(platform, isNot(contains('startStream(')));
      final waveform = File(
        'lib/core/voice/presentation/voice_recording_waveform.dart',
      ).readAsStringSync();
      for (final forbidden in [
        'AudioRecorder(',
        'Timer.periodic',
        'MethodChannel',
        'setState(',
      ]) {
        expect(waveform, isNot(contains(forbidden)), reason: forbidden);
      }
      expect(waveform, contains('RepaintBoundary'));
    },
  );
}
