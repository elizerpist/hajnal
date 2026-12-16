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
    final control = File(
      'lib/core/voice/presentation/voice_recording_control.dart',
    ).readAsStringSync();
    final panic = File(
      'lib/features/panic/presentation/survival_v2_page.dart',
    ).readAsStringSync();
    expect(adapter, contains('VoiceMemoFloatingControl('));
    expect(panic, contains('VoiceMemoFloatingControl('));
    expect(adapter, isNot(contains('VoiceRecordingWaveform(')));
    expect(panic, isNot(contains('VoiceRecordingWaveform(')));
    expect('VoiceRecordingWaveform('.allMatches(control), hasLength(1));
    expect(control, contains('Expanded(child: waveform)'));
    expect(control, contains('constraints.hasBoundedWidth'));
    expect(waveform, contains('canvas.clipRect('));
    expect(waveform, contains('size.width *'));
    expect(waveform, contains("HajnalStyle.of(context).color('accent')"));
    expect(waveform, contains('VoiceRecordingLevels.window'));
    expect(waveform, contains('RepaintBoundary('));
    for (final source in [waveform, control, adapter]) {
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
    for (final source in [control, adapter]) {
      expect(source, isNot(contains('AnimationController(')));
      expect(source, isNot(contains('CustomPainter')));
    }
  });
}
