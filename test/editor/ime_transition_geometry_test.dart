import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/domain/editor_document.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';

void main() {
  testWidgets(
    'native intermediate closure exits below safe area without remount',
    (tester) async {
      tester.view.physicalSize = const Size(640, 1280);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final samples = StreamController<double?>();
      final editor = HajnalEditorController(EditorDocument.open(null, 'minta'));
      addTearDown(samples.close);
      addTearDown(editor.dispose);
      await tester.pumpWidget(
        HajnalImeInsets(
          stream: samples.stream,
          child: MaterialApp(
            localizationsDelegates: const [
              quill.FlutterQuillLocalizations.delegate,
            ],
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                viewInsets: EdgeInsets.only(bottom: 240),
                viewPadding: EdgeInsets.only(bottom: 30),
                disableAnimations: true,
              ),
              child: Scaffold(
                resizeToAvoidBottomInset: false,
                body: HajnalEditorHost(
                  controller: editor,
                  keyboardOnlyRail: true,
                  child: HajnalEditor(
                    controller: editor,
                    expands: true,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      editor.focusNode.requestFocus();
      await tester.pump();
      final rail = find.byKey(const Key('editor-rail'));
      final field = find.byType(quill.QuillEditor);
      final railElement = tester.element(rail);
      final editorState = tester.state(field);
      final controller = tester.widget<quill.QuillEditor>(field).controller;
      controller.updateSelection(
        const TextSelection.collapsed(offset: 2),
        quill.ChangeSource.local,
      );
      final positions = <double>[];
      for (final physical in [480.0, 240.0, 104.0, 40.0, 4.0, 0.0]) {
        samples.add(physical);
        await tester.pump();
        await tester.pump();
        expect(tester.element(rail), same(railElement));
        expect(tester.state(field), same(editorState));
        expect(controller.selection.extentOffset, 2);
        final transition = HajnalImeVisibility.transitionOf(
          tester.element(field),
        );
        expect(transition.inset, physical / 2);
        expect(transition.progress, closeTo(physical / 480, .0001));
        positions.add(tester.getTopLeft(rail).dy);
      }
      expect(positions, orderedEquals([...positions]..sort()));
      expect(positions.first, 348);
      expect(positions.last, 640);
      expect(positions[4], greaterThan(630));
      expect(find.byTooltip('Félkövér').hitTestable(), findsNothing);
      final guard = tester.widget<IgnorePointer>(
        find.byKey(const Key('editor-rail-input-guard')),
      );
      expect(guard.ignoring, isTrue);
      expect(find.bySemanticsLabel('Félkövér'), findsNothing);
      samples.add(120);
      await tester.pump();
      await tester.pump();
      expect(tester.getTopLeft(rail).dy, lessThan(positions.last));
      expect(find.byTooltip('Félkövér').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
  testWidgets(
    'Flutter metrics share logical samples and preserve the child on reversal',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final editor = HajnalEditorController(EditorDocument.open(null, 'minta'));
      addTearDown(editor.dispose);
      late HajnalImeTransition transition;
      Widget screen(double inset) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(400, 800),
            viewInsets: EdgeInsets.only(bottom: inset),
            viewPadding: const EdgeInsets.only(bottom: 34),
          ),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: HajnalEditorHost(
              controller: editor,
              keyboardOnlyRail: true,
              child: Builder(
                builder: (context) {
                  transition = HajnalImeVisibility.transitionOf(context);
                  return const SizedBox(key: Key('ime-stable-child'));
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(screen(0));
      final child = tester.element(find.byKey(const Key('ime-stable-child')));
      final rail = tester.element(find.byKey(const Key('editor-rail')));
      expect(transition.phase, HajnalImePhase.closed);
      for (final inset in [20.0, 80.0, 160.0, 240.0]) {
        await tester.pumpWidget(screen(inset));
        expect(transition.inset, inset);
        expect(transition.phase, HajnalImePhase.opening);
        expect(
          tester.element(find.byKey(const Key('ime-stable-child'))),
          same(child),
        );
        expect(
          tester.element(find.byKey(const Key('editor-rail'))),
          same(rail),
        );
      }
      await tester.pump();
      expect(transition.phase, HajnalImePhase.opening);
      expect(transition.progress, 0);
      await tester.pumpWidget(screen(120));
      expect(transition.phase, HajnalImePhase.closing);
      expect(transition.progress, 0);
      await tester.pumpWidget(screen(180));
      expect(transition.phase, HajnalImePhase.opening);
      expect(transition.progress, 0);
      await tester.pumpWidget(screen(0));
      expect(transition.phase, HajnalImePhase.closed);
      expect(transition.progress, 0);
      expect(tester.getTopLeft(find.byKey(const Key('editor-rail'))).dy, 800);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unchanged closing metrics never become a synthetic endpoint', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final editor = HajnalEditorController(EditorDocument.open(null, 'minta'));
    addTearDown(editor.dispose);
    late HajnalImeTransition transition;
    Widget screen(double inset) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 800),
          viewInsets: EdgeInsets.only(bottom: inset),
        ),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: HajnalEditorHost(
            controller: editor,
            keyboardOnlyRail: true,
            child: Builder(
              builder: (context) {
                transition = HajnalImeVisibility.transitionOf(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(screen(240));
    expect(transition.phase, HajnalImePhase.open);
    await tester.pumpWidget(screen(120));
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump();
      await tester.pumpWidget(screen(120));
      await tester.pump();
      expect(transition.phase, HajnalImePhase.closing);
      expect(transition.progress, .5);
    }
    await tester.pumpWidget(screen(180));
    expect(transition.phase, HajnalImePhase.opening);
    expect(transition.progress, .75);
    await tester.pumpWidget(screen(0));
    expect(transition.phase, HajnalImePhase.closed);
    expect(transition.progress, 0);
  });
  testWidgets(
    'UIKit completion settles real Flutter metrics and preserves close reversal',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final completions = StreamController<double?>();
      addTearDown(completions.close);
      final editor = HajnalEditorController(EditorDocument.open(null, 'minta'));
      addTearDown(editor.dispose);
      late HajnalImeTransition transition;
      Widget screen(double inset) => HajnalImeInsets(
        stream: completions.stream,
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(400, 800),
              viewInsets: EdgeInsets.only(bottom: inset),
            ),
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: HajnalEditorHost(
                controller: editor,
                keyboardOnlyRail: true,
                child: Builder(
                  builder: (context) {
                    transition = HajnalImeVisibility.transitionOf(context);
                    return const SizedBox();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(screen(0));
      await tester.pumpWidget(screen(20));
      expect(transition.phase, HajnalImePhase.opening);
      expect(transition.progress, 0);
      await tester.pumpWidget(screen(240));
      expect(transition.inset, 240);
      expect(transition.phase, HajnalImePhase.opening);
      completions.add(null);
      await tester.pump();
      await tester.pump();
      expect(transition.phase, HajnalImePhase.open);
      expect(transition.progress, 1);
      expect(transition.inset, 240);
      await tester.pumpWidget(screen(120));
      for (var frame = 0; frame < 5; frame++) {
        await tester.pumpWidget(screen(120));
        await tester.pump();
        expect(transition.phase, HajnalImePhase.closing);
        expect(transition.progress, .5);
      }
      await tester.pumpWidget(screen(180));
      expect(transition.phase, HajnalImePhase.opening);
      expect(transition.progress, .75);
      await tester.pumpWidget(screen(0));
      completions.add(null);
      await tester.pump();
      await tester.pump();
      expect(transition.phase, HajnalImePhase.closed);
      expect(transition.progress, 0);
      // The following opening reuses the measured extent until UIKit completes it.
      await tester.pumpWidget(screen(24));
      expect(transition.phase, HajnalImePhase.opening);
      expect(transition.progress, .1);
      expect(tester.takeException(), isNull);
    },
  );
}
