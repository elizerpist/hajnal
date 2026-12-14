import 'dart:async';
import 'dart:io';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';
import '../../diagnostics/diagnostic_clipboard.dart';
import '../application/voice_ports.dart';
import '../application/voice_diagnostics.dart';
import '../application/voice_start_gate.dart';

class MobileVoicePlatform implements VoicePlatform, VoiceAmplitudeSource {
  MobileVoicePlatform(
    this._root, {
    VoiceDiagnostics? diagnostics,
    this.startTimeout = const Duration(seconds: 5),
  }) : diagnostics = diagnostics ?? VoiceDiagnostics();
  final Directory _root;
  final VoiceDiagnostics diagnostics;
  final Duration startTimeout;
  AudioRecorder _recorder = AudioRecorder();
  AudioPlayer? _player;
  int? _playbackSession;
  int _loadGeneration = 0;
  int _seekRevision = 0;
  int? _seekingRevision;
  final _amplitudeFrames = StreamController<VoiceAmplitude>.broadcast();
  StreamSubscription<Amplitude>? _amplitudes;
  Future<void>? _playerStopping;
  final _retiredPlayers = <AudioPlayer>{};
  final List<StreamSubscription<dynamic>> _playerSubscriptions = [];
  final _interruptions = StreamController<VoiceInterruption>.broadcast();
  final _playbackFrames = StreamController<VoicePlaybackFrame>.broadcast();
  bool _recorderDisposed = false;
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
  String? _activeId, _stoppingId;
  bool _stopPending = false;
  StreamSubscription<RecordState>? _recordStates;
  VoiceStartGate? _startGate;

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

  @override
  Future<void> copyDiagnostics(String snapshot) => copyDiagnosticText(snapshot);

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
  }

  @override
  Future<bool> requestPermission() async {
    await _init();
    return _recorder.hasPermission();
  }

  @override
  Future<VoiceStartResult> start(String id, int attempt) async {
    _activeAttempt = attempt;
    _activeId = id;
    final gate = _startGate = VoiceStartGate();
    await _init();
    if (_activeAttempt != attempt) return VoiceStartResult.cancelled;
    if (Platform.isIOS) await _recorder.ios?.manageAudioSession(false);
    if (_activeAttempt != attempt) return VoiceStartResult.cancelled;
    _recordStates = _recorder.onStateChanged().listen(
      (state) {
        if (_activeAttempt != attempt) return;
        final code = switch (state) {
          RecordState.record => VoiceEvent.engineRecord,
          RecordState.pause => VoiceEvent.enginePause,
          RecordState.stop => VoiceEvent.engineStop,
        };
        diagnostics.event(attempt, code);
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
        diagnostics.event(
          attempt,
          VoiceEvent.engineError,
          nativeError: _safeError(error),
        );
        gate.nativeError();
        _interruptions.add(
          VoiceInterruption(attempt, VoiceOutcome.nativeError),
        );
      },
    );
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
    gate.track(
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
      if (value == VoiceStartResult.confirmed && _activeAttempt == attempt) {
        _amplitudes = _recorder
            .onAmplitudeChanged(const Duration(milliseconds: 80))
            .listen(
              (sample) {
                if (_activeAttempt == attempt &&
                    !_stopPending &&
                    sample.current.isFinite) {
                  _amplitudeFrames.add(VoiceAmplitude(attempt, sample.current));
                }
              },
              onError: (Object _) {
                /* Amplitude is optional; recording remains valid. */
              },
            );
      }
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

  @override
  Future<VoiceStopResult> stopRecording() async {
    final id = _activeId ?? _stoppingId;
    _stoppingId = id;
    _stopPending = true;
    _activeAttempt = null;
    _activeId = null;
    _startGate?.cancel();
    await _amplitudes?.cancel();
    _amplitudes = null;
    await _recordStates?.cancel();
    _recordStates = null;
    await _startGate?.settled();
    final recorder = _recorder;
    String? stoppedPath;
    try {
      stoppedPath = await recorder.stop();
    } finally {
      final session = await AudioSession.instance;
      await session.setActive(false);
      await recorder.dispose();
      _recorder = AudioRecorder();
      _stopPending = false;
      _stoppingId = null;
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
    // Probing a recording must never reset the active playback source.
    final probe = AudioPlayer(
      handleInterruptions: false,
      handleAudioSessionActivation: false,
      useProxyForRequestHeaders: false,
    );
    try {
      duration = await probe.setFilePath(file.path);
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
    } finally {
      await probe.dispose();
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
  Future<void> play(String id, int session) async {
    final request = ++_loadGeneration;
    await _init();
    if (request != _loadGeneration) return;
    await _stopPlayer();
    if (request != _loadGeneration) return;
    final file = _file(id, true);
    if (!await file.exists()) throw StateError('Memo missing');
    if (request != _loadGeneration) return;
    // Each callback closes over one player/source, never a mutable current ID.
    final player = _player = AudioPlayer(
      handleInterruptions: false,
      useProxyForRequestHeaders: false,
    );
    _playbackSession = session;
    _seekRevision = 0;
    _seekingRevision = null;
    diagnostics.event(0, VoiceEvent.playbackLoad, session: session);
    _playerSubscriptions.addAll([
      player.positionStream.listen((_) => _emitPlayer(player, session)),
      player.durationStream.listen((_) => _emitPlayer(player, session)),
      player.playerStateStream.listen((_) => _emitPlayer(player, session)),
      player.errorStream.listen(
        (_) => _emitPlayer(player, session, failed: true),
      ),
    ]);
    await player.setFilePath(file.path);
    if (request != _loadGeneration ||
        !identical(_player, player) ||
        _playbackSession != session) {
      return;
    }
    _emitPlayer(player, session);
    _playInBackground(player, session);
  }

  void _emitPlayer(AudioPlayer player, int session, {bool failed = false}) {
    if (!identical(_player, player) ||
        _playbackSession != session ||
        _playbackFrames.isClosed) {
      return;
    }
    final state = failed
        ? VoicePlaybackState.failed
        : switch (player.processingState) {
            ProcessingState.idle ||
            ProcessingState.loading => VoicePlaybackState.loading,
            ProcessingState.completed => VoicePlaybackState.completed,
            _ =>
              player.playing
                  ? VoicePlaybackState.playing
                  : VoicePlaybackState.paused,
          };
    final frame = VoicePlaybackFrame(
      session: session,
      seekRevision: _seekRevision,
      position: player.position,
      duration: player.duration,
      state: state,
    );
    diagnostics.event(
      0,
      VoiceEvent.playerFrame,
      session: session,
      seekRevision: _seekRevision,
      positionMs: frame.position.inMilliseconds,
      durationMs: frame.duration?.inMilliseconds,
      playbackState: state.index,
    );
    // Keep raw events in trace, but do not publish pre-ACK seek positions.
    if (_seekingRevision == null || failed) _playbackFrames.add(frame);
  }

  void _playInBackground(AudioPlayer player, int session) {
    unawaited(
      player.play().catchError(
        (Object _) => _emitPlayer(player, session, failed: true),
      ),
    );
  }

  @override
  Future<void> pausePlayback(int session) async {
    final player = _player;
    if (player == null || _playbackSession != session) return;
    diagnostics.event(
      0,
      VoiceEvent.playbackPause,
      session: session,
      seekRevision: _seekRevision,
    );
    await player.pause();
    diagnostics.event(
      0,
      VoiceEvent.playbackAck,
      session: session,
      seekRevision: _seekRevision,
    );
    _emitPlayer(player, session);
  }

  @override
  Future<void> resumePlayback(int session) async {
    final player = _player;
    if (player == null || _playbackSession != session) return;
    diagnostics.event(
      0,
      VoiceEvent.playbackResume,
      session: session,
      seekRevision: _seekRevision,
    );
    _playInBackground(player, session);
  }

  @override
  Future<void> seekPlayback(
    int session,
    Duration position, {
    int revision = 0,
  }) async {
    final player = _player;
    if (player == null || _playbackSession != session) return;
    final duration = player.duration;
    if (duration == null || duration <= Duration.zero) return;
    if (player.processingState == ProcessingState.completed) {
      await player.pause();
    }
    if (!identical(_player, player) || _playbackSession != session) return;
    final target = Duration(
      microseconds: position.inMicroseconds.clamp(0, duration.inMicroseconds),
    );
    diagnostics.event(
      0,
      VoiceEvent.playbackSeek,
      session: session,
      seekRevision: revision,
      positionMs: target.inMilliseconds,
      durationMs: duration.inMilliseconds,
    );
    _seekingRevision = revision;
    try {
      await player.seek(target);
      if (!identical(_player, player) || _playbackSession != session) return;
      _seekRevision = revision;
      _seekingRevision = null;
      diagnostics.event(
        0,
        VoiceEvent.playbackAck,
        session: session,
        seekRevision: revision,
        positionMs: player.position.inMilliseconds,
        durationMs: player.duration?.inMilliseconds,
      );
      _emitPlayer(player, session);
    } finally {
      if (identical(_player, player) && _seekingRevision == revision) {
        _seekingRevision = null;
      }
    }
  }

  @override
  Future<void> stopPlayback() {
    _loadGeneration++;
    return _stopPlayer();
  }

  Future<void> _stopPlayer() {
    if (_playerStopping case final stopping?) return stopping;
    final operation = _disposePlayer();
    _playerStopping = operation;
    return operation.whenComplete(() {
      if (identical(_playerStopping, operation)) _playerStopping = null;
    });
  }

  Future<void> _disposePlayer() async {
    final player = _player;
    if (player != null) _retiredPlayers.add(player);
    final subscriptions = List.of(_playerSubscriptions);
    _playerSubscriptions.clear();
    final session = _playbackSession;
    _player = null;
    _playbackSession = null;
    if (session != null) {
      diagnostics.event(0, VoiceEvent.playbackStop, session: session);
    }
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    for (final retired in List.of(_retiredPlayers)) {
      await retired.dispose();
      _retiredPlayers.remove(retired);
    }
  }

  @override
  Stream<VoiceAmplitude> get amplitudes => _amplitudeFrames.stream;
  @override
  Stream<VoicePlaybackFrame> get playbackFrames => _playbackFrames.stream;
  @override
  Stream<VoiceInterruption> get interruptions => _interruptions.stream;
  @override
  Future<void> dispose() async {
    _activeAttempt = null;
    _startGate?.cancel();
    if (_stopPending) {
      await stopRecording();
    } else {
      await _startGate?.settled();
    }
    await _amplitudes?.cancel();
    await _recordStates?.cancel();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    if (!_recorderDisposed) {
      await _recorder.dispose();
      _recorderDisposed = true;
    }
    await stopPlayback();
    await _interruptions.close();
    await _playbackFrames.close();
    await _amplitudeFrames.close();
  }
}
