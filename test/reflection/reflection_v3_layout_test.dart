import '../editor/ime_fixture.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

import 'reflection_widget_test.dart' show MemoryReflection;

void main() {
  Future<void> capture(WidgetTester tester, String name) async {
    if (Platform.environment['HAJNAL_V3_CAPTURE'] != '1') return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('v3-capture')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final directory = Directory('evidence/napi-reflexio-v3');
      await directory.create(recursive: true);
      await File(
        '${directory.path}/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<ReflectionController> open(
    WidgetTester tester, {
    bool reducedMotion = false,
  }) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final store = MemoryReflection();
    store.entry = ReflectionEntry(
      id: 1,
      periodId: 1,
      date: DateTime(2026, 11, 5),
    );
    final controller = ReflectionController(store);
    await controller.open(1, store.entry.date);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reducedMotion),
          child: child!,
        ),
        home: RepaintBoundary(
          key: const Key('v3-capture'),
          child: withImeTarget(ReflectionPage(controller: controller), 260),
        ),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await controller.idle;
      controller.dispose();
      await store.enabled.close();
    });
    return controller;
  }

  testWidgets(
    'CTA moves the outgoing and incoming pages in the conventional direction',
    (tester) async {
      final controller = await open(tester);
      await capture(tester, 'slide-1');
      await tester.tap(find.text('Tovább'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await capture(tester, 'slide-2');
      final oldPage = find.text(
        'Hogyan érezted magad ma?',
        skipOffstage: false,
      );
      final newPage = find.text('Napi jegyzet', skipOffstage: false);
      expect(oldPage, findsOneWidget);
      expect(newPage, findsOneWidget);
      expect(tester.getTopLeft(oldPage).dx, lessThan(24));
      expect(tester.getTopLeft(newPage).dx, greaterThan(24));
      await tester.pumpAndSettle();
      await capture(tester, 'slide-3');
      expect(controller.step, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reduced motion moves to the next page without slide animation', (
    tester,
  ) async {
    final controller = await open(tester, reducedMotion: true);
    await tester.tap(find.text('Tovább'));
    await tester.pump();
    await tester.pump();
    expect(controller.step, 1);
    expect(find.text('Napi jegyzet'), findsOneWidget);
    expect(
      find.byKey(const Key('reflection-title')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('screen edges remain available to system back gestures', (
    tester,
  ) async {
    final controller = await open(tester);
    await tester.dragFrom(const Offset(5, 200), const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(controller.step, 0);
    await tester.dragFrom(const Offset(408, 200), const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(controller.step, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a reversed horizontal drag returns to the same page', (
    tester,
  ) async {
    final controller = await open(tester);
    await tester.tap(find.text('Tovább'));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(320, 175));
    await gesture.moveTo(const Offset(220, 175));
    await tester.pump();
    await gesture.moveTo(const Offset(310, 175));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.step, 1);
    expect(find.text('Napi jegyzet'), findsOneWidget);
    expect(
      find.byKey(const Key('reflection-title')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('title stays editable through the IME layout and is saved', (
    tester,
  ) async {
    final controller = await open(tester);
    await tester.tap(find.text('Tovább'));
    await tester.pumpAndSettle();
    final title = find.byKey(const Key('reflection-title'));
    expect(title, findsOneWidget);
    await tester.tap(title);
    await tester.enterText(title, 'Egy fontos nap');
    final titleController = tester.widget<TextField>(title).controller!;
    titleController.value = titleController.value.copyWith(
      selection: const TextSelection.collapsed(offset: 5),
      composing: const TextRange(start: 4, end: 10),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 130);
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    await capture(tester, 'title-focus');
    expect(title, findsOneWidget);
    expect(tester.widget<TextField>(title).controller!.text, 'Egy fontos nap');
    expect(tester.widget<TextField>(title).controller, same(titleController));
    expect(titleController.selection, const TextSelection.collapsed(offset: 5));
    expect(titleController.value.composing, const TextRange(start: 4, end: 10));
    expect(tester.widget<TextField>(title).focusNode!.hasFocus, isTrue);
    expect(find.text('Kész'), findsOneWidget);
    expect(
      tester
          .widget<IgnorePointer>(
            find.byKey(const Key('editor-rail-input-guard')),
          )
          .ignoring,
      isTrue,
    );
    final editor = tester.widget<quill.QuillEditor>(
      find.byType(quill.QuillEditor),
    );
    editor.focusNode.requestFocus();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IgnorePointer>(
            find.byKey(const Key('editor-rail-input-guard')),
          )
          .ignoring,
      isFalse,
    );
    await tester.tap(find.text('Kész'));
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    await capture(tester, 'title-normal');
    await controller.idle;
    expect(controller.entry!.title, 'Egy fontos nap');
    expect(tester.widget<TextField>(title).controller!.text, 'Egy fontos nap');
    expect(tester.takeException(), isNull);
  });

  testWidgets('whitespace title returns to the default and a long title fits', (
    tester,
  ) async {
    final controller = await open(tester);
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tovább'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tovább'));
    await tester.pumpAndSettle();
    final title = find.byKey(const Key('reflection-title'));
    await tester.enterText(title, 'Egy nagyon hosszú cím ' * 10);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(title, '   ');
    await tester.tap(find.text('Kész'));
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    await controller.idle;
    expect(controller.entry!.title, isEmpty);
    expect(tester.widget<TextField>(title).controller!.text, isEmpty);
    expect(find.text('Napi jegyzet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'IME focus view removes full-page actions without remounting editor',
    (tester) async {
      final controller = await open(tester);
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      final state = tester.state(find.byType(quill.QuillEditor));
      editor.controller.replaceText(
        0,
        0,
        'Saját jegyzet',
        const TextSelection.collapsed(offset: 5),
      );
      editor.focusNode.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 130);
      await tester.pump();
      await capture(tester, 'ime-1');
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      await capture(tester, 'ime-2');
      expect(find.text('Kész'), findsOneWidget);
      expect(find.byKey(const Key('reflection-step-1')), findsNothing);
      expect(find.text('Adj egy kérdést'), findsNothing);
      expect(find.text('Mentés és tovább').hitTestable(), findsNothing);
      expect(find.byKey(const Key('editor-rail')), findsOneWidget);
      expect(tester.state(find.byType(quill.QuillEditor)), same(state));
      await tester.tap(find.text('Kész'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 130);
      await tester.pump();
      await capture(tester, 'ime-3');
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await capture(tester, 'ime-4');
      expect(controller.step, 1);
      expect(controller.entry!.text, 'Saját jegyzet');
      expect(find.text('Mentés és tovább'), findsOneWidget);
      expect(tester.state(find.byType(quill.QuillEditor)), same(state));
      expect(tester.takeException(), isNull);
    },
  );
}
