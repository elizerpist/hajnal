import '../editor/ime_fixture.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/artwork/reflection_dawn.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

import 'reflection_widget_test.dart' show MemoryReflection;

class _DelayedStore extends MemoryReflection {
  Completer<void>? gate;
  @override
  Future<void> saveDraft(ReflectionEntry entry) async {
    await gate?.future;
    await super.saveDraft(entry);
  }
}

void main() {
  Future<void> capture(WidgetTester tester, String name) async {
    if (Platform.environment['HAJNAL_V5_CAPTURE'] != '1') return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('v5-capture')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(
        'evidence/napi-reflexio-v5/focus',
      ).create(recursive: true);
      await File(
        'evidence/napi-reflexio-v5/focus/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<(ReflectionController, _DelayedStore)> open(
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    if (Platform.environment['HAJNAL_V5_CAPTURE'] == '1') {
      await (FontLoader(
        'Roboto',
      )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
    final store = _DelayedStore();
    final controller = ReflectionController(store);
    await controller.open(1, store.entry.date);
    await controller.navigateTo(1);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: RepaintBoundary(
          key: const Key('v5-capture'),
          child: withImeTarget(ReflectionPage(controller: controller), 260),
        ),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() async {
      if (store.gate != null && !store.gate!.isCompleted) {
        store.gate!.complete();
      }
      await tester.pumpWidget(const SizedBox());
      await controller.idle;
      controller.dispose();
      await store.enabled.close();
    });
    return (controller, store);
  }

  ScrollPosition pages(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(PageView),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  testWidgets(
    'lifecycle cancels temporary page offset before a fresh gesture',
    (tester) async {
      final (c, _) = await open(tester);
      final gesture = await tester.startGesture(const Offset(320, 175));
      await gesture.moveBy(const Offset(-100, 0));
      await tester.pump();
      final position = pages(tester);
      expect(position.pixels, greaterThan(position.viewportDimension));
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(
        position.pixels,
        closeTo(c.step * position.viewportDimension, .01),
      );
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await gesture.cancel();
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(320, 175), const Offset(-240, 0));
      await tester.pumpAndSettle();
      expect(c.step, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cancel and real pending save never poison the next background swipe',
    (tester) async {
      final (c, store) = await open(tester);
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      editor.focusNode.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(320, 175));
      await gesture.moveBy(const Offset(100, 0));
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(c.step, 1);
      store.gate = Completer<void>();
      c.update(c.entry!.copyWith(text: 'Szintetikus jegyzet'));
      final flush = c.flush();
      await tester.pump();
      await tester.dragFrom(const Offset(320, 175), const Offset(-240, 0));
      await tester.pumpAndSettle();
      expect(c.step, 1);
      store.gate!.complete();
      await flush;
      store.gate = null;
      editor.focusNode.unfocus();
      for (final inset in [180.0, 60.0, 12.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      final expectedSteps = [2, 1, 0, 1];
      final distances = [-240.0, 240.0, 240.0, -240.0];
      for (var i = 0; i < distances.length; i++) {
        await tester.dragFrom(const Offset(300, 175), Offset(distances[i], 0));
        await tester.pumpAndSettle();
        expect(c.step, expectedSteps[i]);
      }
      expect(c.step, 1);
      expect(c.entry!.text, 'Szintetikus jegyzet');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'leaving writing retains IME displacement until the keyboard exits',
    (tester) async {
      final (c, _) = await open(tester);
      c.cycleFocusMode();
      c.cycleFocusMode();
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      editor.focusNode.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(320, 175), const Offset(-240, 0));
      await tester.pumpAndSettle();
      expect(c.step, 2);
      expect(find.text('Befejezés').hitTestable(), findsNothing);
      for (final inset in [160.0, 60.0, 12.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pump();
        expect(find.text('Befejezés').hitTestable(), findsNothing);
        expect(tester.takeException(), isNull);
      }
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(find.text('Befejezés').hitTestable(), findsOneWidget);
      await tester.dragFrom(const Offset(300, 175), const Offset(240, 0));
      await tester.pumpAndSettle();
      expect(c.step, 1);
      expect(find.text('Mentés és tovább').hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'slide-up header and title use one displacement including reversal',
    (tester) async {
      final (c, _) = await open(tester);
      c.cycleFocusMode();
      c.cycleFocusMode();
      await tester.pumpAndSettle();
      final title = find.byKey(const Key('reflection-title'));
      final titleController = tester.widget<TextField>(title).controller!;
      final editorState = tester.state(find.byType(quill.QuillEditor));
      final header = find.text('Napi reflexió');
      final normalHeader = tester.getTopLeft(header).dy;
      final normalTitle = tester.getTopLeft(title).dy;
      for (final inset in [10.0, 25.0, 50.0, 75.0, 40.0, 20.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pump();
        expect(
          tester.getTopLeft(header).dy - normalHeader,
          closeTo(tester.getTopLeft(title).dy - normalTitle, 1),
        );
        expect(tester.state(find.byType(quill.QuillEditor)), same(editorState));
        expect(
          tester.widget<TextField>(title).controller,
          same(titleController),
        );
        expect(
          find.text('Mentés és tovább').hitTestable(),
          inset == 0 ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  for (var mode = 0; mode < 3; mode++) {
    testWidgets(
      'mode $mode closes without a final artwork jump and restores actions after rail exits',
      (tester) async {
        final (c, _) = await open(tester);
        for (var i = 0; i < mode; i++) {
          c.cycleFocusMode();
        }
        await tester.pumpAndSettle();
        final editorState = tester.state(find.byType(quill.QuillEditor));
        for (final inset in [260.0, 160.0, 60.0, 20.0, 5.0]) {
          tester.view.viewInsets = FakeViewPadding(bottom: inset);
          await tester.pump();
          if (inset == 260 || inset == 60) {
            await capture(
              tester,
              'mode-${mode + 1}-${inset == 260 ? 'open' : 'closing'}',
            );
          }
          expect(find.text('Mentés és tovább').hitTestable(), findsNothing);
          expect(
            tester.state(find.byType(quill.QuillEditor)),
            same(editorState),
          );
          expect(tester.takeException(), isNull);
        }
        final before = tester.getRect(find.byType(ReflectionDawn));
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        final after = tester.getRect(find.byType(ReflectionDawn));
        expect((after.bottom - before.bottom).abs(), lessThanOrEqualTo(11));
        expect((after.top - before.top).abs(), lessThanOrEqualTo(11));
        expect(find.text('Mentés és tovább').hitTestable(), findsOneWidget);
        expect(
          find.byKey(const Key('editor-rail')).hitTestable(),
          findsNothing,
        );
        await capture(tester, 'mode-${mode + 1}-closed');
        expect(tester.takeException(), isNull);
      },
    );
  }
}
