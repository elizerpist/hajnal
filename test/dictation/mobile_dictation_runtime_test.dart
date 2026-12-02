import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/dictation/application/dictation_ports.dart';
import 'package:hajnal/core/dictation/data/dictation_platform.dart';
import 'package:hajnal/core/dictation/data/mobile_dictation_runtime.dart';
import 'package:hajnal/core/dictation/data/model_runtime.dart';
import 'package:hajnal/core/dictation/domain/dictation_engine.dart';
import 'package:hajnal/core/voice/application/pcm_capture.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';

class Capture implements PcmCapture {
  final data = StreamController<List<int>>.broadcast();
  int starts = 0, stops = 0;
  @override
  Stream<VoiceInterruption> get interruptions => const Stream.empty();
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<Stream<List<int>>> startPcm(int attempt) async {
    starts++;
    return data.stream;
  }

  @override
  Future<void> stopPcm() async {
    stops++;
    await data.close();
  }
}

class GatedCapture extends Capture {
  final gate = Completer<void>();
  @override
  Future<void> stopPcm() async {
    await gate.future;
    await super.stopPcm();
  }
}

class Models implements ModelResolver {
  final gate = Completer<void>();
  @override
  Future<bool> available(DictationEngine engine) async => true;
  @override
  Future<Map<String, String>> prepare(
    DictationEngine engine,
    int attempt,
    DictationCancellation cancellation,
  ) async {
    await gate.future;
    return {'model': 'private'};
  }
}

class Recognizer implements ModelRecognizer {
  Float32List? samples;
  int closes = 0, cancels = 0;
  @override
  Future<String> recognize(Float32List value) async {
    samples = value;
    return 'Magyar mondat';
  }

  @override
  Future<void> cancel() async {
    cancels++;
  }

  @override
  Future<void> close() async {
    closes++;
  }
}

class BlockingRecognizer extends Recognizer {
  final started = Completer<void>();
  final result = Completer<String>();

  @override
  Future<String> recognize(Float32List value) {
    started.complete();
    return result.future;
  }
}

class Loader implements ModelLoader {
  Loader([Recognizer? model]) : model = model ?? Recognizer();
  final Recognizer model;
  @override
  bool available(DictationEngine engine) => true;
  @override
  Future<ModelRecognizer> load(
    DictationEngine engine,
    Map<String, String> paths,
  ) async => model;
}

class Speech implements SystemSpeech {
  @override
  Stream<VoiceInterruption> get interruptions => const Stream.empty();
  @override
  Future<DictationAvailability> availability() async =>
      DictationAvailability.unavailable;
  @override
  Future<DictationSession> begin(int id, DictationCancellation cancellation) =>
      throw UnimplementedError();
  @override
  Future<void> close() async {}
}

void main() {
  test('cancellation discards an in-flight recognition result', () async {
    final capture = Capture();
    final model = BlockingRecognizer();
    final runtime = MobileDictationRuntime(
      capture,
      Models()..gate.complete(),
      Loader(model),
      Speech(),
      VoiceDiagnostics(),
    );
    final session = await runtime.begin(
      DictationEngine.parakeetV3,
      1,
      DictationCancellation(),
    );
    capture.data.add(Uint8List(16000 * 30 * 2));
    await model.started.future.timeout(const Duration(seconds: 10));
    final cancelled = session.cancel();
    await Future<void>.delayed(Duration.zero);
    final closedCapture = capture.stops == 1;
    final sentCancel = model.cancels == 1;
    model.result.complete('Ezt nem szabad beszúrni');
    await cancelled;
    await expectLater(session.finish(), throwsStateError);
    await runtime.close();
    expect(closedCapture, isTrue);
    expect(sentCancel, isTrue);
  });

  test(
    'cancellation reaches the recognizer while native capture is closing',
    () async {
      final capture = GatedCapture();
      final loader = Loader();
      final runtime = MobileDictationRuntime(
        capture,
        Models()..gate.complete(),
        loader,
        Speech(),
        VoiceDiagnostics(),
      );
      final session = await runtime.begin(
        DictationEngine.whisperBase,
        1,
        DictationCancellation(),
      );
      final cancelled = session.cancel();
      await Future<void>.delayed(Duration.zero);
      final cancellationCount = loader.model.cancels;
      capture.gate.complete();
      await cancelled;
      await runtime.close();
      expect(cancellationCount, 1);
    },
  );

  test('built-in recognition records PCM without saving audio', () async {
    final capture = Capture();
    final models = Models()..gate.complete();
    final loader = Loader();
    final runtime = MobileDictationRuntime(
      capture,
      models,
      loader,
      Speech(),
      VoiceDiagnostics(enabled: true),
    );
    final session = await runtime.begin(
      DictationEngine.whisperBase,
      1,
      DictationCancellation(),
    );
    capture.data.add([0, 0, 255, 127]);
    await Future<void>.delayed(Duration.zero);
    expect(await session.finish(), 'Magyar mondat');
    expect(loader.model.samples, [0, closeTo(32767 / 32768, 0.00001)]);
    expect(capture.starts, 1);
    expect(capture.stops, 1);
    expect(loader.model.closes, 1);
    await runtime.close();
    await capture.data.close();
  });

  test(
    'cancellation while preparing a model never starts microphone',
    () async {
      final capture = Capture();
      final models = Models();
      final runtime = MobileDictationRuntime(
        capture,
        models,
        Loader(),
        Speech(),
        VoiceDiagnostics(),
      );
      final cancellation = DictationCancellation();
      final starting = runtime.begin(
        DictationEngine.whisperSmall,
        2,
        cancellation,
      );
      await Future<void>.delayed(Duration.zero);
      cancellation.cancel();
      models.gate.complete();
      await expectLater(starting, throwsStateError);
      expect(capture.starts, 0);
      await runtime.close();
      await capture.data.close();
    },
  );
}
