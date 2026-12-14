import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/artwork/reflection_dawn.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

import 'reflection_widget_test.dart' show MemoryReflection;

void main() {
  for (final scenario in ['first', 'long', 'scroll']) {
    final stress = scenario == 'scroll';
    for (final mode in [0, 1, 2]) {
      testWidgets(
        'V6 mode ${mode + 1} uses full opening travel scenario=$scenario',
        (tester) async {
          tester.view.physicalSize = stress
              ? const Size(320, 640)
              : const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          final samples = StreamController<Object?>();
          final store = MemoryReflection();
          final c = ReflectionController(store);
          await c.open(1, store.entry.date);
          await c.navigateTo(1);
          for (var i = 0; i < mode; i++) {
            c.cycleFocusMode();
          }
          if (Platform.environment['HAJNAL_V6_CAPTURE'] == '1' &&
              scenario == 'first') {
            await (FontLoader('Roboto')
                  ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf')))
                .load();
            await (FontLoader('MaterialIcons')
                  ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
                .load();
          }
          if (scenario == 'long') {
            c.update(
              c.entry!.copyWith(
                text: List.filled(45, 'Synthetic line.').join('\n'),
              ),
            );
          }
          await tester.pumpWidget(
            HajnalImeInsets(
              stream: samples.stream,
              child: MaterialApp(
                theme: hajnalTheme(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(stress ? 1.7 : 1),
                    disableAnimations: stress,
                  ),
                  child: child!,
                ),
                home: RepaintBoundary(
                  key: const Key('v6-capture'),
                  child: ReflectionPage(controller: c),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          addTearDown(() async {
            await tester.pumpWidget(const SizedBox());
            c.dispose();
            await samples.close();
            await store.enabled.close();
          });
          if (stress) {
            final scroll = tester
                .widget<CustomScrollView>(
                  find.byKey(const Key('reflection-outer-scroll')),
                )
                .controller!;
            expect(scroll.position.maxScrollExtent, greaterThan(40));
            scroll.jumpTo(40);
            await tester.pump();
          }
          final editor = find.byType(quill.QuillEditor);
          final editorState = tester.state(editor);
          final title = find.byKey(const Key('reflection-title'));
          final header = find.text('Napi reflexió', skipOffstage: false);
          final clip = find.byKey(
            const Key('reflection-header-motion'),
            skipOffstage: false,
          );
          final height = tester.getSize(clip).height;
          final h0 = tester.getTopLeft(header).dy;
          final t0 = tester.getTopLeft(title).dy;
          final trace = <Map<String, Object?>>[];
          samples.add({
            'stage': 'prepare',
            'generation': 1,
            'inset': 0,
            'target': 280,
          });
          await tester.pump();
          await tester.pump();
          tester.view.viewInsets = const FakeViewPadding(bottom: 280);
          await tester.pump();
          expect(
            tester.getSize(clip).height,
            height,
            reason: 'prepare holds early final Flutter target',
          );
          samples.add({
            'stage': 'start',
            'generation': 1,
            'inset': 0,
            'target': 280,
          });
          await tester.pump();
          await tester.pump();
          for (final inset in [0.0, 20.0, 100.0, 140.0, 210.0, 280.0]) {
            samples.add({
              'stage': 'progress',
              'generation': 1,
              'inset': inset,
              'target': 280,
              'fraction': inset / 280,
            });
            tester.view.viewInsets = const FakeViewPadding(bottom: 280);
            await tester.pump();
            await tester.pump();
            final transition = HajnalImeVisibility.transitionOf(
              tester.element(editor),
            );
            final expected = mode == 1 ? 0.0 : height * inset / 280;
            final h = tester.getTopLeft(header).dy;
            final t = tester.getTopLeft(title).dy;
            trace.add({
              'mode': mode + 1,
              'scenario': scenario,
              'frame': trace.length,
              'physical_device_claim': false,
              'inset': inset,
              'flutter': 280,
              'progress': transition.progress,
              'generation': transition.generation,
              'nativePhase': transition.nativeStage,
              'nativeProgress': transition.nativeFraction,
              'nativeInset': transition.nativeInset,
              'timestampUs': tester.binding.clock.now().microsecondsSinceEpoch,
              'titlePaintedHeight': tester.getSize(title).height,
              'waveHeight': tester.getSize(find.byType(ReflectionDawn)).height,
              'railHeight': tester
                  .getSize(find.byKey(const Key('editor-rail')))
                  .height,
              'headerY': h,
              'headerPaintedHeight': tester.getSize(clip).height,
              'titleY': t,
              'waveY': tester.getRect(find.byType(ReflectionDawn)).bottom,
              'railY': tester
                  .getTopLeft(find.byKey(const Key('editor-rail')))
                  .dy,
              'scroll': tester
                  .widget<CustomScrollView>(
                    find.byKey(const Key('reflection-outer-scroll')),
                  )
                  .controller!
                  .offset,
            });
            if (Platform.environment['HAJNAL_V6_TRACE'] == '1') {
              final dir = Directory('evidence/napi-reflexio-v6/ime');
              dir.createSync(recursive: true);
              File(
                '${dir.path}/mode-${mode + 1}-$scenario.json',
              ).writeAsStringSync(
                const JsonEncoder.withIndent('  ').convert(trace),
              );
            }
            if (Platform.environment['HAJNAL_V6_CAPTURE'] == '1' &&
                scenario == 'first' &&
                (inset == 140 || inset == 280)) {
              final boundary = tester.renderObject<RenderRepaintBoundary>(
                find.byKey(const Key('v6-capture')),
              );
              await tester.runAsync(() async {
                final image = await boundary.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                Directory(
                  'evidence/napi-reflexio-v6/focus',
                ).createSync(recursive: true);
                File(
                  'evidence/napi-reflexio-v6/focus/mode-${mode + 1}-${inset.toInt()}.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
            expect(
              tester.getSize(clip).height,
              closeTo(height - expected, .01),
              reason:
                  'header must not finish at inset100 while keyboard still travels to280',
            );
            if (mode == 2) {
              expect(h - h0, closeTo(t - t0, 1));
            }
            expect(tester.state(editor), same(editorState));
            expect(tester.takeException(), isNull);
          }
          samples.add({
            'stage': 'end',
            'generation': 1,
            'inset': 280,
            'target': 280,
          });
          await tester.pump();
          await tester.pump();
          expect(
            mode == 1
                ? tester.getSize(clip).height
                : height - tester.getSize(clip).height,
            closeTo(height, .01),
          );
          if (scenario == 'first') {
            for (final v in [280.0, 100.0, 40.0]) {
              samples.add({
                'stage': v == 280 ? 'prepare' : 'progress',
                'generation': 2,
                'inset': v,
                'target': 0,
              });
              await tester.pump();
              await tester.pump();
              if (v == 280) {
                samples.add({
                  'stage': 'start',
                  'generation': 2,
                  'inset': 280,
                  'target': 0,
                });
                await tester.pump();
                await tester.pump();
              }
            }
            final before = tester.getSize(clip).height;
            samples.add({
              'stage': 'prepare',
              'generation': 3,
              'inset': 40,
              'target': 280,
            });
            await tester.pump();
            await tester.pump();
            samples.add({
              'stage': 'start',
              'generation': 3,
              'inset': 40,
              'target': 280,
            });
            await tester.pump();
            await tester.pump();
            expect(tester.getSize(clip).height, before);
            samples.add({
              'stage': 'progress',
              'generation': 3,
              'inset': 41,
              'target': 280,
            });
            await tester.pump();
            await tester.pump();
            expect((tester.getSize(clip).height - before).abs(), lessThan(1));
            samples.add({
              'stage': 'end',
              'generation': 2,
              'inset': 0,
              'target': 0,
            });
            await tester.pump();
            await tester.pump();
            expect(
              HajnalImeVisibility.transitionOf(tester.element(editor)).inset,
              41,
            );
            samples.add({
              'stage': 'end',
              'generation': 3,
              'inset': 280,
              'target': 280,
            });
            await tester.pump();
            await tester.pump();
            samples.add({
              'stage': 'prepare',
              'generation': 4,
              'inset': 280,
              'target': 0,
            });
            await tester.pump();
            await tester.pump();
            samples.add({
              'stage': 'start',
              'generation': 4,
              'inset': 280,
              'target': 0,
            });
            await tester.pump();
            await tester.pump();
            for (final inset in [200.0, 100.0, 50.0, 5.0, 0.0]) {
              samples.add({
                'stage': 'progress',
                'generation': 4,
                'inset': inset,
                'target': 0,
              });
              await tester.pump();
              await tester.pump();
              final travel = mode == 1 ? 0.0 : inset.clamp(0, height);
              expect(
                tester.getSize(clip).height,
                closeTo(height - travel, .01),
                reason: 'V5 closing geometry preserved',
              );
            }
          }
        },
      );
    }
  }
}
