import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/diagnostics/presentation/diagnostic_host.dart';
import 'package:hajnal/core/dictation/application/dictation_coordinator.dart';
import 'package:hajnal/core/dictation/application/dictation_ports.dart';
import 'package:hajnal/core/dictation/application/dictation_settings_store.dart';
import 'package:hajnal/core/dictation/domain/dictation_engine.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/microphone_lease.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';
import 'package:hajnal/features/dictation/presentation/dictation_page.dart';

class Settings implements DictationSettingsStore {
  DictationEngine engine = DictationEngine.whisperBase;
  @override
  Future<DictationEngine> load() async => engine;
  @override
  Future<void> save(DictationEngine value) async => engine = value;
}

class Runtime implements DictationRuntime {
  @override
  Future<DictationAvailability> availability(DictationEngine engine) async =>
      engine == DictationEngine.system
      ? DictationAvailability.unavailable
      : DictationAvailability.available;
  @override
  Stream<VoiceInterruption> get interruptions => const Stream.empty();
  @override
  Future<DictationSession> begin(
    DictationEngine engine,
    int attempt,
    DictationCancellation cancellation,
  ) => throw UnimplementedError();
}

void main() {
  testWidgets('four engines distinguish selection and availability', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final screenshotDirectory =
        Platform.environment['HAJNAL_DICTATION_SCREENSHOTS'];
    if (screenshotDirectory != null) {
      await tester.runAsync(() async {
        final font = FontLoader('Roboto')
          ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
        final icons = FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        final mono = FontLoader('monospace')
          ..addFont(
            File(
              '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',
            ).readAsBytes().then(ByteData.sublistView),
          );
        await font.load();
        await icons.load();
        await mono.load();
      });
    }
    final settings = Settings();
    final log = VoiceDiagnostics(enabled: true);
    final owner = DictationCoordinator(
      settings,
      Runtime(),
      MicrophoneLease(),
      diagnostics: log,
    );
    await owner.load();
    final screenshotKey = GlobalKey();
    Future<void> capture(String name) async {
      if (screenshotDirectory == null) return;
      final boundary =
          screenshotKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        await File(
          '$screenshotDirectory/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: screenshotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: hajnalTheme(),
          builder: (context, child) => DiagnosticHost(
            diagnostics: log,
            copySnapshot: (_) async {},
            child: child!,
          ),
          home: DictationPage(coordinator: owner),
        ),
      ),
    );
    expect(find.text('Rendszer diktálása'), findsOneWidget);
    expect(find.text('Whisper Base'), findsOneWidget);
    expect(find.text('Whisper Small'), findsOneWidget);
    expect(find.text('Parakeet v3'), findsOneWidget);
    await capture('selector');
    await tester.tap(find.byIcon(Icons.terminal));
    await tester.pumpAndSettle();
    await capture('diagnostics');
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rendszer diktálása'));
    await tester.pump();
    expect(settings.engine, DictationEngine.whisperBase);
    await tester.tap(find.text('Whisper Small'));
    await tester.pump();
    expect(settings.engine, DictationEngine.whisperSmall);
    await tester.pumpWidget(const SizedBox());
  });
}
