import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../../voice/application/pcm_capture.dart';
import '../../voice/application/voice_diagnostics.dart';
import '../../voice/application/voice_ports.dart';
import '../application/dictation_ports.dart';
import '../domain/dictation_engine.dart';
import 'dictation_platform.dart';
import 'model_runtime.dart';
import 'pcm_window_worker.dart';

class MobileDictationRuntime implements DictationRuntime {
  MobileDictationRuntime(
    this._capture,
    this._resolver,
    this._models,
    this._system,
    this._diagnostics,
  ) {
    _captureInterruptions = _capture.interruptions.listen(_interruptions.add);
    _systemInterruptions = _system.interruptions.listen(_interruptions.add);
  }

  final PcmCapture _capture;
  final ModelResolver _resolver;
  final ModelLoader _models;
  final SystemSpeech _system;
  final VoiceDiagnostics _diagnostics;
  final _interruptions = StreamController<VoiceInterruption>.broadcast();
  late final StreamSubscription<VoiceInterruption> _captureInterruptions,
      _systemInterruptions;

  @override
  Stream<VoiceInterruption> get interruptions => _interruptions.stream;

  @override
  Future<DictationAvailability> availability(DictationEngine engine) async {
    try {
      if (engine == DictationEngine.system) return await _system.availability();
      return await _resolver.available(engine) && _models.available(engine)
          ? DictationAvailability.available
          : DictationAvailability.unavailable;
    } catch (_) {
      return DictationAvailability.unknown;
    }
  }

  void _check(DictationCancellation cancellation) {
    if (cancellation.isCancelled) throw StateError('Dictation cancelled');
  }

  @override
  Future<DictationSession> begin(
    DictationEngine engine,
    int attempt,
    DictationCancellation cancellation,
  ) async {
    final status = await availability(engine);
    if (status != DictationAvailability.available) {
      throw DictationUnavailable(status);
    }
    _check(cancellation);
    bool permitted;
    try {
      permitted = await _capture.requestPermission();
    } catch (_) {
      throw const DictationException(DictationError.permission);
    }
    _diagnostics.dictationEvent(
      attempt,
      DictationEvent.permission,
      outcome: permitted ? VoiceOutcome.readable : VoiceOutcome.missing,
    );
    if (!permitted) throw const DictationException(DictationError.permission);
    _check(cancellation);
    if (engine == DictationEngine.system) {
      try {
        return await _system.begin(attempt, cancellation);
      } on PlatformException catch (error) {
        throw DictationException(
          error.code == 'permission'
              ? DictationError.permission
              : DictationError.microphone,
        );
      }
    }

    final prepareClock = Stopwatch()..start();
    Map<String, String> paths;
    try {
      paths = await _resolver.prepare(engine, attempt, cancellation);
    } catch (_) {
      throw const DictationException(DictationError.model);
    }
    _diagnostics.dictationEvent(
      attempt,
      DictationEvent.modelCheck,
      durationMs: prepareClock.elapsedMilliseconds,
      outcome: VoiceOutcome.readable,
    );
    _check(cancellation);
    final loadClock = Stopwatch()..start();
    ModelRecognizer model;
    try {
      model = await _models.load(engine, paths);
    } catch (_) {
      throw const DictationException(DictationError.model);
    }
    _diagnostics.dictationEvent(
      attempt,
      DictationEvent.modelLoad,
      durationMs: loadClock.elapsedMilliseconds,
      outcome: VoiceOutcome.readable,
    );
    if (cancellation.isCancelled) {
      await model.close();
      _check(cancellation);
    }
    PcmWindowWorker? worker;
    _PcmSession? created;
    var startingCapture = false;
    var captureInvoked = false;
    Future<void>? cancellationStop;
    unawaited(
      cancellation.whenCancelled.then((_) {
        if (startingCapture) {
          final operation = _capture.stopPcm();
          cancellationStop = operation;
          unawaited(operation.then<void>((_) {}, onError: (Object _) {}));
        }
      }),
    );
    try {
      worker = await PcmWindowWorker.start(
        (samples) => created?._enqueue(samples),
      );
      _check(cancellation);
      startingCapture = true;
      captureInvoked = true;
      final stream = await _capture.startPcm(attempt);
      startingCapture = false;
      _check(cancellation);
      created = _PcmSession(
        attempt,
        stream,
        _capture,
        model,
        worker,
        _diagnostics,
        _interruptions,
        cancellation,
      );
      return created;
    } catch (error) {
      startingCapture = false;
      worker?.cancel();
      try {
        await cancellationStop;
      } catch (_) {}
      var microphoneClosed = !captureInvoked;
      if (captureInvoked) {
        try {
          await _capture.stopPcm();
          microphoneClosed = true;
        } catch (_) {}
      }
      try {
        await model.close();
      } catch (_) {}
      if (!microphoneClosed) throw const DictationMicrophoneHeld();
      if (cancellation.isCancelled) throw StateError('Dictation cancelled');
      throw const DictationException(DictationError.microphone);
    }
  }

  Future<void> close() async {
    await _captureInterruptions.cancel();
    await _systemInterruptions.cancel();
    await _system.close();
    await _interruptions.close();
  }
}

class _PcmSession implements DictationSession {
  _PcmSession(
    this._attempt,
    Stream<List<int>> stream,
    this._capture,
    this._model,
    this._worker,
    this._diagnostics,
    this._interruptions,
    DictationCancellation cancellation,
  ) {
    _subscription = stream.listen(
      _worker.add,
      onError: (Object error) {
        _failure = error;
        _interrupted();
      },
      onDone: () {
        if (!_streamDone.isCompleted) _streamDone.complete();
        if (_stopping == null && !_cancelled) {
          _failure = StateError('PCM stream stopped');
          _interrupted();
        }
      },
    );
    unawaited(
      cancellation.whenCancelled.then((_) async {
        try {
          await cancel();
        } catch (_) {}
      }),
    );
  }

  final int _attempt;
  final PcmCapture _capture;
  final ModelRecognizer _model;
  final PcmWindowWorker _worker;
  final VoiceDiagnostics _diagnostics;
  final StreamController<VoiceInterruption> _interruptions;
  final _streamDone = Completer<void>();
  final _text = <String>[];
  late final StreamSubscription<List<int>> _subscription;
  Future<void> _work = Future.value();
  Future<void>? _stopping, _releasing, _cancelling;
  Object? _failure;
  int _pending = 0;
  bool _cancelled = false;

  void _interrupted() {
    if (!_cancelled) {
      _interruptions.add(VoiceInterruption(_attempt, VoiceOutcome.nativeError));
    }
  }

  void _enqueue(Float32List samples) {
    if (samples.isEmpty || _cancelled || _failure != null) return;
    if (_pending >= 8) {
      _failure = StateError('Recognizer cannot keep up with audio');
      _interrupted();
      return;
    }
    _pending++;
    _work = _work.then((_) async {
      try {
        if (_cancelled || _failure != null) return;
        final clock = Stopwatch()..start();
        final text = await _model.recognize(samples);
        _diagnostics.dictationEvent(
          _attempt,
          DictationEvent.recognition,
          samples: samples.length,
          durationMs: clock.elapsedMilliseconds,
        );
        if (!_cancelled && text.trim().isNotEmpty) _text.add(text.trim());
      } catch (error) {
        if (!_cancelled) {
          _failure = error;
          _diagnostics.dictationEvent(
            _attempt,
            DictationEvent.error,
            error: DictationError.recognition,
          );
          _interrupted();
        }
      } finally {
        _pending--;
      }
    });
  }

  Future<void> _stop() => _stopping ??= () async {
    try {
      await _capture.stopPcm();
      await _streamDone.future.timeout(const Duration(seconds: 5));
    } finally {
      await _subscription.cancel();
    }
  }();

  Future<void> _release() => _releasing ??= () async {
    await _work;
    await _model.close();
  }();

  @override
  Future<String> finish() async {
    try {
      await _stop();
      if (!_cancelled) await _worker.finish();
      await _work;
      if (_cancelled || _failure != null) {
        throw StateError('Recognition failed or cancelled');
      }
      return _text.join(' ');
    } finally {
      await _release();
    }
  }

  @override
  Future<void> cancel() => _cancelling ??= () async {
    _cancelled = true;
    _worker.cancel();
    final modelCancellation = Future<void>.sync(
      _model.cancel,
    ).catchError((Object _) {});
    try {
      await _stop();
    } finally {
      try {
        await modelCancellation;
      } catch (_) {}
      await _release();
    }
  }();
}
