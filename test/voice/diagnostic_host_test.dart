import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/diagnostics/presentation/diagnostic_host.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_diagnostics.dart';
import 'package:hajnal/features/app_lock/application/lock_controller.dart';
import 'package:hajnal/features/app_lock/domain/lock_mode.dart';
import 'package:hajnal/features/app_lock/presentation/lock_gate.dart';

import '../app_lock/lock_controller_test.dart' as fakes;

void main() {
  testWidgets(
    'overlay remains reachable over routes, drawer, modal and keyboard, but is hidden by lock',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final lock = LockController(
        fakes.Store(LockMode.off),
        fakes.Finger(),
        fakes.Device(),
      );
      await lock.initialize();
      final log = VoiceDiagnostics(enabled: true)..begin();
      final scaffold = GlobalKey<ScaffoldState>();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          theme: hajnalTheme(),
          builder: (context, child) => LockGate(
            controller: lock,
            child: DiagnosticHost(
              diagnostics: log,
              copySnapshot: (_) async {},
              canAccess: () => !lock.locked && !lock.obscured,
              child: child!,
            ),
          ),
          home: Scaffold(
            key: scaffold,
            drawer: const Drawer(child: Text('Menü')),
          ),
        ),
      );
      scaffold.currentState!.openDrawer();
      await tester.pumpAndSettle();
      expect(find.text('Menü'), findsOneWidget);
      expect(find.byIcon(Icons.terminal), findsOneWidget);
      navigator.currentState!.pop();
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const AlertDialog(content: Text('Párbeszéd')),
                ),
                child: const Text('Megnyitás'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Megnyitás'));
      await tester.pumpAndSettle();
      expect(find.text('Párbeszéd'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.terminal));
      await tester.pumpAndSettle();
      expect(find.text('Napló másolása'), findsOneWidget);
      lock.inactive();
      await tester.pump();
      expect(find.text('Napló másolása'), findsNothing);
      lock.resumed();
      await tester.pump();
      expect(find.text('Napló másolása'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      expect(
        tester.getRect(find.byIcon(Icons.terminal)).bottom,
        lessThan(892 - 300),
      );
      await tester.pumpWidget(const SizedBox());
      lock.dispose();
    },
  );

  testWidgets('one global panel filters display but copies both categories', (
    tester,
  ) async {
    final log = VoiceDiagnostics(enabled: true);
    final voice = log.begin();
    log.event(voice, VoiceEvent.engineStop);
    final dictation = log.beginDictation(DictationEngineTag.whisperBase);
    log.dictationEvent(dictation, DictationEvent.result, resultLength: 3);
    String? copied;
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        builder: (context, child) => DiagnosticHost(
          diagnostics: log,
          copySnapshot: (value) async => copied = value,
          child: child!,
        ),
        home: const Scaffold(body: Text('Kezdőlap')),
      ),
    );
    await tester.tap(find.byIcon(Icons.terminal));
    await tester.pump();
    expect(find.text('Diagnosztika'), findsWidgets);
    await tester.tap(find.text('Diktálás'));
    await tester.pump();
    await tester.tap(find.text('Napló másolása'));
    await tester.pump();
    expect(copied, contains('engine.state.stop'));
    expect(copied, contains('dictation.result'));
    expect(find.text('Napló másolva'), findsOneWidget);
  });

  testWidgets('disabled host neither paints nor intercepts taps', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: DiagnosticHost(
          diagnostics: VoiceDiagnostics(enabled: false),
          copySnapshot: (_) async {},
          child: Scaffold(
            body: TextButton(
              onPressed: () => tapped = true,
              child: const Text('Művelet'),
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Diagnosztika'), findsNothing);
    await tester.tap(find.text('Művelet'));
    expect(tapped, isTrue);
  });
}
