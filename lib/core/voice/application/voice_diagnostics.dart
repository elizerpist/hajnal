import 'dart:collection';
import 'package:flutter/foundation.dart';

const voiceDiagnosticsEnabled = bool.fromEnvironment(
  'HAJNAL_VOICE_DIAGNOSTICS',
);

enum DiagnosticCategory { voice, dictation }

abstract interface class DiagnosticCode {
  String get code;
  DiagnosticCategory get category;
}

enum VoiceEvent implements DiagnosticCode {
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
  dbDiscard('db.discard');

  const VoiceEvent(this.code);
  @override
  final String code;
  @override
  DiagnosticCategory get category => DiagnosticCategory.voice;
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
  unknown,
  readable,
  invalid,
}

enum VoiceNativeError { record, stateMinusOne, platformOther, other }

enum DictationEngineTag {
  system('system'),
  whisperBase('whisper_base'),
  whisperSmall('whisper_small'),
  parakeetV3('parakeet_v3');

  const DictationEngineTag(this.id);
  final String id;
}

enum DictationEvent implements DiagnosticCode {
  selected('dictation.selected'),
  availability('dictation.availability'),
  modelCheck('dictation.model.check'),
  modelLoad('dictation.model.load'),
  permission('dictation.permission'),
  recordStart('dictation.record.start'),
  recordStop('dictation.record.stop'),
  recognition('dictation.recognition'),
  error('dictation.error'),
  result('dictation.result'),
  insertion('dictation.insertion');

  const DictationEvent(this.code);
  @override
  final String code;
  @override
  DiagnosticCategory get category => DiagnosticCategory.dictation;
}

enum DictationError {
  unavailable,
  permission,
  microphone,
  model,
  recognition,
  cancelled,
  other,
}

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
    this.engine,
    this.resultLength,
    this.samples,
    this.dictationError,
  });
  final int sequence, elapsedMs, attempt;
  final DiagnosticCode event;
  final VoiceOutcome? outcome;
  final int? bytes, durationMs, resultLength, samples;
  final bool? exists;
  final VoiceNativeError? nativeError;
  final DictationEngineTag? engine;
  final DictationError? dictationError;
  DiagnosticCategory get category => event.category;
  String get line =>
      '#$sequence +${elapsedMs}ms category=${category.name} attempt=$attempt ${event.code}'
      '${outcome == null ? '' : ' result=${outcome!.name}'}'
      '${exists == null ? '' : ' exists=$exists'}'
      '${bytes == null ? '' : ' bytes=$bytes'}'
      '${durationMs == null ? '' : ' duration_ms=$durationMs'}'
      '${engine == null ? '' : ' engine=${engine!.id}'}'
      '${samples == null ? '' : ' samples=$samples'}'
      '${resultLength == null ? '' : ' result_length=$resultLength'}'
      '${dictationError == null ? '' : ' error_code=${dictationError!.name}'}'
      '${nativeError == null ? '' : ' error_class=${nativeError == VoiceNativeError.other ? 'other' : 'platform'} error_code=${nativeError!.name}'}';
}

class VoiceDiagnostics extends ChangeNotifier {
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

  int beginDictation(DictationEngineTag engine) {
    final id = ++_attempt;
    dictationEvent(id, DictationEvent.selected, engine: engine);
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
  }) {
    if (!enabled) return;
    _add(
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
      ),
    );
  }

  void dictationEvent(
    int attempt,
    DictationEvent code, {
    VoiceOutcome? outcome,
    DictationEngineTag? engine,
    DictationError? error,
    int? durationMs,
    int? resultLength,
    int? samples,
  }) {
    if (!enabled) return;
    _add(
      VoiceDiagnosticEntry(
        ++_sequence,
        _clock.elapsedMilliseconds,
        attempt,
        code,
        outcome: outcome,
        engine: engine,
        dictationError: error,
        durationMs: durationMs,
        resultLength: resultLength,
        samples: samples,
      ),
    );
  }

  void _add(VoiceDiagnosticEntry entry) {
    if (_events.length == capacity) _events.removeFirst();
    _events.add(entry);
    notifyListeners();
  }

  List<VoiceDiagnosticEntry> get snapshot => List.unmodifiable(_events);
  String copySnapshot() => [
    'HAJNAL_VOICE_CAPTURE_V1',
    buildInfo,
    ...snapshot.map((e) => e.line),
  ].join('\n');
}
