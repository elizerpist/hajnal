import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrintDone;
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('synthetic native IME opening geometry in modes 1 and 3', (
    tester,
  ) async {
    final samples = platformImeInsets();
    final trace = <String>[];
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
      final v = HajnalImeVisibility.transitionOf(tester.element(field));
      if (v.phase == HajnalImePhase.opening &&
          v.progress > 0 &&
          v.progress < 1 &&
          v.generation > 0 &&
          v.nativeStage == 'progress') {
        openingFrames++;
        final name = '$mode/$scenario';
        (openingCounts[name] ??= <double>{}).add(v.inset);
      }
      final clip = tester.getRect(
        find.byKey(const Key('reflection-header-motion'), skipOffstage: false),
      );
      final scroll = tester
          .widget<CustomScrollView>(
            find.byKey(const Key('reflection-outer-scroll')),
          )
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
            'header_y': tester
                .getTopLeft(find.text('Napi reflexió', skipOffstage: false))
                .dy,
            'header_painted_height': clip.height,
            'title_height': tester
                .getSize(find.byKey(const Key('reflection-title')))
                .height,
            'wave_height': tester.getSize(find.byType(ReflectionDawn)).height,
            'rail_height': tester
                .getSize(find.byKey(const Key('editor-rail')))
                .height,
            'title_y': tester
                .getTopLeft(find.byKey(const Key('reflection-title')))
                .dy,
            'wave_y': tester.getRect(find.byType(ReflectionDawn)).bottom,
            'rail_y': tester
                .getTopLeft(find.byKey(const Key('editor-rail')))
                .dy,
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
      final host = tester.getRect(find.byKey(const Key('editor-host-clip')));
      final railTop = tester
          .getTopLeft(find.byKey(const Key('editor-rail')))
          .dy;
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
          q.focusNode.requestFocus();
          await tester.tap(find.byType(HajnalEditor));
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
      for (final row in trace) {
        debugPrint(row);
      }
      debugPrint(
        passed ? 'HAJNAL_V6_IME_RESULT_PASS' : 'HAJNAL_V6_IME_RESULT_FAIL',
      );
      await tester.runAsync(() => debugPrintDone);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
      await store.enabled.close();
    }
  });
}
