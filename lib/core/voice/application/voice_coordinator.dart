import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'voice_ports.dart';

enum VoiceFailure { start, saving, playback, deletion }

class VoiceCoordinator extends ChangeNotifier {
  VoiceCoordinator(this._store, this._platform, {String Function()? newId})
    : _newId = newId ?? _randomId {
    _interrupt = _platform.interruptions.listen((_) {
      unawaited(interrupt());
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
  late final StreamSubscription<void> _interrupt, _finished, _playbackFailure;
  late final StreamSubscription<Duration> _position;
  final elapsed = ValueNotifier<Duration>(Duration.zero);
  final position = ValueNotifier<Duration>(Duration.zero);
  String? _recordingId;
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
    if (busy || recording) return Future.value();
    final operation = _begin(reflectionId);
    _starting = operation;
    notifyListeners();
    return operation.whenComplete(() {
      _starting = null;
      notifyListeners();
    });
  }

  Future<void> _begin(int reflectionId) async {
    error = null;
    failure = null;
    try {
      await _platform.stopPlayback();
      playingId = null;
      isPlaying = false;
      if (!await _platform.requestPermission()) {
        error =
            'A mikrofon engedélye szükséges. A beállításokban kapcsolhatod be.';
        failure = VoiceFailure.start;
        return;
      }
      final id = _newId();
      await _store.createPending(id, reflectionId, DateTime.now().toUtc());
      await _platform.start(id);
      _recordingId = id;
      _recordingClock
        ..reset()
        ..start();
      elapsed.value = Duration.zero;
      _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
        elapsed.value = _recordingClock.elapsed;
      });
    } catch (_) {
      error = 'A felvétel nem indítható. Próbáld újra.';
      failure = VoiceFailure.start;
    }
  }

  Future<void> stop() {
    if (_stopping case final active?) return active;
    final operation = _finish();
    _stopping = operation;
    notifyListeners();
    return operation.whenComplete(() {
      _stopping = null;
      notifyListeners();
    });
  }

  Future<void> _finish() async {
    await _starting;
    final id = _recordingId;
    if (id == null) return;
    _recordingId = null;
    _timer?.cancel();
    _recordingClock.stop();
    saving = true;
    notifyListeners();
    try {
      await _platform.stopRecording();
      final saved = await _finishPending(id);
      error = saved
          ? null
          : 'A felvétel üres vagy nem játszható le. Készíts újat.';
      failure = saved ? null : VoiceFailure.start;
    } catch (_) {
      error = 'A hang mentése nem sikerült. Próbáld újra.';
      failure = VoiceFailure.saving;
    } finally {
      saving = false;
    }
  }

  Future<bool> _finishPending(String id) async {
    var media = await _platform.inspect(id, finalFile: true);
    if (media == null) {
      media = await _platform.inspect(id, finalFile: false);
      if (media == null) {
        await _store.discard(id);
        return false;
      }
      await _platform.promote(id);
    }
    if (!await _store.markReady(id, media)) {
      await _store.discard(id);
      return false;
    }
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

  Future<void> interrupt() {
    if (_closed) return Future.value();
    if (_interrupting case final current?) return current;
    final operation = _doInterrupt();
    _interrupting = operation;
    return operation.whenComplete(() => _interrupting = null);
  }

  Future<void> _doInterrupt() async {
    await _playbackOperation;
    await stop();
    await _platform.stopPlayback();
    playingId = null;
    isPlaying = false;
    notifyListeners();
  }

  Future<void> close() async {
    await interrupt();
    _closed = true;
    await _interrupt.cancel();
    await _finished.cancel();
    await _playbackFailure.cancel();
    await _position.cancel();
    await _platform.dispose();
    elapsed.dispose();
    position.dispose();
    super.dispose();
  }
}
