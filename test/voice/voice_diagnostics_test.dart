import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';

void main() {
  test('events are bounded, ordered and contain no caller text', () {
    final log = VoiceDiagnostics(enabled: true, capacity: 3);
    final attempt = log.begin();
    log.event(attempt, VoiceEvent.permissionBegin);
    log.event(attempt, VoiceEvent.permissionGranted);
    log.event(attempt, VoiceEvent.engineStartCall);
    log.event(attempt, VoiceEvent.engineStartAck);
    final snapshot = log.snapshot;
    expect(snapshot, hasLength(3));
    expect(snapshot.map((e) => e.sequence), orderedEquals([3, 4, 5]));
    expect(snapshot.last.attempt, 1);
    expect(
      snapshot.last.elapsedMs,
      greaterThanOrEqualTo(snapshot.first.elapsedMs),
    );
    expect(snapshot.map((e) => e.line).join(), isNot(contains('secret/file')));
    expect(() => snapshot.clear(), throwsUnsupportedError);
  });
  test('disabled diagnostics does not collect', () {
    final log = VoiceDiagnostics(enabled: false);
    log.begin();
    expect(log.snapshot, isEmpty);
  });
  test(
    'voice and dictation share sequence, filter independently and redact',
    () {
      final log = VoiceDiagnostics(enabled: true);
      final voice = log.begin();
      final dictation = log.beginDictation(DictationEngineTag.whisperBase);
      log.dictationEvent(dictation, DictationEvent.result, resultLength: 12);
      log.event(voice, VoiceEvent.engineStop);
      expect(log.snapshot.map((entry) => entry.sequence), [1, 2, 3, 4]);
      expect(
        log.snapshot.where(
          (entry) => entry.category == DiagnosticCategory.dictation,
        ),
        hasLength(2),
      );
      final copied = log.copySnapshot();
      expect(copied, contains('whisper_base'));
      expect(copied, contains('result_length=12'));
      expect(copied, isNot(contains('naplószöveg')));
    },
  );
}
