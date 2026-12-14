import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('V6 waveform expands supplied bounds and clips one shared painter', () {
    final waveform = File(
      'lib/core/voice/presentation/voice_recording_waveform.dart',
    ).readAsStringSync();
    final adapter = File(
      'lib/features/reflection/presentation/voice_memos.dart',
    ).readAsStringSync();
    expect(adapter, contains('Expanded('));
    expect(adapter, contains('constraints.hasBoundedWidth'));
    expect(waveform, contains('canvas.clipRect('));
    expect(waveform, contains('size.width *'));
    expect(waveform, contains("HajnalStyle.of(context).color('accent')"));
    expect(waveform, contains('VoiceRecordingLevels.window'));
    expect(waveform, contains('RepaintBoundary('));
    for (final source in [waveform, adapter]) {
      for (final forbidden in [
        'dart:io',
        '/data/',
        'MethodChannel',
        'AudioRecorder(',
        'VoiceCoordinator(',
        'VoiceRecordingLevels(',
        'Timer(',
        'Timer.periodic',
        'setState(',
        'MediaQuery.sizeOf',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: forbidden);
      }
    }
    expect(adapter, isNot(contains('AnimationController(')));
    expect(adapter, isNot(contains('CustomPainter')));
  });
}
