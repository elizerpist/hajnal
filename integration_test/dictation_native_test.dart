import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hajnal/core/diagnostics/presentation/diagnostic_host.dart';
import 'package:hajnal/core/dictation/application/dictation_coordinator.dart';
import 'package:hajnal/core/dictation/application/dictation_ports.dart';
import 'package:hajnal/core/dictation/application/dictation_settings_store.dart';
import 'package:hajnal/core/dictation/data/dictation_platform.dart';
import 'package:hajnal/core/dictation/data/mobile_dictation_runtime.dart';
import 'package:hajnal/core/dictation/data/model_runtime.dart';
import 'package:hajnal/core/dictation/domain/dictation_engine.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/microphone_lease.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';
import 'package:hajnal/core/voice/data/voice_platform.dart';
import 'package:hajnal/features/dictation/presentation/dictation_page.dart';

class _Settings implements DictationSettingsStore {
  DictationEngine value = DictationEngine.whisperBase;
  @override
  Future<DictationEngine> load() async => value;
  @override
  Future<void> save(DictationEngine engine) async => value = engine;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('offline Android engines process a public Hungarian sample', (
    tester,
  ) async {
    final directory = await tester.runAsync(getApplicationSupportDirectory);
    final root = directory!;
    Future<void> handshake(String name) => tester
        .runAsync(() async {
          await File(
            '${root.path}/dictation-$name-ready',
          ).writeAsString('ready', flush: true);
          final copied = File('${root.path}/dictation-$name-copied');
          final deadline = DateTime.now().add(const Duration(minutes: 2));
          while (!await copied.exists() && DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          if (!await copied.exists()) {
            throw StateError('Fixture or screenshot not collected');
          }
        })
        .then((_) {});

    await handshake('sample');
    final bytes = await tester.runAsync(
      () => File('${root.path}/dictation-hu.wav').readAsBytes(),
    );
    final samples = _readPcm16(bytes!);
    expect(samples.length, greaterThan(16000));
    final diagnostics = VoiceDiagnostics(enabled: true);
    final voice = MobileVoicePlatform(
      Directory('${root.path}/dictation-test'),
      diagnostics: diagnostics,
    );
    final resolver = NativeModelResolver();
    final models = ModelRuntime();
    final system = NativeSystemSpeech();
    final runtime = MobileDictationRuntime(
      voice,
      resolver,
      models,
      system,
      diagnostics,
    );
    final coordinator = DictationCoordinator(
      _Settings(),
      runtime,
      MicrophoneLease(),
      diagnostics: diagnostics,
    );
    try {
      await tester.runAsync(() async {
        expect(await voice.requestPermission(), isTrue);
        final stream = await voice.startPcm(9000);
        var byteCount = 0;
        final done = Completer<void>();
        final subscription = stream.listen(
          (data) => byteCount += data.length,
          onDone: () => done.complete(),
        );
        await Future<void>.delayed(const Duration(seconds: 2));
        await voice.stopPcm();
        await done.future.timeout(const Duration(seconds: 5));
        await subscription.cancel();
        expect(byteCount, greaterThan(0));
        for (final engine in [
          DictationEngine.whisperBase,
          DictationEngine.whisperSmall,
          DictationEngine.parakeetV3,
        ]) {
          expect(await resolver.available(engine), isTrue);
          expect(models.available(engine), isTrue);
          final paths = await resolver.prepare(
            engine,
            engine.index + 1,
            DictationCancellation(),
          );
          final memoryBefore = ProcessInfo.currentRss;
          final load = Stopwatch()..start();
          final model = await models.load(engine, paths);
          load.stop();
          final memoryAfter = ProcessInfo.currentRss;
          final recognize = Stopwatch()..start();
          final text = await model.recognize(samples);
          recognize.stop();
          await model.close();
          final lower = text.toLowerCase();
          expect(
            lower.contains('erdő') || lower.contains('patak'),
            isTrue,
            reason: '${engine.id} did not recognize the Hungarian fixture',
          );
          debugPrint(
            'DICTATION_MEASURE engine=${engine.id} load_ms=${load.elapsedMilliseconds} '
            'recognition_ms=${recognize.elapsedMilliseconds} rss_before=$memoryBefore rss_loaded=$memoryAfter result_length=${text.length}',
          );
        }
        debugPrint(
          'DICTATION_SYSTEM_ANDROID availability=${(await system.availability()).name}',
        );
        await coordinator.load();
      });
      final voiceAttempt = diagnostics.begin();
      diagnostics.event(voiceAttempt, VoiceEvent.engineStop);
      final attempt = diagnostics.beginDictation(
        DictationEngineTag.whisperBase,
      );
      diagnostics.dictationEvent(
        attempt,
        DictationEvent.result,
        resultLength: 12,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          builder: (context, child) => DiagnosticHost(
            diagnostics: diagnostics,
            copySnapshot: (snapshot) =>
                Clipboard.setData(ClipboardData(text: snapshot)),
            child: child!,
          ),
          home: DictationPage(coordinator: coordinator),
        ),
      );
      await tester.pumpAndSettle();
      await handshake('selector');
      await tester.tap(find.byIcon(Icons.terminal));
      await tester.pumpAndSettle();
      expect(find.text('Diagnosztika'), findsOneWidget);
      await handshake('diagnostics');
      await tester.tap(find.text('Napló másolása'));
      await tester.pump();
      final copied = await tester.runAsync(
        () => Clipboard.getData(Clipboard.kTextPlain),
      );
      expect(copied?.text, contains('engine.state.stop'));
      expect(copied?.text, contains('dictation.result'));
      await handshake('complete');
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await coordinator.close();
        await runtime.close();
        await voice.dispose();
      });
    }
  });
}

Float32List _readPcm16(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  if (bytes.length < 44 ||
      data.getUint32(24, Endian.little) != 16000 ||
      data.getUint16(22, Endian.little) != 1 ||
      data.getUint16(34, Endian.little) != 16) {
    throw const FormatException('Expected 16 kHz mono PCM16');
  }
  final samples = Float32List((bytes.length - 44) ~/ 2);
  for (var i = 0; i < samples.length; i++) {
    samples[i] = data.getInt16(44 + i * 2, Endian.little) / 32768;
  }
  return samples;
}
