import 'dart:collection';

const voiceDiagnosticsEnabled = bool.fromEnvironment(
  'HAJNAL_VOICE_DIAGNOSTICS',
);

enum VoiceEvent {
  startRequest('start.request'),
  permissionBegin('permission.begin'),
  permissionGranted('permission.result.granted'),
  permissionDenied('permission.result.denied'),
  focusRequest('focus.request'),
  focusGranted('focus.result.granted'),
  focusDenied('focus.result.denied'),
  engineStartCall('engine.start_call'),
  engineStartAck('engine.start_ack'),
  engineStartError('engine.start_error'),
  engineRecord('engine.state.record'),
  enginePause('engine.state.pause'),
  engineStop('engine.state.stop'),
  engineError('engine.state.error'),
  stopRequest('stop.request'),
  engineStopResult('engine.stop.result'),
  mediaProbe('media.probe'),
  dbPending('db.pending'),
  dbReady('db.ready'),
  dbDiscard('db.discard'),
  playbackLoad('playback.load'),
  playerFrame('playback.player'),
  coordinatorFrame('playback.coordinator'),
  renderFrame('playback.render'),
  playbackSeek('playback.seek'),
  playbackStop('playback.stop');

  const VoiceEvent(this.code);
  final String code;
}

enum VoiceOutcome {
  user,
  lifecycle,
  appLock,
  focus,
  nativePause,
  nativeStop,
  nativeError,
  timeout,
  cancelled,
  expected,
  unexpected,
  missing,
  readable,
  invalid,
}

enum VoiceNativeError { record, stateMinusOne, platformOther, other }

class VoiceDiagnosticEntry {
  const VoiceDiagnosticEntry(
    this.sequence,
    this.elapsedMs,
    this.attempt,
    this.event, {
    this.outcome,
    this.bytes,
    this.durationMs,
    this.exists,
    this.nativeError,
    this.session,
    this.positionMs,
    this.playbackState,
    this.preview,
  });
  final int sequence, elapsedMs, attempt;
  final VoiceEvent event;
  final VoiceOutcome? outcome;
  final int? bytes, durationMs;
  final bool? exists;
  final VoiceNativeError? nativeError;
  final int? session, positionMs, playbackState;
  final bool? preview;
  String get line =>
      '#$sequence +${elapsedMs}ms attempt=$attempt ${event.code}'
      '${outcome == null ? '' : ' result=${outcome!.name}'}'
      '${exists == null ? '' : ' exists=$exists'}'
      '${bytes == null ? '' : ' bytes=$bytes'}'
      '${durationMs == null ? '' : ' duration_ms=$durationMs'}'
      '${session == null ? '' : ' session=S$session'}'
      '${positionMs == null ? '' : ' position_ms=$positionMs'}'
      '${playbackState == null ? '' : ' state_code=$playbackState'}'
      '${preview == null ? '' : ' preview=$preview'}'
      '${nativeError == null ? '' : ' error_class=${nativeError == VoiceNativeError.other ? 'other' : 'platform'} error_code=${nativeError!.name}'}';
}

class VoiceDiagnostics {
  VoiceDiagnostics({
    this.enabled = voiceDiagnosticsEnabled,
    this.capacity = 256,
  }) : assert(capacity > 0) {
    _clock.start();
  }
  final bool enabled;
  final int capacity;
  final Stopwatch _clock = Stopwatch();
  final Queue<VoiceDiagnosticEntry> _events = Queue();
  int _sequence = 0, _attempt = 0;
  String buildInfo =
      'build=unknown app=unknown platform=unknown model=unknown os=unknown';
  int begin() {
    final id = ++_attempt;
    event(id, VoiceEvent.startRequest);
    return id;
  }

  void event(
    int attempt,
    VoiceEvent code, {
    VoiceOutcome? outcome,
    int? bytes,
    int? durationMs,
    bool? exists,
    VoiceNativeError? nativeError,
    int? session,
    int? positionMs,
    int? playbackState,
    bool? preview,
  }) {
    if (!enabled) return;
    if (_events.length == capacity) _events.removeFirst();
    _events.add(
      VoiceDiagnosticEntry(
        ++_sequence,
        _clock.elapsedMilliseconds,
        attempt,
        code,
        outcome: outcome,
        bytes: bytes,
        durationMs: durationMs,
        exists: exists,
        nativeError: nativeError,
        session: session,
        positionMs: positionMs,
        playbackState: playbackState,
        preview: preview,
      ),
    );
  }

  List<VoiceDiagnosticEntry> get snapshot => List.unmodifiable(_events);
  String copySnapshot() => [
    'HAJNAL_VOICE_CAPTURE_V1',
    buildInfo,
    ...snapshot.map((e) => e.line),
  ].join('\n');
}
