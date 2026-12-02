import 'dart:async';
import 'dart:io';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';
import '../application/voice_ports.dart';

class MobileVoicePlatform implements VoicePlatform {
  MobileVoicePlatform(this._root);
  final Directory _root;
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer(
    handleInterruptions: false,
    useProxyForRequestHeaders: false,
  );
  final _interruptions = StreamController<void>.broadcast();
  final _finished = StreamController<void>.broadcast();
  final _playbackFailures = StreamController<void>.broadcast();
  int _playGeneration = 0;
  bool _playing = false;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Future<void>? _initialized;
  bool _recording = false;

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
      await _recorder.ios?.manageAudioSession(false);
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
        if (event.begin) _interruptions.add(null);
      }),
    );
    _subscriptions.add(
      session.becomingNoisyEventStream.listen((_) => _interruptions.add(null)),
    );
    _subscriptions.add(
      _recorder.onStateChanged().listen(
        (state) {
          if (_recording && state != RecordState.record) {
            _interruptions.add(null);
          }
        },
        onError: (Object _) {
          if (_recording) _interruptions.add(null);
        },
      ),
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
  Future<void> start(String id) async {
    await _init();
    final session = await AudioSession.instance;
    if (!await session.setActive(true)) {
      throw StateError('Audio focus unavailable');
    }
    try {
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          numChannels: 1,
          audioInterruption: AudioInterruptionMode.pause,
        ),
        path: _file(id, false).path,
      );
      _recording = true;
    } catch (_) {
      try {
        await _recorder.stop();
      } catch (_) {
        // The recorder may not have started; keep any file for recovery.
      }
      await session.setActive(false);
      rethrow;
    }
  }

  @override
  Future<void> stopRecording() async {
    _recording = false;
    try {
      await _recorder.stop();
    } finally {
      final session = await AudioSession.instance;
      await session.setActive(false);
    }
  }

  @override
  Future<VoiceMedia?> inspect(String id, {required bool finalFile}) async {
    await _init();
    final file = _file(id, finalFile);
    if (!await file.exists()) return null;
    final bytes = await file.length();
    if (bytes == 0) return null;
    final duration = await _player.setFilePath(file.path);
    await _player.stop();
    if (duration == null || duration <= Duration.zero) {
      throw StateError('Recording is not readable');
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
  Stream<void> get interruptions => _interruptions.stream;
  @override
  Stream<void> get playbackFinished => _finished.stream;
  @override
  Stream<void> get playbackFailures => _playbackFailures.stream;
  @override
  Future<void> dispose() async {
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
