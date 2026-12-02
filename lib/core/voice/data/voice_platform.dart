import 'dart:async';
import 'dart:io';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';
import '../application/voice_ports.dart';
import '../application/voice_diagnostics.dart';
import '../application/voice_start_gate.dart';
import '../application/pcm_capture.dart';

class MobileVoicePlatform implements VoicePlatform, PcmCapture {
  MobileVoicePlatform(
    this._root, {
    VoiceDiagnostics? diagnostics,
    this.startTimeout = const Duration(seconds: 5),
  }) : diagnostics = diagnostics ?? VoiceDiagnostics();
  final Directory _root;
  final VoiceDiagnostics diagnostics;
  final Duration startTimeout;
  AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer(
    handleInterruptions: false,
    useProxyForRequestHeaders: false,
  );
  final _interruptions = StreamController<VoiceInterruption>.broadcast();
  final _finished = StreamController<void>.broadcast();
  final _playbackFailures = StreamController<void>.broadcast();
  int _playGeneration = 0;
  bool _playing = false;
  VoiceNativeError _safeError(Object error) => error is PlatformException
      ? switch (error.code) {
          'record' => VoiceNativeError.record,
          '-1' => VoiceNativeError.stateMinusOne,
          _ => VoiceNativeError.platformOther,
        }
      : VoiceNativeError.other;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Future<void>? _initialized;
  int? _activeAttempt;
  String? _activeId;
  StreamSubscription<RecordState>? _recordStates;
  StreamSubscription<List<int>>? _pcmSource;
  StreamController<List<int>>? _pcmRelay;
  VoiceStartGate? _startGate;
  bool _pcm = false;

  Future<void> initializeDiagnostics() async {
    if (!diagnostics.enabled) return;
    const sha = String.fromEnvironment(
      'HAJNAL_BUILD_SHA',
      defaultValue: 'local',
    );
    try {
      final metadata = await const MethodChannel(
        'hu.elizerpist.hajnal/voice_diagnostics',
      ).invokeMapMethod<String, dynamic>('metadata');
      String safe(String key) => (metadata?[key]?.toString() ?? 'unknown')
          .replaceAll(RegExp(r'[^a-zA-Z0-9 ._+\-]'), '_');
      diagnostics.buildInfo =
          'build=$sha app=${safe('version')} platform=${safe('platform')} model=${safe('model')} os=${safe('os')}';
    } catch (_) {
      diagnostics.buildInfo =
          'build=$sha app=unknown platform=unknown model=unknown os=unknown';
    }
  }

  static void _validate(String id) {
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) {
      throw ArgumentError('Invalid memo id');
    }
  }

  Directory get _stage => Directory(p.join(_root.path, 'voice_staging'));
  Directory get _final => Directory(p.join(_root.path, 'voice'));
  File _file(String id, bool ready) {
    _validate(id);
    return File(p.join((ready ? _final : _stage).path, '$id.m4a'));
  }

  Future<void> _init() async {
    final operation = _initialized ??= _setup();
    try {
      await operation;
    } catch (_) {
      if (identical(_initialized, operation)) _initialized = null;
      rethrow;
    }
  }

  Future<void> _setup() async {
    await _stage.create(recursive: true);
    await _final.create(recursive: true);
    if (Platform.isIOS) {
      await const MethodChannel(
        'hu.elizerpist.hajnal/voice_backup',
      ).invokeMethod<void>('excludeStaging');
    }
    final session = await AudioSession.instance;
    await session.configure(
      const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
        avAudioSessionCategoryOptions:
            AVAudioSessionCategoryOptions.defaultToSpeaker,
        avAudioSessionMode: AVAudioSessionMode.spokenAudio,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
        androidWillPauseWhenDucked: true,
      ),
    );
    _subscriptions.add(
      session.interruptionEventStream.listen((event) {
        if (event.begin) {
          _interruptions.add(
            VoiceInterruption(_activeAttempt ?? 0, VoiceOutcome.focus),
          );
        }
      }),
    );
    _subscriptions.add(
      session.becomingNoisyEventStream.listen((_) {
        _interruptions.add(
          VoiceInterruption(_activeAttempt ?? 0, VoiceOutcome.focus),
        );
      }),
    );
    _subscriptions.add(
      _player.playerStateStream.listen((state) {
        if (_playing && state.processingState == ProcessingState.completed) {
          _playing = false;
          _finished.add(null);
        }
      }),
    );
    _subscriptions.add(
      _player.errorStream.listen((_) {
        if (_playing) {
          _playing = false;
          _playbackFailures.add(null);
        }
      }),
    );
  }

  @override
  Future<bool> requestPermission() async {
    await _init();
    return _recorder.hasPermission();
  }

  @override
  Future<VoiceStartResult> start(String id, int attempt) async {
    _pcm = false;
    _activeAttempt = attempt;
    _activeId = id;
    final gate = _startGate = VoiceStartGate();
    await _init();
    if (_activeAttempt != attempt) return VoiceStartResult.cancelled;
    if (Platform.isIOS) await _recorder.ios?.manageAudioSession(false);
    if (_activeAttempt != attempt) return VoiceStartResult.cancelled;
    _listenForRecorderState(attempt, gate);
    final session = await AudioSession.instance;
    diagnostics.event(attempt, VoiceEvent.focusRequest);
    final active = await session.setActive(true);
    diagnostics.event(
      attempt,
      active ? VoiceEvent.focusGranted : VoiceEvent.focusDenied,
    );
    if (!active) return VoiceStartResult.focusDenied;
    if (_activeAttempt != attempt) {
      await session.setActive(false);
      return VoiceStartResult.cancelled;
    }
    diagnostics.event(attempt, VoiceEvent.engineStartCall);
    unawaited(
      _recorder
          .start(
            const RecordConfig(
              encoder: AudioEncoder.aacLc,
              bitRate: 64000,
              sampleRate: 44100,
              numChannels: 1,
              audioInterruption: AudioInterruptionMode.none,
            ),
            path: _file(id, false).path,
          )
          .then(
            (_) {
              if (_activeAttempt != attempt) return;
              diagnostics.event(attempt, VoiceEvent.engineStartAck);
              gate.acknowledge();
            },
            onError: (Object error) {
              if (_activeAttempt != attempt) return;
              diagnostics.event(
                attempt,
                VoiceEvent.engineStartError,
                nativeError: _safeError(error),
              );
              gate.nativeError();
            },
          ),
    );
    return gate.result(startTimeout).then((value) {
      if (gate.timedOut && _activeAttempt == attempt) {
        diagnostics.event(
          attempt,
          VoiceEvent.engineStartError,
          outcome: VoiceOutcome.timeout,
        );
      }
      return value;
    });
  }

  void _listenForRecorderState(int attempt, VoiceStartGate gate) {
    _recordStates = _recorder.onStateChanged().listen(
      (state) {
        if (_activeAttempt != attempt) return;
        final code = switch (state) {
          RecordState.record => VoiceEvent.engineRecord,
          RecordState.pause => VoiceEvent.enginePause,
          RecordState.stop => VoiceEvent.engineStop,
        };
        if (!_pcm) diagnostics.event(attempt, code);
        if (state == RecordState.record) {
          gate.nativeRecord();
        } else {
          gate.nativeStop();
          _interruptions.add(
            VoiceInterruption(
              attempt,
              state == RecordState.pause
                  ? VoiceOutcome.nativePause
                  : VoiceOutcome.nativeStop,
            ),
          );
        }
      },
      onError: (Object error) {
        if (_activeAttempt != attempt) return;
        if (_pcm) {
          diagnostics.dictationEvent(
            attempt,
            DictationEvent.error,
            error: DictationError.microphone,
          );
        } else {
          diagnostics.event(
            attempt,
            VoiceEvent.engineError,
            nativeError: _safeError(error),
          );
        }
        gate.nativeError();
        _interruptions.add(
          VoiceInterruption(attempt, VoiceOutcome.nativeError),
        );
      },
    );
  }

  @override
  Future<Stream<List<int>>> startPcm(int attempt) async {
    _pcm = true;
    _activeAttempt = attempt;
    _activeId = null;
    final gate = _startGate = VoiceStartGate();
    await _init();
    if (Platform.isIOS) await _recorder.ios?.manageAudioSession(false);
    if (_activeAttempt != attempt) throw StateError('Capture cancelled');
    _listenForRecorderState(attempt, gate);
    final session = await AudioSession.instance;
    if (!await session.setActive(true)) throw StateError('Audio focus denied');
    if (_activeAttempt != attempt) {
      await session.setActive(false);
      throw StateError('Capture cancelled');
    }
    Stream<List<int>>? stream;
    unawaited(
      _recorder
          .startStream(
            const RecordConfig(
              encoder: AudioEncoder.pcm16bits,
              sampleRate: 16000,
              numChannels: 1,
              audioInterruption: AudioInterruptionMode.none,
            ),
          )
          .then((value) {
            if (_activeAttempt != attempt) return;
            final relay = _pcmRelay = StreamController<List<int>>();
            _pcmSource = value.listen(
              relay.add,
              onError: relay.addError,
              onDone: () {
                if (identical(_pcmRelay, relay)) {
                  _pcmSource = null;
                  _pcmRelay = null;
                }
                unawaited(relay.close());
              },
            );
            stream = relay.stream;
            gate.acknowledge();
          }, onError: (Object _) => gate.nativeError()),
    );
    if (await gate.result(startTimeout) != VoiceStartResult.confirmed ||
        stream == null) {
      throw StateError('Native PCM capture did not start');
    }
    return stream!;
  }

  @override
  Future<void> stopPcm() async {
    await stopRecording();
  }

  @override
  Future<VoiceStopResult> stopRecording() async {
    final id = _activeId;
    _activeAttempt = null;
    _activeId = null;
    _startGate?.cancel();
    await _recordStates?.cancel();
    _recordStates = null;
    final recorder = _recorder;
    String? stoppedPath;
    try {
      stoppedPath = await recorder.stop();
    } finally {
      try {
        final session = await AudioSession.instance;
        await session.setActive(false);
      } finally {
        await recorder.dispose();
        _recorder = AudioRecorder();
      }
    }
    if (stoppedPath == null) return VoiceStopResult.missing;
    return id != null && stoppedPath == _file(id, false).path
        ? VoiceStopResult.expected
        : VoiceStopResult.unexpected;
  }

  @override
  Future<VoiceMedia?> inspect(
    String id, {
    required bool finalFile,
    int attempt = 0,
  }) async {
    await _init();
    final file = _file(id, finalFile);
    if (!await file.exists()) {
      diagnostics.event(
        attempt,
        VoiceEvent.mediaProbe,
        exists: false,
        outcome: VoiceOutcome.missing,
      );
      return null;
    }
    final bytes = await file.length();
    if (bytes == 0) {
      diagnostics.event(
        attempt,
        VoiceEvent.mediaProbe,
        exists: true,
        bytes: 0,
        outcome: VoiceOutcome.invalid,
      );
      return null;
    }
    Duration? duration;
    try {
      duration = await _player.setFilePath(file.path);
      await _player.stop();
      if (duration == null || duration <= Duration.zero) {
        diagnostics.event(
          attempt,
          VoiceEvent.mediaProbe,
          exists: true,
          bytes: bytes,
          durationMs: duration?.inMilliseconds,
          outcome: VoiceOutcome.invalid,
        );
        throw StateError('Recording is not readable');
      }
      final hasSamples = await const MethodChannel(
        'hu.elizerpist.hajnal/voice_diagnostics',
      ).invokeMethod<bool>('hasSamples', {'path': file.path});
      if (hasSamples != true) throw StateError('Recording contains no samples');
    } catch (_) {
      diagnostics.event(
        attempt,
        VoiceEvent.mediaProbe,
        exists: true,
        bytes: bytes,
        durationMs: duration?.inMilliseconds,
        outcome: VoiceOutcome.invalid,
      );
      rethrow;
    }
    return VoiceMedia(duration, bytes);
  }

  @override
  Future<void> promote(String id) async {
    await _init();
    final destination = _file(id, true);
    if (await destination.exists()) throw StateError('Memo already exists');
    await _file(id, false).rename(destination.path);
  }

  @override
  Future<List<String>> stagingIds() async {
    await _init();
    final ids = <String>[];
    await for (final entity in _stage.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (RegExp(r'^[0-9a-f]{32}\.m4a$').hasMatch(name)) {
        ids.add(name.substring(0, 32));
      }
    }
    return ids;
  }

  @override
  Future<void> removeStaging(String id) async {
    final file = _file(id, false);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<void> remove(String id) async {
    for (final file in [_file(id, false), _file(id, true)]) {
      if (await file.exists()) await file.delete();
    }
  }

  @override
  Future<void> play(String id) async {
    await _init();
    final file = _file(id, true);
    if (!await file.exists()) throw StateError('Memo missing');
    await _player.setFilePath(file.path);
    _playInBackground();
  }

  void _playInBackground() {
    final generation = ++_playGeneration;
    _playing = true;
    unawaited(
      _player.play().catchError((Object _) {
        if (generation == _playGeneration &&
            _playing &&
            !_playbackFailures.isClosed) {
          _playing = false;
          _playbackFailures.add(null);
        }
      }),
    );
  }

  @override
  Future<void> pausePlayback() {
    _playing = false;
    _playGeneration++;
    return _player.pause();
  }

  @override
  Future<void> resumePlayback() async {
    _playInBackground();
  }

  @override
  Future<void> stopPlayback() {
    _playing = false;
    _playGeneration++;
    return _player.stop();
  }

  @override
  Stream<Duration> get positions => _player.positionStream;
  @override
  Stream<VoiceInterruption> get interruptions => _interruptions.stream;
  @override
  Stream<void> get playbackFinished => _finished.stream;
  @override
  Stream<void> get playbackFailures => _playbackFailures.stream;
  @override
  Future<void> dispose() async {
    await _recordStates?.cancel();
    await _pcmSource?.cancel();
    if (_pcmRelay case final relay?) {
      if (!relay.isClosed) unawaited(relay.close());
    }
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _recorder.dispose();
    await _player.dispose();
    await _interruptions.close();
    await _finished.close();
    await _playbackFailures.close();
  }
}
