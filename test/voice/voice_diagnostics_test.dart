import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';

void main() {
  test(
    'render geometry, seek revision, reset and wizard share one monotonic sink',
    () {
      final log = VoiceDiagnostics(enabled: true);
      log.event(
        0,
        VoiceEvent.playerFrame,
        session: 2,
        seekRevision: 3,
        positionMs: 1200,
      );
      log.event(
        0,
        VoiceEvent.renderFrame,
        session: 2,
        seekRevision: 3,
        originX: 40,
        trackWidth: 100,
        fillEndX: 70,
        preview: false,
        reset: VoiceReset.backwardSeek,
      );
      log.interaction(
        1,
        pointer: 4,
        ownerCode: 2,
        imePhase: 3,
        blockedReasons: 5,
        page: 1,
        settling: false,
        hitbox: true,
      );
      final rows = log.snapshot;
      expect(rows.map((row) => row.sequence), [1, 2, 3]);
      expect(rows.last.elapsedMs, greaterThanOrEqualTo(rows.first.elapsedMs));
      expect(
        rows[1].line,
        contains('origin_x=40.0 width=100.0 fill_end_x=70.0'),
      );
      expect(
        rows[1].line,
        contains('seek_revision=3 memo=M2 reset=backwardSeek'),
      );
      expect(
        rows.last.line,
        contains(
          'interaction=1 pointer=4 owner=2 ime=3 blocked=5 page=1 settling=false hitbox=true',
        ),
      );
    },
  );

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
