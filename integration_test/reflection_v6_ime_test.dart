import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show debugPrintDone, debugPrintSynchronously;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:hajnal/core/artwork/reflection_dawn.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/platform/ime_insets.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import '../test/reflection/reflection_widget_test.dart' show MemoryReflection;
import 'survival_v2_ime_test.dart'
    show nativeWritingNavigation, registerSurvivalV2NativeTests;

// Read painted objects from a frame callback, outside WidgetTester async scopes.
Element paintedElement(Finder finder) => finder.evaluate().single;

Rect paintedRect(Finder finder) {
  final box = paintedElement(finder).findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Paint native-requested IME frames between explicit pumps, as the app does.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  if (nativeWritingNavigation == 'gesture') _registerReflectionV6NativeTest();
  registerSurvivalV2NativeTests();
}

void _registerReflectionV6NativeTest() {
  testWidgets('synthetic native IME opening geometry in modes 1 and 3', (
    tester,
  ) async {
    debugPrintSynchronously(
      'HAJNAL_P2_NATIVE_PHASE {"owner":"reflection","phase":"begin"}',
    );
    final samples = platformImeInsets();
    final trace = <String>[];
    final nativeEvents = <Object?>[];
    final nativeSubscription = samples?.listen(
      (event) {
        if (nativeEvents.length < 128) nativeEvents.add(event);
      },
      onError: (Object error) {
        if (nativeEvents.length < 128) {
          nativeEvents.add({'error': error.toString()});
        }
      },
    );
    final watch = Stopwatch()..start();
    final store = MemoryReflection();
    final c = ReflectionController(store);
    await c.open(1, store.entry.date);
    await c.navigateTo(1);
    c.update(
      c.entry!.copyWith(
        text: List.filled(45, 'Synthetic line only.').join('\n'),
      ),
    );
    await tester.pumpWidget(
      HajnalImeInsets(
        stream: samples,
        child: MaterialApp(
          theme: hajnalTheme(),
          localizationsDelegates: const [
            quill.FlutterQuillLocalizations.delegate,
          ],
          home: ReflectionPage(controller: c),
        ),
      ),
    );
    await tester.pumpAndSettle();
    var openingFrames = 0;
    final openingCounts = <String, Set<double>>{};
    var activeMode = 1;
    var activeScenario = 'idle';
    var normalHeaderHeight = 0.0;
    var capturing = true;
    var passed = false;
    final lastChosen = <String, double>{};
    final violations = <String>[];
    void violation(String message) {
      if (violations.length < 16) violations.add(message);
    }

    void sampleFrame(Duration _) {
      if (!capturing) return;
      WidgetsBinding.instance.addPostFrameCallback(sampleFrame);
      final mode = activeMode;
      final scenario = activeScenario;
      final field = find.byType(quill.QuillEditor);
      final v = HajnalImeVisibility.transitionOf(paintedElement(field));
      if (v.phase == HajnalImePhase.opening &&
          v.progress > 0 &&
          v.progress < 1 &&
          v.generation > 0 &&
          v.nativeStage == 'progress') {
        openingFrames++;
        final name = '$mode/$scenario';
        (openingCounts[name] ??= <double>{}).add(v.inset);
      }
      final clip = paintedRect(
        find.byKey(const Key('reflection-header-motion'), skipOffstage: false),
      );
      final scroll =
          (paintedElement(
                    find.byKey(const Key('reflection-outer-scroll')),
                  ).widget
                  as CustomScrollView)
              .controller!
              .offset;
      if (trace.length < 1024) {
        trace.add(
          jsonEncode({
            'mode': mode,
            'scenario': scenario,
            'us': watch.elapsedMicroseconds,
            'generation': v.generation,
            'native_phase': v.nativeStage,
            'native_fraction': v.nativeFraction,
            'native_inset': v.nativeInset,
            'flutter_inset': v.flutterInset,
            'chosen_inset': v.inset,
            'progress': v.progress,
            'phase': v.phase.name,
            'editor_focus': (paintedElement(field).widget as quill.QuillEditor)
                .focusNode
                .hasFocus,
            'header_y': paintedRect(
              find.text('Napi reflexió', skipOffstage: false),
            ).top,
            'header_painted_height': clip.height,
            'title_height': paintedRect(
              find.byKey(const Key('reflection-title')),
            ).height,
            'wave_height': paintedRect(find.byType(ReflectionDawn)).height,
            'rail_height': paintedRect(
              find.byKey(const Key('editor-rail')),
            ).height,
            'title_y': paintedRect(
              find.byKey(const Key('reflection-title')),
            ).top,
            'wave_y': paintedRect(find.byType(ReflectionDawn)).bottom,
            'rail_y': paintedRect(find.byKey(const Key('editor-rail'))).top,
            'scroll_offset': scroll,
          }),
        );
      }
      if (scenario.endsWith('_open')) {
        final name = '$mode/$scenario';
        if (v.inset < (lastChosen[name] ?? 0) - .5) {
          violation('$name source handoff reversed painted inset');
        }
        lastChosen[name] = v.inset;
        if (v.phase == HajnalImePhase.opening &&
            v.nativeStage == 'progress' &&
            v.progress > 0 &&
            v.progress < 1) {
          if ((clip.height - normalHeaderHeight * (1 - v.progress)).abs() > 2) {
            violation('$name header left the full native opening travel');
          }
        }
      }
      final host = paintedRect(find.byKey(const Key('editor-host-clip')));
      final railTop = paintedRect(find.byKey(const Key('editor-rail'))).top;
      if ((railTop - (host.bottom - v.inset - v.inset.clamp(0, 52))).abs() >
          2) {
        violation('$mode/$scenario changed V5 rail geometry');
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(sampleFrame);
    Future<void> frames(int mode, String scenario) async {
      activeMode = mode;
      activeScenario = scenario;
      for (var i = 0; i < 45; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    try {
      for (final mode in [1, 3]) {
        activeMode = mode;
        activeScenario = 'idle';
        if (mode == 3) {
          c.cycleFocusMode();
          c.cycleFocusMode();
          await tester.pumpAndSettle();
        }
        normalHeaderHeight = tester
            .getSize(
              find.byKey(
                const Key('reflection-header-motion'),
                skipOffstage: false,
              ),
            )
            .height;
        for (final scenario in ['first_open', 'second_open']) {
          activeMode = mode;
          activeScenario = scenario;
          lastChosen['$mode/$scenario'] = 0;
          final q = tester.widget<quill.QuillEditor>(
            find.byType(quill.QuillEditor),
          );
          await tester.tap(find.byType(HajnalEditor));
          await tester.pump();
          expect(
            q.focusNode.hasFocus,
            isTrue,
            reason: 'real editor tap must focus Quill',
          );
          q.config.editorKey!.currentState!.requestKeyboard();
          await frames(mode, scenario);
          expect(
            HajnalImeVisibility.transitionOf(
              tester.element(find.byType(quill.QuillEditor)),
            ).inset,
            greaterThan(0),
          );
          final endpoint = HajnalImeVisibility.transitionOf(
            tester.element(find.byType(quill.QuillEditor)),
          );
          expect(
            endpoint.nativeStage,
            'end',
            reason:
                'mode$mode $scenario must receive its own native completion',
          );
          expect(endpoint.progress, 1);
          activeScenario = '${scenario}_close';
          await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
          q.focusNode.unfocus();
          await frames(mode, '${scenario}_close');
          expect(
            HajnalImeVisibility.transitionOf(
              tester.element(find.byType(quill.QuillEditor)),
            ).inset,
            0,
            reason: 'separate openings start after complete closure',
          );
        }
      }
      for (final mode in [1, 3]) {
        for (final name in ['first_open', 'second_open']) {
          expect(
            (openingCounts['$mode/$name'] ?? <double>{}).length,
            greaterThan(1),
            reason: 'mode$mode $name needs its own native intermediate frames',
          );
        }
      }
      expect(
        openingFrames,
        greaterThan(2),
        reason: 'Must observe real intermediate native opening frames',
      );
      expect(violations, isEmpty, reason: violations.join('; '));
      passed = true;
    } finally {
      capturing = false;
      debugPrint('HAJNAL_V6_IME_SYNTHETIC_V1');
      debugPrint(
        'source_sha=${const String.fromEnvironment('HAJNAL_BUILD_SHA')} platform=${Platform.operatingSystem} physical_device_claim=false',
      );
      debugPrint('violations=${jsonEncode(violations)}');
      debugPrint('native_events=${jsonEncode(nativeEvents)}');
      for (final row in trace) {
        debugPrint(row);
      }
      debugPrint(
        passed ? 'HAJNAL_V6_IME_RESULT_PASS' : 'HAJNAL_V6_IME_RESULT_FAIL',
      );
      await tester.runAsync(() => debugPrintDone);
      await tester.pumpWidget(const SizedBox());
      await nativeSubscription?.cancel();
      c.dispose();
      await store.enabled.close();
    }
  });
}
