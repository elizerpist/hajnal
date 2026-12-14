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
  playbackStop('playback.stop'),
  playbackPause('playback.pause'),
  playbackResume('playback.resume'),
  playbackAck('playback.ack'),
  seekDragStart('playback.drag.start'),
  seekDragDrop('playback.drag.drop'),
  seekDragCancel('playback.drag.cancel'),
  interaction('interaction');

  const VoiceEvent(this.code);
  final String code;
}

enum VoiceReset { restart, sourceChange, backwardSeek, completed }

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
    this.seekRevision,
    this.reset,
    this.originX,
    this.trackWidth,
    this.fillEndX,
    this.interactionCode,
    this.pointer,
    this.ownerCode,
    this.imePhase,
    this.blockedReasons,
    this.page,
    this.settling,
    this.hitbox,
    this.imeInset,
    this.imeProgress,
  });
  final int sequence, elapsedMs, attempt;
  final VoiceEvent event;
  final VoiceOutcome? outcome;
  final int? bytes, durationMs;
  final bool? exists;
  final VoiceNativeError? nativeError;
  final int? session, positionMs, playbackState;
  final bool? preview;
  final int? seekRevision;
  final VoiceReset? reset;
  final double? originX, trackWidth, fillEndX, imeInset, imeProgress;
  final int? interactionCode,
      pointer,
      ownerCode,
      imePhase,
      blockedReasons,
      page;
  final bool? settling, hitbox;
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
      '${seekRevision == null ? '' : ' seek_revision=$seekRevision'}'
      '${session == null ? '' : ' memo=M$session'}'
      '${reset == null ? '' : ' reset=${reset!.name}'}'
      '${originX == null ? '' : ' origin_x=$originX width=$trackWidth fill_end_x=$fillEndX'}'
      '${interactionCode == null ? '' : ' interaction=$interactionCode pointer=$pointer owner=$ownerCode ime=$imePhase blocked=$blockedReasons page=$page settling=$settling hitbox=$hitbox ime_inset=$imeInset ime_progress=$imeProgress'}'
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
    int? seekRevision,
    VoiceReset? reset,
    double? originX,
    double? trackWidth,
    double? fillEndX,
    int? interactionCode,
    int? pointer,
    int? ownerCode,
    int? imePhase,
    int? blockedReasons,
    int? page,
    bool? settling,
    bool? hitbox,
    double? imeInset,
    double? imeProgress,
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
        seekRevision: seekRevision,
        reset: reset,
        originX: originX,
        trackWidth: trackWidth,
        fillEndX: fillEndX,
        interactionCode: interactionCode,
        pointer: pointer,
        ownerCode: ownerCode,
        imePhase: imePhase,
        blockedReasons: blockedReasons,
        page: page,
        settling: settling,
        hitbox: hitbox,
        imeInset: imeInset,
        imeProgress: imeProgress,
      ),
    );
  }

  /// Numeric interaction metadata shares the audio trace's monotonic clock.
  void interaction(
    int code, {
    int? pointer,
    int? ownerCode,
    int? imePhase,
    int? blockedReasons,
    int? page,
    bool? settling,
    bool? hitbox,
    double? imeInset,
    double? imeProgress,
  }) => event(
    0,
    VoiceEvent.interaction,
    interactionCode: code,
    pointer: pointer,
    ownerCode: ownerCode,
    imePhase: imePhase,
    blockedReasons: blockedReasons,
    page: page,
    settling: settling,
    hitbox: hitbox,
    imeInset: imeInset,
    imeProgress: imeProgress,
  );

  List<VoiceDiagnosticEntry> get snapshot => List.unmodifiable(_events);
  String copySnapshot() => [
    'HAJNAL_VOICE_CAPTURE_V1',
    buildInfo,
    ...snapshot.map((e) => e.line),
  ].join('\n');
}
