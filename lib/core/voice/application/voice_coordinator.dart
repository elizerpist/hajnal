import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'voice_ports.dart';
import 'voice_diagnostics.dart';
import 'microphone_lease.dart';

enum VoiceFailure { start, saving, playback, deletion, interrupted }

class _Attempt {
  _Attempt(this.number, this.reservation);
  final int number;
  final MicrophoneReservation reservation;
  String? id;
  bool pending = false,
      nativeStarted = false,
      confirmed = false,
      cancelled = false;
  VoiceOutcome? reason;
  Future<void>? closing;
  Future<bool>? confirmation;
}

class VoiceCoordinator extends ChangeNotifier {
  VoiceCoordinator(
    this._store,
    this._platform, {
    String Function()? newId,
    VoiceDiagnostics? diagnostics,
    MicrophoneLease? microphone,
  }) : _newId = newId ?? _randomId,
       diagnostics = diagnostics ?? VoiceDiagnostics(),
       microphone = microphone ?? MicrophoneLease() {
    _interrupt = _platform.interruptions.listen((event) {
      if (_attempt?.number == event.attempt ||
          (event.attempt == 0 &&
              (playingId != null || _playbackOperation != null))) {
        unawaited(interrupt(event.reason));
      }
    });
    _finished = _platform.playbackFinished.listen((_) {
      playingId = null;
      isPlaying = false;
      notifyListeners();
    });
    _playbackFailure = _platform.playbackFailures.listen((_) {
      retryId = playingId;
      playingId = null;
      isPlaying = false;
      error = 'A hangfelvétel nem érhető el.';
      failure = VoiceFailure.playback;
      notifyListeners();
    });
    _position = _platform.positions.listen((value) {
      position.value = value;
    });
  }
  final VoiceStore _store;
  final VoicePlatform _platform;
  final String Function() _newId;
  final VoiceDiagnostics diagnostics;
  final MicrophoneLease microphone;
  final Set<MicrophoneReservation> _blockedReservations = {};
  late final StreamSubscription<VoiceInterruption> _interrupt;
  late final StreamSubscription<void> _finished, _playbackFailure;
  late final StreamSubscription<Duration> _position;
  final elapsed = ValueNotifier<Duration>(Duration.zero);
  final position = ValueNotifier<Duration>(Duration.zero);
  String? _recordingId;
  _Attempt? _attempt;
  String? playingId;
  bool isPlaying = false;
  Future<void>? _starting, _stopping, _interrupting, _playbackOperation;
  bool _closed = false;
  Timer? _timer;
  final Stopwatch _recordingClock = Stopwatch();
  String? error;
  VoiceFailure? failure;
  String? retryId;
  bool saving = false;
  bool get recording => _recordingId != null;
  bool get busy =>
      saving ||
      _starting != null ||
      _stopping != null ||
      _playbackOperation != null;
  Stream<List<VoiceMemo>> watchReady(int reflectionId) =>
      _store.watchReady(reflectionId);
  static String _randomId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> start(int reflectionId) {
    if (busy || recording || _closed) return Future.value();
    final reservation = microphone.tryAcquire();
    if (reservation == null) {
      error = 'A mikrofont egy másik hangművelet használja.';
      failure = VoiceFailure.start;
      notifyListeners();
      return Future.value();
    }
    final attempt = _Attempt(diagnostics.begin(), reservation);
    _attempt = attempt;
    final operation = _begin(reflectionId, attempt);
    _starting = operation;
    notifyListeners();
    return operation.whenComplete(() async {
      _starting = null;
      if (!attempt.confirmed) {
        await _releaseAfterClose(attempt);
        if (identical(_attempt, attempt)) _attempt = null;
      }
      notifyListeners();
    });
  }

  Future<void> _releaseAfterClose(_Attempt attempt) async {
    try {
      await _starting;
      await attempt.closing;
      attempt.reservation.release();
    } catch (_) {
      _blockedReservations.add(attempt.reservation);
    }
  }

  Future<void> _begin(int reflectionId, _Attempt attempt) async {
    error = null;
    failure = null;
    try {
      await _platform.stopPlayback();
      if (attempt.cancelled) return;
      playingId = null;
      isPlaying = false;
      diagnostics.event(attempt.number, VoiceEvent.permissionBegin);
      final permitted = await _platform.requestPermission();
      diagnostics.event(
        attempt.number,
        permitted ? VoiceEvent.permissionGranted : VoiceEvent.permissionDenied,
      );
      if (attempt.cancelled) return;
      if (!permitted) {
        error =
            'A mikrofon engedélye szükséges. A beállításokban kapcsolhatod be.';
        failure = VoiceFailure.start;
        return;
      }
      final id = _newId();
      attempt.id = id;
      await _store.createPending(id, reflectionId, DateTime.now().toUtc());
      attempt.pending = true;
      diagnostics.event(attempt.number, VoiceEvent.dbPending);
      if (attempt.cancelled) {
        await _endAttempt(attempt, false);
        return;
      }
      attempt.nativeStarted = true;
      final result = await _platform.start(id, attempt.number);
      if (attempt.cancelled) {
        await _endAttempt(attempt, false);
        return;
      }
      if (result != VoiceStartResult.confirmed) {
        attempt.reason = switch (result) {
          VoiceStartResult.nativeError => VoiceOutcome.nativeError,
          VoiceStartResult.nativeStop => VoiceOutcome.nativeStop,
          VoiceStartResult.timeout => VoiceOutcome.timeout,
          VoiceStartResult.focusDenied => VoiceOutcome.focus,
          VoiceStartResult.cancelled => VoiceOutcome.cancelled,
          VoiceStartResult.confirmed => VoiceOutcome.cancelled,
        };
        throw StateError('Start was not confirmed');
      }
      attempt.confirmed = true;
      attempt.confirmation = _store.confirmStarted(id);
      _recordingId = id;
      _recordingClock
        ..reset()
        ..start();
      elapsed.value = Duration.zero;
      _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
        elapsed.value = _recordingClock.elapsed;
      });
      if (!await attempt.confirmation!) {
        throw StateError('Recording no longer exists');
      }
    } catch (_) {
      error = 'A felvétel nem indítható. Próbáld újra.';
      failure = VoiceFailure.start;
      attempt.reason ??= VoiceOutcome.nativeError;
      if (attempt.pending && attempt.closing == null) {
        diagnostics.event(
          attempt.number,
          VoiceEvent.stopRequest,
          outcome: attempt.reason,
        );
      }
      if (_recordingId == attempt.id) {
        _recordingId = null;
        _timer?.cancel();
        _recordingClock.stop();
      }
      attempt.confirmed = false;
      await _endAttempt(attempt, false);
    }
  }

  Future<void> stop() {
    if (_stopping case final active?) return active;
    final operation = _finish(VoiceOutcome.user);
    _stopping = operation;
    notifyListeners();
    return operation.whenComplete(() {
      _stopping = null;
      notifyListeners();
    });
  }

  Future<void> _finish(VoiceOutcome reason) async {
    final attempt = _attempt;
    if (attempt == null) return;
    attempt.reason ??= reason;
    diagnostics.event(
      attempt.number,
      VoiceEvent.stopRequest,
      outcome: attempt.reason,
    );
    final confirmed = attempt.confirmed;
    if (!confirmed) {
      attempt.cancelled = true;
      error = 'A felvétel nem indult el. Próbáld újra.';
      failure = VoiceFailure.start;
    }
    _recordingId = null;
    _timer?.cancel();
    _recordingClock.stop();
    saving = confirmed;
    notifyListeners();
    try {
      await _endAttempt(attempt, confirmed);
    } catch (_) {
      error = 'A hang mentése nem sikerült. Próbáld újra.';
      failure = VoiceFailure.saving;
    } finally {
      saving = false;
      attempt.confirmed = false;
      if (_starting == null) {
        await _releaseAfterClose(attempt);
      } else {
        unawaited(_releaseAfterClose(attempt));
      }
      if (identical(_attempt, attempt) && _starting == null) _attempt = null;
    }
  }

  Future<void> _endAttempt(_Attempt attempt, bool save) {
    if (!attempt.pending) return Future.value();
    return attempt.closing ??= _closeAttempt(attempt, save);
  }

  Future<void> _closeAttempt(_Attempt attempt, bool save) async {
    final id = attempt.id!;
    if (!save) {
      await _store.discard(id);
      diagnostics.event(attempt.number, VoiceEvent.dbDiscard);
    }
    var stopped = VoiceStopResult.missing;
    try {
      if (attempt.nativeStarted) stopped = await _platform.stopRecording();
    } catch (_) {
      diagnostics.event(
        attempt.number,
        VoiceEvent.engineStopResult,
        outcome: VoiceOutcome.invalid,
      );
      rethrow;
    } finally {
      if (!save) await _cleanup();
    }
    diagnostics.event(
      attempt.number,
      VoiceEvent.engineStopResult,
      outcome: switch (stopped) {
        VoiceStopResult.expected => VoiceOutcome.expected,
        VoiceStopResult.missing => VoiceOutcome.missing,
        VoiceStopResult.unexpected => VoiceOutcome.unexpected,
      },
    );
    final confirmed =
        save && await (attempt.confirmation ?? Future.value(false));
    if (confirmed && stopped == VoiceStopResult.expected) {
      final saved = await _finishPending(id, attempt: attempt.number);
      final interrupted =
          saved &&
          (attempt.reason == VoiceOutcome.nativeError ||
              attempt.reason == VoiceOutcome.nativeStop ||
              attempt.reason == VoiceOutcome.nativePause);
      error = !saved
          ? 'A felvétel üres vagy nem játszható le. Készíts újat.'
          : interrupted
          ? 'A felvétel megszakadt. Az addigi hangot elmentettük.'
          : null;
      failure = !saved
          ? VoiceFailure.start
          : interrupted
          ? VoiceFailure.interrupted
          : null;
    } else {
      if (save) {
        error = 'A hang mentése nem sikerült. Próbáld újra.';
        failure = VoiceFailure.saving;
      }
    }
    attempt.pending = false;
  }

  Future<bool> _finishPending(String id, {int attempt = 0}) async {
    var media = await _platform.inspect(id, finalFile: true, attempt: attempt);
    var staging = false;
    if (media == null) {
      media = await _platform.inspect(id, finalFile: false, attempt: attempt);
      if (media == null) {
        await _store.discard(id);
        diagnostics.event(attempt, VoiceEvent.dbDiscard);
        return false;
      }
      staging = true;
    }
    final valid = media.byteLength > 0 && media.duration > Duration.zero;
    diagnostics.event(
      attempt,
      VoiceEvent.mediaProbe,
      exists: true,
      bytes: media.byteLength,
      durationMs: media.duration.inMilliseconds,
      outcome: valid ? VoiceOutcome.readable : VoiceOutcome.invalid,
    );
    if (!valid) {
      await _store.discard(id);
      diagnostics.event(attempt, VoiceEvent.dbDiscard);
      return false;
    }
    if (staging) await _platform.promote(id);
    if (!await _store.markReady(id, media)) {
      await _store.discard(id);
      return false;
    }
    diagnostics.event(attempt, VoiceEvent.dbReady);
    return true;
  }

  Future<void> recover() async {
    if (busy || recording) return;
    saving = true;
    error = null;
    notifyListeners();
    try {
      await _platform.stopPlayback();
      playingId = null;
      isPlaying = false;
      final pending = await _store.pending();
      for (final memo in await _store.starting()) {
        await _store.discard(memo.id);
        diagnostics.event(0, VoiceEvent.dbDiscard);
      }
      await _cleanup();
      for (final memo in pending) {
        await _finishPending(memo.id);
      }
      await _cleanup();
      final retained = (await _store.pending()).map((memo) => memo.id).toSet();
      for (final id in await _platform.stagingIds()) {
        if (!retained.contains(id)) await _platform.removeStaging(id);
      }
    } catch (_) {
      error = 'A hang mentése nem sikerült. Próbáld újra.';
      failure = VoiceFailure.saving;
    } finally {
      saving = false;
      notifyListeners();
    }
  }

  Future<void> _cleanup() async {
    for (final id in await _store.cleanupTasks()) {
      await _platform.remove(id);
      await _store.finishCleanup(id);
    }
  }

  Future<bool> removeMemo(String id, int reflectionId) async {
    if (busy || recording) return false;
    try {
      if (playingId == id) {
        await _platform.stopPlayback();
        playingId = null;
        isPlaying = false;
      }
      final completed = await _store.removeMemo(id, reflectionId);
      try {
        await _cleanup();
        error = null;
      } catch (_) {
        error = 'A fájl takarítása nem sikerült. Próbáld újra.';
        failure = VoiceFailure.saving;
      }
      notifyListeners();
      return completed;
    } catch (_) {
      error = 'A törlés nem sikerült. Próbáld újra.';
      failure = VoiceFailure.deletion;
      retryId = id;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> play(String id) {
    if (busy || recording || _closed) return Future.value();
    final operation = _play(id);
    _playbackOperation = operation;
    notifyListeners();
    return operation.whenComplete(() {
      _playbackOperation = null;
      notifyListeners();
    });
  }

  Future<void> _play(String id) async {
    try {
      if (playingId == id) {
        if (isPlaying) {
          await _platform.pausePlayback();
          isPlaying = false;
        } else {
          isPlaying = true;
          await _platform.resumePlayback();
          if (playingId != id) return;
        }
      } else {
        await _platform.stopPlayback();
        playingId = id;
        isPlaying = true;
        await _platform.play(id);
        if (playingId != id) return;
      }
      error = null;
      failure = null;
    } catch (_) {
      playingId = null;
      isPlaying = false;
      error = 'A hangfelvétel nem érhető el.';
      failure = VoiceFailure.playback;
      retryId = id;
    }
    notifyListeners();
  }

  Future<void> interrupt([VoiceOutcome reason = VoiceOutcome.lifecycle]) {
    if (_closed) return Future.value();
    if (_interrupting case final current?) return current;
    final operation = _doInterrupt(reason);
    _interrupting = operation;
    return operation.whenComplete(() => _interrupting = null);
  }

  Future<void> _doInterrupt(VoiceOutcome reason) async {
    if (_stopping case final current?) {
      await current;
    } else {
      final operation = _finish(reason);
      _stopping = operation;
      try {
        await operation;
      } finally {
        _stopping = null;
      }
    }
    await _playbackOperation;
    await _platform.stopPlayback();
    playingId = null;
    isPlaying = false;
    notifyListeners();
  }

  Future<void> close() async {
    await interrupt();
    await _starting;
    _closed = true;
    await _interrupt.cancel();
    await _finished.cancel();
    await _playbackFailure.cancel();
    await _position.cancel();
    await _platform.dispose();
    for (final reservation in _blockedReservations) {
      reservation.release();
    }
    _blockedReservations.clear();
    elapsed.dispose();
    position.dispose();
    super.dispose();
  }
}
