import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../voice/application/microphone_lease.dart';
import '../../voice/application/voice_diagnostics.dart';
import '../../voice/application/voice_ports.dart';
import '../domain/dictation_engine.dart';
import 'dictation_ports.dart';
import 'dictation_settings_store.dart';

enum DictationPhase { idle, starting, recording, transcribing, failed }

class DictationResult {
  const DictationResult(this.reflectionId, this.text, this.attempt);
  final int reflectionId, attempt;
  final String text;
}

class _Attempt {
  _Attempt(this.id, this.reflectionId, this.engine, this.reservation);
  final int id, reflectionId;
  final DictationEngine engine;
  final MicrophoneReservation reservation;
  DictationSession? session;
  final cancellation = DictationCancellation();
  Future<String>? finishing;
  Future<void>? cancelling;
  bool cancelled = false;
  bool safeToRelease = true;
}

class DictationCoordinator extends ChangeNotifier {
  DictationCoordinator(
    this._settings,
    this._runtime,
    this._microphone, {
    Future<void> Function()? prepareAudio,
    VoiceDiagnostics? diagnostics,
  }) : _prepareAudio = prepareAudio,
       diagnostics = diagnostics ?? VoiceDiagnostics() {
    _interruptions = _runtime.interruptions.listen((event) {
      if (_attempt?.id == event.attempt) unawaited(cancel(event.reason));
    });
  }

  final DictationSettingsStore _settings;
  final DictationRuntime _runtime;
  final MicrophoneLease _microphone;
  final Future<void> Function()? _prepareAudio;
  final VoiceDiagnostics diagnostics;
  late final StreamSubscription<VoiceInterruption> _interruptions;
  Future<void>? _starting;
  Future<void> _selectionQueue = Future.value();
  final Map<DictationEngine, DictationAvailability> _availability = {};
  Map<DictationEngine, DictationAvailability> get availability =>
      Map.unmodifiable(_availability);
  DictationEngine _selected = DictationEngine.whisperBase;
  DictationEngine get selected => _selected;
  DictationPhase phase = DictationPhase.idle;
  String? error;
  _Attempt? _attempt;
  bool _closed = false;

  void _notify() {
    if (!_closed) notifyListeners();
  }

  static DictationEngineTag _tag(DictationEngine engine) => switch (engine) {
    DictationEngine.system => DictationEngineTag.system,
    DictationEngine.whisperBase => DictationEngineTag.whisperBase,
    DictationEngine.whisperSmall => DictationEngineTag.whisperSmall,
    DictationEngine.parakeetV3 => DictationEngineTag.parakeetV3,
  };

  Future<void> load() async {
    try {
      _selected = await _settings.load();
      for (final engine in DictationEngine.values) {
        try {
          _availability[engine] = await _runtime.availability(engine);
        } catch (_) {
          _availability[engine] = DictationAvailability.unknown;
        }
        diagnostics.dictationEvent(
          0,
          DictationEvent.availability,
          engine: _tag(engine),
          outcome: switch (_availability[engine]) {
            DictationAvailability.available => VoiceOutcome.readable,
            DictationAvailability.unavailable => VoiceOutcome.missing,
            _ => VoiceOutcome.unknown,
          },
        );
      }
      error = null;
    } catch (_) {
      error = 'A diktálási beállítás nem olvasható.';
    }
    _notify();
  }

  Future<void> select(DictationEngine engine) {
    if (_closed || _availability[engine] != DictationAvailability.available) {
      return Future.value();
    }
    final operation = _selectionQueue.then((_) => _select(engine));
    _selectionQueue = operation;
    return operation;
  }

  Future<void> _select(DictationEngine engine) async {
    try {
      await _settings.save(engine);
      _selected = engine;
      diagnostics.dictationEvent(
        0,
        DictationEvent.selected,
        engine: _tag(engine),
      );
      error = null;
    } catch (_) {
      error = 'A diktálási beállítás nem menthető.';
    }
    _notify();
  }

  Future<void> start(int reflectionId) {
    if (_starting != null) return Future.value();
    final operation = _start(reflectionId);
    _starting = operation;
    return operation.whenComplete(() => _starting = null);
  }

  Future<void> _start(int reflectionId) async {
    if (_closed || _attempt != null) return;
    if (_availability[selected] != DictationAvailability.available) {
      phase = DictationPhase.failed;
      error = 'A kiválasztott diktálómotor nem érhető el.';
      _notify();
      return;
    }
    final reservation = _microphone.tryAcquire();
    if (reservation == null) {
      phase = DictationPhase.failed;
      error = 'A mikrofont egy másik hangművelet használja.';
      _notify();
      return;
    }
    final attempt = _Attempt(
      diagnostics.beginDictation(_tag(selected)),
      reflectionId,
      selected,
      reservation,
    );
    _attempt = attempt;
    phase = DictationPhase.starting;
    error = null;
    _notify();
    try {
      await _prepareAudio?.call();
      if (attempt.cancelled) return;
      attempt.safeToRelease = false;
      attempt.session = await _runtime.begin(
        attempt.engine,
        attempt.id,
        attempt.cancellation,
      );
      if (attempt.cancelled) {
        await attempt.session!.cancel();
        attempt.safeToRelease = true;
        return;
      }
      phase = DictationPhase.recording;
      diagnostics.dictationEvent(attempt.id, DictationEvent.recordStart);
    } catch (failure) {
      if (attempt.session == null && failure is! DictationMicrophoneHeld) {
        attempt.safeToRelease = true;
      }
      if (!attempt.cancelled) {
        if (failure is DictationUnavailable) {
          _availability[attempt.engine] = failure.availability;
        }
        final code = failure is DictationException
            ? failure.code
            : DictationError.other;
        diagnostics.dictationEvent(
          attempt.id,
          DictationEvent.error,
          error: code,
        );
        phase = DictationPhase.failed;
        error = switch (code) {
          DictationError.permission =>
            'A diktáláshoz mikrofon- és beszédfelismerési engedély szükséges.',
          DictationError.unavailable =>
            'A kiválasztott offline diktálómotor nem érhető el.',
          DictationError.model => 'A diktálási modell nem tölthető be.',
          DictationError.microphone => 'A mikrofon nem indítható.',
          _ => 'A diktálás nem indítható. Próbáld újra.',
        };
      }
    } finally {
      if (attempt.cancelled || attempt.session == null) {
        if (attempt.safeToRelease) attempt.reservation.release();
        if (identical(_attempt, attempt)) _attempt = null;
      }
      _notify();
    }
  }

  Future<DictationResult?> stop() async {
    final attempt = _attempt;
    if (attempt?.session == null || attempt!.finishing != null) return null;
    final operation = attempt.finishing = Future<String>.sync(
      attempt.session!.finish,
    );
    phase = DictationPhase.transcribing;
    diagnostics.dictationEvent(
      attempt.id,
      DictationEvent.recordStop,
      outcome: VoiceOutcome.user,
    );
    _notify();
    final clock = Stopwatch()..start();
    try {
      final text = await operation;
      attempt.safeToRelease = true;
      if (attempt.cancelled || !identical(_attempt, attempt)) return null;
      diagnostics.dictationEvent(
        attempt.id,
        DictationEvent.recognition,
        durationMs: clock.elapsedMilliseconds,
      );
      diagnostics.dictationEvent(
        attempt.id,
        DictationEvent.result,
        resultLength: text.length,
      );
      phase = DictationPhase.idle;
      return DictationResult(attempt.reflectionId, text, attempt.id);
    } catch (_) {
      if (attempt.cancelling == null) {
        try {
          await attempt.session!.cancel();
          attempt.safeToRelease = true;
        } catch (_) {}
      }
      if (!attempt.cancelled) {
        diagnostics.dictationEvent(
          attempt.id,
          DictationEvent.error,
          error: DictationError.recognition,
        );
        phase = DictationPhase.failed;
        error = 'A beszéd átírása nem sikerült.';
      }
      return null;
    } finally {
      try {
        await attempt.cancelling;
      } catch (_) {}
      if (attempt.safeToRelease) attempt.reservation.release();
      if (identical(_attempt, attempt)) _attempt = null;
      _notify();
    }
  }

  Future<void> cancel([VoiceOutcome reason = VoiceOutcome.cancelled]) async {
    final attempt = _attempt;
    if (attempt == null || attempt.cancelled) return;
    attempt.cancelled = true;
    attempt.cancellation.cancel();
    diagnostics.dictationEvent(
      attempt.id,
      DictationEvent.recordStop,
      outcome: reason,
    );
    final interrupted =
        reason == VoiceOutcome.nativeError ||
        reason == VoiceOutcome.nativeStop ||
        reason == VoiceOutcome.nativePause ||
        reason == VoiceOutcome.focus;
    phase = interrupted ? DictationPhase.failed : DictationPhase.idle;
    error = interrupted ? 'A diktálás megszakadt. Próbáld újra.' : null;
    _notify();
    if (attempt.session case final session?) {
      attempt.cancelling = session.cancel();
      try {
        await attempt.cancelling;
        attempt.safeToRelease = true;
      } catch (_) {
        phase = DictationPhase.failed;
        error =
            'A mikrofont nem sikerült lezárni. Indítsd újra az alkalmazást.';
      } finally {
        if (attempt.finishing == null) {
          if (attempt.safeToRelease) attempt.reservation.release();
          if (identical(_attempt, attempt)) _attempt = null;
        }
        _notify();
      }
    }
  }

  void recordInsertion(DictationResult result, {required bool inserted}) {
    diagnostics.dictationEvent(
      result.attempt,
      DictationEvent.insertion,
      resultLength: result.text.length,
      outcome: inserted ? VoiceOutcome.expected : VoiceOutcome.cancelled,
    );
  }

  Future<void> close() async {
    await cancel();
    await _starting;
    await _selectionQueue;
    await _interruptions.cancel();
    _closed = true;
    super.dispose();
  }
}
