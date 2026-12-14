import '../editor/ime_fixture.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import 'reflection_widget_test.dart' show MemoryReflection;

void main() {
  test('same writing keeps the chosen mode across route controllers', () async {
    final store = MemoryReflection();
    final preferences = ReflectionFocusPreferences();
    final first = ReflectionController(store, focusPreferences: preferences);
    await first.open(1, store.entry.date);
    first.cycleFocusMode();
    first.cycleFocusMode();
    await first.close();
    first.dispose();
    final next = ReflectionController(store, focusPreferences: preferences);
    await next.openById(store.entry.id);
    expect(next.focusMode, ReflectionFocusMode.slideUp);
    await next.close();
    next.dispose();
    await store.enabled.close();
  });
  const labels = ['Átalakuló', 'Fix fejléc', 'Felcsúszó'];
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final reduced in [false, true]) {
      testWidgets(
        '$platform three focus modes preserve one editor, reduced=$reduced',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          if (Platform.environment['HAJNAL_V4_FOCUS_CAPTURE'] == '1') {
            await (FontLoader('Roboto')
                  ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf')))
                .load();
            await (FontLoader('MaterialIcons')
                  ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
                .load();
          }
          final store = MemoryReflection();
          final controller = ReflectionController(store);
          await controller.open(1, store.entry.date);
          await tester.pumpWidget(
            MaterialApp(
              theme: hajnalTheme().copyWith(platform: platform),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations: reduced,
                  textScaler: const TextScaler.linear(1.5),
                ),
                child: child!,
              ),
              home: RepaintBoundary(
                key: const Key('v4-capture'),
                child: withImeTarget(
                  ReflectionPage(controller: controller),
                  260,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Tovább'));
          await tester.pumpAndSettle();
          expect(find.text('Tovább').hitTestable(), findsOneWidget);
          await tester.tap(find.text('Tovább'));
          await tester.pumpAndSettle();
          final quillFinder = find.byType(quill.QuillEditor);
          final initialState = tester.state(quillFinder);
          final editor = tester.widget<quill.QuillEditor>(quillFinder);
          editor.controller.replaceText(
            0,
            0,
            'Megőrzött jegyzet\nMásodik sor',
            const TextSelection.collapsed(offset: 5),
          );
          for (var mode = 0; mode < 3; mode++) {
            final button = find.byTooltip(
              'Fókusznézet: ${labels[mode]} (${mode + 1}/3)',
            );
            expect(button.hitTestable(), findsOneWidget);
            final outer = tester
                .state<ScrollableState>(
                  find
                      .descendant(
                        of: find.byKey(const Key('reflection-outer-scroll')),
                        matching: find.byType(Scrollable),
                      )
                      .first,
                )
                .position;
            outer.jumpTo(outer.maxScrollExtent.clamp(0, 60));
            var normalOffset = outer.pixels;
            expect(normalOffset, greaterThan(0));
            final title = find.byKey(const Key('reflection-title'));
            await tester.enterText(title, 'Saját cím');
            final titleWidget = tester.widget<TextField>(title);
            final textController = titleWidget.controller!;
            textController.value = textController.value.copyWith(
              selection: const TextSelection.collapsed(offset: 5),
              composing: const TextRange(start: 2, end: 6),
            );
            normalOffset = outer.pixels;
            for (final inset in [90.0, 220.0, 100.0, 0.0, 120.0, 260.0]) {
              tester.view.viewInsets = FakeViewPadding(bottom: inset);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 32));
              expect(tester.takeException(), isNull);
              expect(tester.state(quillFinder), same(initialState));
              expect(
                tester.widget<TextField>(title).controller,
                same(textController),
              );
              expect(textController.selection.baseOffset, 5);
              expect(
                textController.value.composing,
                const TextRange(start: 2, end: 6),
              );
            }
            await tester.pumpAndSettle();
            if (mode == 0) {
              expect(find.text('Kész').hitTestable(), findsOneWidget);
              expect(find.text('Napi reflexió').hitTestable(), findsNothing);
            } else if (mode == 1) {
              expect(find.text('Napi reflexió').hitTestable(), findsOneWidget);
              expect(button.hitTestable(), findsOneWidget);
            } else {
              expect(find.text('Napi reflexió').hitTestable(), findsNothing);
              expect(button.hitTestable(), findsNothing);
              expect(
                find.byTooltip('Gépelés bezárása').hitTestable(),
                findsOneWidget,
              );
            }
            if (mode > 0) {
              final heading = find
                  .ancestor(
                    of: title,
                    matching: find.byType(SingleChildScrollView),
                  )
                  .first;
              final viewport = tester.getRect(heading);
              final titleRect = tester.getRect(title);
              expect(titleRect.top, greaterThanOrEqualTo(viewport.top - 1));
              expect(titleRect.bottom, lessThanOrEqualTo(viewport.bottom + 1));
              expect(
                find.byTooltip('Gépelés bezárása').hitTestable(),
                findsOneWidget,
              );
            }
            expect(find.text('Mentés és tovább').hitTestable(), findsNothing);
            expect(find.text('Adj egy kérdést'), findsNothing);
            if (Platform.environment['HAJNAL_V4_FOCUS_CAPTURE'] == '1' &&
                platform == TargetPlatform.android &&
                !reduced) {
              final boundary = tester.renderObject<RenderRepaintBoundary>(
                find.byKey(const Key('v4-capture')),
              );
              await tester.runAsync(() async {
                final image = await boundary.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                await Directory(
                  'evidence/napi-reflexio-v4',
                ).create(recursive: true);
                await File(
                  'evidence/napi-reflexio-v4/focus-${mode + 1}.png',
                ).writeAsBytes(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
            titleWidget.focusNode!.unfocus();
            tester.view.viewInsets = FakeViewPadding.zero;
            await tester.pumpAndSettle();
            expect(outer.pixels, closeTo(normalOffset, 1));
            await tester.ensureVisible(button);
            await tester.pumpAndSettle();
            expect(button.hitTestable(), findsOneWidget);
            await tester.ensureVisible(find.text('Mentés és tovább'));
            await tester.pumpAndSettle();
            expect(find.text('Mentés és tovább').hitTestable(), findsOneWidget);
            outer.jumpTo(0);
            await tester.pumpAndSettle();
            await tester.tap(button);
            await tester.pumpAndSettle();
          }
          expect(
            find.byTooltip('Fókusznézet: Átalakuló (1/3)').hitTestable(),
            findsOneWidget,
          );
          expect(controller.step, 1);
          expect(controller.entry!.completed, isFalse);
          expect(controller.entry!.text, contains('Megőrzött jegyzet'));
          await tester.pumpWidget(const SizedBox());
          await controller.idle;
          controller.dispose();
          await store.enabled.close();
        },
      );
    }
  }
}
