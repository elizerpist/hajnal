import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_whisper_ggml/flutter_whisper.dart' as whisper;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../domain/dictation_engine.dart';

abstract interface class ModelRecognizer {
  Future<String> recognize(Float32List samples);
  Future<void> cancel();
  Future<void> close();
}

abstract interface class ModelLoader {
  bool available(DictationEngine engine);
  Future<ModelRecognizer> load(
    DictationEngine engine,
    Map<String, String> paths,
  );
}

class ModelRuntime implements ModelLoader {
  @override
  bool available(DictationEngine engine) {
    try {
      switch (engine) {
        case DictationEngine.whisperBase:
        case DictationEngine.whisperSmall:
          whisper.FlutterWhisper.availableDevices;
        case DictationEngine.parakeetV3:
          sherpa.initBindings();
        case DictationEngine.system:
          return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ModelRecognizer> load(
    DictationEngine engine,
    Map<String, String> paths,
  ) async {
    switch (engine) {
      case DictationEngine.whisperBase:
      case DictationEngine.whisperSmall:
        final name = engine == DictationEngine.whisperBase
            ? 'ggml-base-q5_1.bin'
            : 'ggml-small-q5_1.bin';
        final path = paths[name];
        if (path == null) throw StateError('Whisper model missing');
        return _WhisperRecognizer(
          await whisper.FlutterWhisper.load(
            modelPath: path,
            config: const whisper.WhisperModelConfig(useGpu: false),
          ),
        );
      case DictationEngine.parakeetV3:
        String path(String name) =>
            paths[name] ?? (throw StateError('Parakeet model missing'));
        sherpa.initBindings();
        final config = sherpa.OfflineRecognizerConfig(
          model: sherpa.OfflineModelConfig(
            transducer: sherpa.OfflineTransducerModelConfig(
              encoder: path('encoder.int8.onnx'),
              decoder: path('decoder.int8.onnx'),
              joiner: path('joiner.int8.onnx'),
            ),
            tokens: path('tokens.txt'),
            numThreads: 2,
            debug: false,
            modelType: 'nemo_transducer',
          ),
        );
        return _ParakeetRecognizer(
          await sherpa.OfflineRecognizer.createAsync(config),
        );
      case DictationEngine.system:
        throw StateError('System recognition has its own audio source');
    }
  }
}

class _WhisperRecognizer implements ModelRecognizer {
  _WhisperRecognizer(this._model);
  final whisper.FlutterWhisper _model;

  @override
  Future<String> recognize(Float32List samples) async =>
      (await _model.transcribe(
        samples,
        config: const whisper.WhisperTranscribeConfig(
          language: 'hu',
          translate: false,
        ),
      )).text;

  @override
  Future<void> cancel() async => _model.cancel();

  @override
  Future<void> close() => _model.dispose();
}

class _ParakeetRecognizer implements ModelRecognizer {
  _ParakeetRecognizer(this._model);
  final sherpa.OfflineRecognizer _model;
  Future<String>? _decoding;
  bool _cancelled = false;

  @override
  Future<String> recognize(Float32List samples) async {
    if (_cancelled || _decoding != null) {
      throw StateError('Recognition unavailable');
    }
    final address = _model.ptr.address;
    final config = _model.config;
    final operation = Isolate.run(
      () => _decodeParakeet(address, config, samples),
    );
    _decoding = operation;
    try {
      final result = await operation;
      if (_cancelled) throw StateError('Recognition cancelled');
      return result;
    } finally {
      _decoding = null;
    }
  }

  @override
  // shortcut: the native Parakeet call finishes its current window; upgrade when sherpa exposes cancellation.
  Future<void> cancel() async {
    _cancelled = true;
  }

  @override
  Future<void> close() async {
    try {
      await _decoding;
    } catch (_) {}
    _model.free();
  }
}

String _decodeParakeet(
  int address,
  sherpa.OfflineRecognizerConfig config,
  Float32List samples,
) {
  sherpa.initBindings();
  final model = sherpa.OfflineRecognizer.fromPtr(
    ptr: Pointer.fromAddress(address),
    config: config,
  );
  final stream = model.createStream();
  try {
    stream.acceptWaveform(samples: samples, sampleRate: 16000);
    model.decode(stream);
    return model.getResult(stream).text;
  } finally {
    stream.free();
  }
}
