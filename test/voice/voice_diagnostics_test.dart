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
    'playback layers use numeric source aliases and distinguish drag previews',
    () {
      final log = VoiceDiagnostics(enabled: true);
      for (final event in [
        VoiceEvent.playbackLoad,
        VoiceEvent.playerFrame,
        VoiceEvent.coordinatorFrame,
        VoiceEvent.renderFrame,
        VoiceEvent.playbackSeek,
      ]) {
        log.event(
          0,
          event,
          session: 2,
          positionMs: 1200,
          durationMs: 90000,
          playbackState: 2,
          preview: event == VoiceEvent.renderFrame,
        );
      }
      final trace = log.copySnapshot();
      expect(trace, contains('playback.player'));
      expect(trace, contains('playback.coordinator'));
      expect(trace, contains('playback.render'));
      expect(
        trace,
        contains('session=S2 position_ms=1200 state_code=2 preview=true'),
      );
      for (final forbidden in [
        '.m4a',
        '/voice/',
        'memo_id=',
        'display_title=',
      ]) {
        expect(trace, isNot(contains(forbidden)));
      }
    },
  );
}
