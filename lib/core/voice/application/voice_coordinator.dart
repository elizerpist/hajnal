import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../lifecycle/operation_tracker.dart';
import 'voice_ports.dart';
import 'voice_diagnostics.dart';
import 'voice_recording_levels.dart';

enum VoiceFailure { start, saving, playback, deletion, interrupted }

class _Attempt {
  _Attempt(this.number);
  final int number;
  String? id;
  bool pending = false,
      nativeStarted = false,
      confirmed = false,
      cancelled = false;
  VoiceOutcome? reason;
  Future<void>? closing;
  Future<bool>? confirmation;
}

class VoiceSeekDrag {
  VoiceSeekDrag._(this.session, this.position, this.wasPlaying);
  final int session;
  final Duration position;
  final bool wasPlaying;
  Future<void> _pause = Future.value();
}

class VoiceCoordinator extends ChangeNotifier {
  VoiceCoordinator(
    this._store,
    this._platform, {
    String Function()? newId,
    VoiceDiagnostics? diagnostics,
  }) : _newId = newId ?? _randomId,
       diagnostics = diagnostics ?? VoiceDiagnostics() {
    _interrupt = _platform.interruptions.listen((event) {
      if (_attempt?.number == event.attempt ||
          (event.attempt == 0 &&
              (playingId != null || _playbackOperation != null))) {
        unawaited(interrupt(event.reason));
      }
    });
    _frames = _platform.playbackFrames.listen(_acceptPlaybackFrame);
    if (_platform case VoiceAmplitudeSource source) {
      _amplitudes = source.amplitudes.listen((sample) {
        if (recording && _attempt?.confirmed == true) {
          recordingLevels.add(sample.attempt, sample.decibels);
        }
      });
    }
  }
  final VoiceStore _store;
  final VoicePlatform _platform;
  final String Function() _newId;
  final VoiceDiagnostics diagnostics;
  late final StreamSubscription<VoiceInterruption> _interrupt;
  late final StreamSubscription<VoicePlaybackFrame> _frames;
  StreamSubscription<VoiceAmplitude>? _amplitudes;
  final recordingLevels = VoiceRecordingLevels();
  final elapsed = ValueNotifier<Duration>(Duration.zero);
  final playback = ValueNotifier<VoicePlaybackFrame?>(null);
  int _nextPlaybackSession = 0;
  int _nextSeekRevision = 0, _expectedSeekRevision = 0;
  Completer<VoicePlaybackFrame?>? _seekAcknowledged;
  VoiceSeekDrag? _drag;
  int? _playbackSession;
  ({int session, Duration target})? _pendingSeek;
  String? _recordingId;
  _Attempt? _attempt;
  String? playingId;
  bool isPlaying = false;
  Future<void>? _starting,
      _stopping,
      _interrupting,
      _playbackOperation,
      _seekOperation;
  final _operations = OperationTracker();
  Future<void>? _closeOperation;
  bool _removing = false,
      _quiescent = false,
      _closed = false,
      _suspended = false;
  Timer? _timer;
  final Stopwatch _recordingClock = Stopwatch();
  String? error;
  VoiceFailure? failure;
  String? retryId;
  bool saving = false;
  bool get recording => _recordingId != null;
  bool get busy =>
      _suspended ||
      saving ||
      _starting != null ||
      _stopping != null ||
      _interrupting != null ||
      _playbackOperation != null ||
      _seekOperation != null ||
      _removing;
  Stream<List<VoiceMemo>> watchOwner(VoiceOwner owner) =>
      _store.watchOwner(owner);

  bool canPlay(String id) =>
      !_operations.closed &&
      !_closed &&
      !_suspended &&
      !recording &&
      !saving &&
      _starting == null &&
      _stopping == null &&
      _interrupting == null &&
      (_seekOperation == null || playingId != id) &&
      (_drag == null || playingId != id) &&
      !_removing &&
      (_playbackOperation == null || playingId != id);

  bool canSeek(int session) =>
      !_operations.closed &&
      !_closed &&
      !_suspended &&
      !recording &&
      !saving &&
      _starting == null &&
      _stopping == null &&
      _interrupting == null &&
      _playbackOperation == null &&
      !_removing &&
      session == _playbackSession &&
      playback.value?.canSeek == true;

  Future<void> copyDiagnostics() =>
      _platform.copyDiagnostics(diagnostics.copySnapshot());

  void _acceptPlaybackFrame(VoicePlaybackFrame frame) {
    if (frame.session != _playbackSession || playingId == null) return;
    if (frame.state != VoicePlaybackState.failed &&
        frame.seekRevision < _expectedSeekRevision) {
      return;
    }
    diagnostics.event(
      0,
      VoiceEvent.coordinatorFrame,
      session: frame.session,
      seekRevision: frame.seekRevision,
      reset: frame.state == VoicePlaybackState.completed
          ? VoiceReset.completed
          : null,
      positionMs: frame.position.inMilliseconds,
      durationMs: frame.duration?.inMilliseconds,
      playbackState: frame.state.index,
    );
    final wasPlaying = isPlaying;
    playback.value = frame;
    if (_seekAcknowledged case final ack?
        when frame.seekRevision == _expectedSeekRevision && !ack.isCompleted) {
      ack.complete(frame);
    }
    isPlaying = frame.isPlaying;
    if (frame.state == VoicePlaybackState.failed) {
      _playbackFailed(playingId);
    } else if (wasPlaying != isPlaying) {
      notifyListeners();
    }
  }

  void _clearPlayback() {
    _drag = null;
    _expectedSeekRevision = 0;
    final ack = _seekAcknowledged;
    if (ack != null && !ack.isCompleted) ack.complete(null);
    _pendingSeek = null;
    _playbackSession = null;
    playingId = null;
    isPlaying = false;
    playback.value = null;
  }

  void _playbackFailed(String? id) {
    _clearPlayback();
    retryId = id;
    error = 'A hangfelvétel nem érhető el.';
    failure = VoiceFailure.playback;
    unawaited(
      _interruptNow(VoiceOutcome.nativeError).catchError((Object _) {
        // The visible error remains retryable if native disposal fails.
      }),
    );
    notifyListeners();
  }

  static String _randomId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> startFor(VoiceOwner owner) {
    if (_operations.closed || _closed || _suspended || busy || recording) {
      return Future.value();
    }
    return _operations.run(() {
      final attempt = _Attempt(diagnostics.begin());
      _attempt = attempt;
      final operation = _begin(owner, attempt);
      _starting = operation;
      notifyListeners();
      return operation.whenComplete(() {
        _starting = null;
        if (identical(_attempt, attempt) && !attempt.confirmed) _attempt = null;
        notifyListeners();
      });
    });
  }

  Future<void> _begin(VoiceOwner owner, _Attempt attempt) async {
    error = null;
    failure = null;
    try {
      _clearPlayback();
      await _platform.stopPlayback();
      if (attempt.cancelled) return;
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
      await _store.createPendingFor(id, owner, DateTime.now().toUtc());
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
      recordingLevels.start(attempt.number);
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
        recordingLevels.clear();
        _timer?.cancel();
        _recordingClock.stop();
      }
      attempt.confirmed = false;
      await _endAttempt(attempt, false);
    }
  }

  Future<void> stop() {
    if (_operations.closed || _closed || _suspended) return Future.value();
    if (_stopping case final active?) return active;
    return _operations.run(() {
      final operation = _finish(VoiceOutcome.user);
      _stopping = operation;
      notifyListeners();
      return operation.whenComplete(() {
        _stopping = null;
        notifyListeners();
      });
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
    recordingLevels.clear();
    _timer?.cancel();
    _recordingClock.stop();
    saving = confirmed;
    notifyListeners();
    var failed = false;
    try {
      await _endAttempt(attempt, confirmed);
    } catch (_) {
      failed = true;
      error = 'A hang mentése nem sikerült. Próbáld újra.';
      failure = VoiceFailure.saving;
      if (_operations.closed) rethrow;
    } finally {
      saving = false;
      attempt.confirmed = false;
      if (!failed && identical(_attempt, attempt) && _starting == null) {
        _attempt = null;
      }
    }
  }

  Future<void> _endAttempt(_Attempt attempt, bool save) {
    if (!attempt.pending) return Future.value();
    if (attempt.closing case final closing?) return closing;
    return attempt.closing = _closeAttempt(attempt, save).catchError((
      Object error,
      StackTrace stack,
    ) {
      attempt.closing = null;
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<void> _closeAttempt(_Attempt attempt, bool save) async {
    final id = attempt.id!;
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
    }
    if (!save) {
      await _store.discard(id);
      diagnostics.event(attempt.number, VoiceEvent.dbDiscard);
      await _cleanup();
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

  Future<void> recover() {
    if (_operations.closed || _closed || _suspended || busy || recording) {
      return Future.value();
    }
    return _operations.run(_recover);
  }

  Future<void> _recover() async {
    saving = true;
    error = null;
    notifyListeners();
    try {
      _clearPlayback();
      await _platform.stopPlayback();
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

  Future<bool> renameFor(String id, VoiceOwner owner, String title) {
    if (_operations.closed || _closed || _suspended || busy || recording) {
      return Future.value(false);
    }
    saving = true;
    notifyListeners();
    return _operations.run(() async {
      try {
        await _store.renameFor(id, owner, title);
        return true;
      } finally {
        saving = false;
        notifyListeners();
      }
    });
  }

  Future<bool> removeFor(String id, VoiceOwner owner) {
    if (_operations.closed || _closed || _suspended || busy || recording) {
      return Future.value(false);
    }
    _removing = true;
    return _operations.run(() async {
      try {
        return await _removeMemo(id, owner);
      } finally {
        _removing = false;
      }
    });
  }

  Future<bool> _removeMemo(String id, VoiceOwner owner) async {
    try {
      if (playingId == id) {
        _clearPlayback();
        await _platform.stopPlayback();
      }
      final completed = await _store.removeFor(id, owner);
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
    if (!canPlay(id)) {
      return Future.value();
    }
    return _operations.run(() {
      final operation = _play(id);
      _playbackOperation = operation;
      notifyListeners();
      return operation.whenComplete(() {
        if (identical(_playbackOperation, operation)) {
          _playbackOperation = null;
          notifyListeners();
        }
      });
    });
  }

  Future<void> _play(String id) async {
    int? session = _playbackSession;
    try {
      if (playingId == id) {
        if (isPlaying) {
          await _platform.pausePlayback(session!);
          if (_playbackSession != session) return;
          isPlaying = false;
        } else {
          if (playback.value?.state == VoicePlaybackState.completed) {
            diagnostics.event(
              0,
              VoiceEvent.playbackSeek,
              session: session,
              reset: VoiceReset.restart,
            );
            await _seek(session!, Duration.zero);
          }
          if (_playbackSession != session) return;
          await _platform.resumePlayback(session!);
          if (_playbackSession != session) return;
        }
      } else {
        _clearPlayback();
        session = ++_nextPlaybackSession;
        diagnostics.event(
          0,
          VoiceEvent.playbackLoad,
          session: session,
          reset: VoiceReset.sourceChange,
        );
        _playbackSession = session;
        playingId = id;
        playback.value = VoicePlaybackFrame(
          session: session,
          position: Duration.zero,
          duration: null,
          state: VoicePlaybackState.loading,
        );
        await _platform.stopPlayback();
        if (_playbackSession != session) return;
        await _platform.play(id, session);
        if (_playbackSession != session) return;
      }
      error = null;
      failure = null;
    } catch (_) {
      if (session != null && _playbackSession != session) return;
      _playbackFailed(id);
    }
    notifyListeners();
  }

  Future<void> seek(Duration target, {required int session}) {
    final frame = playback.value;
    if (!canSeek(session) || frame == null) {
      return Future.value();
    }
    final duration = frame.duration!;
    final clamped = Duration(
      microseconds: target.inMicroseconds.clamp(0, duration.inMicroseconds),
    );
    _pendingSeek = (session: session, target: clamped);
    if (_seekOperation case final operation?) return operation;
    final operation = _operations.run(_drainSeeks);
    _seekOperation = operation;
    notifyListeners();
    return operation;
  }

  Future<void> _drainSeeks() async {
    try {
      while (_pendingSeek != null) {
        final request = _pendingSeek!;
        _pendingSeek = null;
        if (request.session == _playbackSession) {
          await _seek(request.session, request.target);
        }
      }
    } finally {
      _seekOperation = null;
      notifyListeners();
    }
  }

  Future<void> _seek(int session, Duration target) async {
    final id = playingId;
    final revision = ++_nextSeekRevision;
    _expectedSeekRevision = revision;
    final ack = _seekAcknowledged = Completer<VoicePlaybackFrame?>();
    diagnostics.event(
      0,
      VoiceEvent.playbackSeek,
      session: session,
      seekRevision: revision,
      positionMs: target.inMilliseconds,
      reset: target < (playback.value?.position ?? Duration.zero)
          ? VoiceReset.backwardSeek
          : null,
    );
    try {
      await _platform
          .seekPlayback(session, target, revision: revision)
          .timeout(const Duration(seconds: 3));
      if (_playbackSession != session) return;
      await ack.future.timeout(const Duration(seconds: 2));
    } catch (_) {
      if (_playbackSession != session) return;
      _playbackFailed(id);
    } finally {
      if (identical(_seekAcknowledged, ack)) _seekAcknowledged = null;
    }
  }

  VoiceSeekDrag? beginSeekDrag(int session) {
    final frame = playback.value;
    if (!canSeek(session) || frame == null || _drag != null) return null;
    final drag = _drag = VoiceSeekDrag._(
      session,
      frame.position,
      frame.isPlaying,
    );
    diagnostics.event(
      0,
      VoiceEvent.seekDragStart,
      session: session,
      seekRevision: frame.seekRevision,
      positionMs: drag.position.inMilliseconds,
      playbackState: frame.state.index,
      preview: true,
    );
    if (drag.wasPlaying) {
      drag._pause = _operations.run(() async {
        try {
          await _platform
              .pausePlayback(session)
              .timeout(const Duration(seconds: 3));
        } catch (_) {
          if (_playbackSession == session) _playbackFailed(playingId);
        }
      });
    }
    return drag;
  }

  /// Removed controls must not resume a source after navigation or teardown.
  void abandonSeekDrag(VoiceSeekDrag drag) {
    if (identical(_drag, drag)) _drag = null;
  }

  /// A null target cancels visual preview without committing a seek.
  Future<void> finishSeekDrag(VoiceSeekDrag drag, Duration? target) async {
    try {
      await drag._pause;
      if (!identical(_drag, drag) || !canSeek(drag.session)) return;
      diagnostics.event(
        0,
        target == null ? VoiceEvent.seekDragCancel : VoiceEvent.seekDragDrop,
        session: drag.session,
        seekRevision: _expectedSeekRevision,
        positionMs: (target ?? drag.position).inMilliseconds,
        preview: target != null,
      );
      if (target != null) await seek(target, session: drag.session);
      if (!identical(_drag, drag) || !canSeek(drag.session)) return;
      final frame = playback.value!;
      if (drag.wasPlaying && frame.position < frame.duration!) {
        try {
          await _platform
              .resumePlayback(drag.session)
              .timeout(const Duration(seconds: 3));
        } catch (_) {
          if (_playbackSession == drag.session) _playbackFailed(playingId);
        }
      }
    } finally {
      if (identical(_drag, drag)) _drag = null;
    }
  }

  /// Blocks new audio work while a destructive transaction is in progress.
  Future<void> suspendForDeletion() async {
    if (_closed || _operations.closed || _suspended) {
      throw StateError('Audio is unavailable');
    }
    _suspended = true;
    notifyListeners();
    try {
      await _interruptNow(VoiceOutcome.lifecycle);
      await _operations.drain();
    } catch (_) {
      _suspended = false;
      if (!_closed) notifyListeners();
      rethrow;
    }
  }

  /// Runs the durable file-deletion queue after commit, even if the UI closed.
  Future<void> resumeAfterDeletion() async {
    if (!_suspended) return;
    try {
      await _cleanup();
    } finally {
      _suspended = false;
      if (!_closed) notifyListeners();
    }
  }

  Future<void> interrupt([VoiceOutcome reason = VoiceOutcome.lifecycle]) {
    if (_closed || _operations.closed) return Future.value();
    return _interruptNow(reason);
  }

  Future<void> _interruptNow(VoiceOutcome reason) {
    if (_interrupting case final current?) return current;
    final operation = _doInterrupt(reason);
    _interrupting = operation;
    notifyListeners();
    return operation.whenComplete(() {
      if (identical(_interrupting, operation)) _interrupting = null;
      if (!_closed) notifyListeners();
    });
  }

  Future<void> _doInterrupt(VoiceOutcome reason) async {
    _recordingId = null;
    recordingLevels.clear();
    _timer?.cancel();
    _recordingClock.stop();
    _clearPlayback();
    await _platform.stopPlayback();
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
    await _seekOperation;
    _clearPlayback();
    notifyListeners();
  }

  Future<void> close() {
    if (_closeOperation case final current?) return current;
    return _closeOperation = _close().catchError((
      Object error,
      StackTrace stack,
    ) {
      _closeOperation = null;
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<void> _close() async {
    if (!_quiescent) {
      final draining = _operations.close();
      await _interruptNow(VoiceOutcome.lifecycle);
      await draining;
      _quiescent = true;
    }
    _closed = true;
    await _interrupt.cancel();
    await _frames.cancel();
    await _amplitudes?.cancel();
    await _platform.dispose();
    recordingLevels.dispose();
    elapsed.dispose();
    playback.dispose();
    super.dispose();
  }
}
