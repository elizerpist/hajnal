import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/platform/ime_insets.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/application/survival_controller.dart';
import 'package:hajnal/features/panic/presentation/survival_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import '../test/panic/panic_flow_test.dart' show FakeDialer, FakeRestart;
import '../test/panic/survival_controller_test.dart' show MemoryPanicStore;
import '../test/reflection/reflection_widget_test.dart' show MemoryReflection;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('real Android keyboard tracks both editor docks', (tester) async {
    final samples = platformImeInsets();
    expect(samples, isNotNull);
    final insets = <double?>[];
    final subscription = samples!.listen((event) {
      if (event is num) insets.add(event.toDouble());
      if (event is Map && event['stage'] == 'progress') {
        insets.add((event['inset'] as num).toDouble());
      }
    });
    final directory = await getApplicationSupportDirectory();
    final reflectionStore = MemoryReflection();
    final reflection = ReflectionController(reflectionStore);
    await reflection.open(1, DateTime.now());
    final panicStore = MemoryPanicStore();
    final panic = PanicController(
      panicStore,
      RestartRecovery(FakeRestart(), DateTime.now),
      FakeDialer(),
      () => 1,
      DateTime.now,
    );
    final survival = SurvivalController(panicStore, DateTime.now);

    Widget app(Widget child) => HajnalImeInsets(
      stream: samples,
      child: MaterialApp(
        theme: hajnalTheme(),
        locale: const Locale('hu'),
        supportedLocales: const [Locale('hu')],
        localizationsDelegates: const [
          FlutterQuillLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: child,
      ),
    );

    Future<void> waitForCapture(String name) async {
      final ready = File('${directory.path}/editor-$name-ready');
      final copied = File('${directory.path}/editor-$name-copied');
      await tester.runAsync(() async {
        await ready.writeAsString('ready', flush: true);
        final limit = DateTime.now().add(const Duration(seconds: 45));
        while (!await copied.exists() && DateTime.now().isBefore(limit)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        if (!await copied.exists()) {
          throw StateError('Editor screenshot was not collected');
        }
      });
    }

    Future<void> exercise(String name) async {
      final field = find.byType(HajnalEditor);
      await tester.ensureVisible(field);
      insets.clear();
      await tester.tap(field);
      var observed = 0;
      Future<void> frames() async {
        for (var i = 0; i < 50; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          if (insets.isEmpty ||
              insets.last == null ||
              find.byKey(const Key('editor-rail')).evaluate().isEmpty) {
            continue;
          }
          final sample = insets.last! / tester.view.devicePixelRatio;
          final context = tester.element(find.byKey(const Key('editor-rail')));
          final rail = tester.getRect(find.byKey(const Key('editor-rail')));
          final host = tester.widget<HajnalEditorHost>(
            find.byType(HajnalEditorHost),
          );
          if (host.keyboardOnlyRail) {
            final clip = tester.getRect(
              find.byKey(const Key('editor-host-clip')),
            );
            // The final rail-height travels beyond the host clip, including safe area.
            expect(
              rail.top,
              closeTo(clip.bottom - sample - sample.clamp(0, rail.height), 2),
            );
            observed++;
            continue;
          }
          final bottom = math.max(
            sample,
            MediaQuery.viewPaddingOf(context).bottom,
          );
          final expected =
              tester.view.physicalSize.height / tester.view.devicePixelRatio -
              bottom;
          expect(rail.bottom, closeTo(expected, 2));
          observed++;
        }
      }

      await frames();
      expect(
        insets.whereType<double>().any((value) => value > 0),
        isTrue,
        reason: '$name keyboard did not open',
      );
      expect(
        observed,
        greaterThan(1),
        reason: '$name did not report animation frames',
      );
      expect(
        insets.whereType<double>().toSet().length,
        greaterThan(1),
        reason: '$name opening did not provide intermediate insets',
      );
      await waitForCapture(name);
      insets.clear();
      observed = 0;
      await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
      await frames();
      expect(
        observed,
        greaterThan(1),
        reason: '$name did not report closing frames',
      );
      expect(
        insets.whereType<double>().toSet().length,
        greaterThan(1),
        reason: '$name closing did not provide intermediate insets',
      );
    }

    try {
      await tester.pumpWidget(app(ReflectionPage(controller: reflection)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      await exercise('reflection');
      await tester.pumpWidget(
        app(SurvivalPage(controller: survival, panic: panic)),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        survival.next();
      }
      await tester.pump();
      await tester.ensureVisible(find.text('Írd ki, ami benned van'));
      await tester.tap(find.text('Írd ki, ami benned van'));
      await tester.pumpAndSettle();
      await exercise('panic');
      await waitForCapture('complete');
    } finally {
      await tester.pumpWidget(const SizedBox());
      await subscription.cancel();
      reflection.dispose();
      await reflectionStore.enabled.close();
      panic.dispose();
    }
  });
}
