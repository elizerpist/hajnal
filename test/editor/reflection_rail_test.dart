import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/domain/editor_document.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';

void main() {
  void viewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget screen(
    HajnalEditorController editor, {
    double inset = 240,
    Stream<double?>? nativeInsets,
    ValueChanged<EditorDocument>? onChanged,
  }) => HajnalImeInsets(
    stream: nativeInsets,
    child: MaterialApp(
      localizationsDelegates: const [quill.FlutterQuillLocalizations.delegate],
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(320, 640),
          textScaler: const TextScaler.linear(1.5),
          viewInsets: EdgeInsets.only(bottom: inset),
        ),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: HajnalEditorHost(
            controller: editor,
            keyboardOnlyRail: true,
            railLeading: const Text('A railbe nem kerül mikrofon'),
            child: HajnalEditor(
              controller: editor,
              expands: true,
              onChanged: onChanged ?? (_) {},
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('reflection rail follows the IME rather than editor focus', (
    tester,
  ) async {
    viewport(tester);
    final editor = HajnalEditorController(EditorDocument.open(null, 'szöveg'));
    addTearDown(editor.dispose);
    await tester.pumpWidget(screen(editor, inset: 0));
    editor.focusNode.requestFocus();
    await tester.pump();
    expect(editor.focusNode.hasFocus, isTrue);
    expect(find.byKey(const Key('editor-rail')), findsNothing);

    await tester.pumpWidget(screen(editor));
    await tester.pump();
    expect(find.byTooltip('Félkövér').hitTestable(), findsOneWidget);
    expect(find.text('Aa'), findsNothing);
    expect(find.text('A railbe nem kerül mikrofon'), findsNothing);
    expect(tester.getRect(find.byKey(const Key('editor-rail'))).bottom, 400);

    await tester.pumpWidget(screen(editor, inset: 0));
    await tester.pump();
    expect(editor.focusNode.hasFocus, isTrue);
    expect(find.byKey(const Key('editor-rail')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'both color targets share an accessible palette above the tools',
    (tester) async {
      viewport(tester);
      final semantics = tester.ensureSemantics();
      final editor = HajnalEditorController(
        EditorDocument.open(null, 'színes szöveg'),
      );
      addTearDown(editor.dispose);
      EditorDocument? saved;
      await tester.pumpWidget(
        screen(editor, onChanged: (value) => saved = value),
      );
      editor.focusNode.requestFocus();
      await tester.pump();
      final field = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      final document = field.controller.document;
      const selection = TextSelection(baseOffset: 0, extentOffset: 6);
      field.controller.updateSelection(selection, quill.ChangeSource.local);
      await tester.pump();

      await tester.ensureVisible(find.byTooltip('Betűszín'));
      await tester.tap(find.byTooltip('Betűszín'));
      await tester.pump();
      final palette = find.byKey(const Key('editor-color-palette'));
      final tools = find.byKey(const Key('editor-format-tools'));
      expect(palette, findsOneWidget);
      expect(tester.getRect(palette).bottom, tester.getRect(tools).top);
      expect(tester.getRect(tools).bottom, 400);
      expect(
        tester
            .widget<ListView>(
              find.byKey(const Key('editor-color-palette-options')),
            )
            .scrollDirection,
        Axis.horizontal,
      );
      expect(find.text('Lila'), findsNothing);
      expect(
        tester.getSemantics(find.byKey(const Key('editor-color-Lila'))).label,
        'Lila',
      );
      await tester.ensureVisible(find.byKey(const Key('editor-color-Lila')));
      await tester.tap(find.byKey(const Key('editor-color-Lila')));
      await tester.pump();
      expect(saved!.json, contains('"color":"#6549C3"'));
      expect(field.controller.document, same(document));
      expect(field.controller.selection, selection);
      expect(editor.focusNode.hasFocus, isTrue);

      await tester.tap(find.byTooltip('Betűszín'));
      await tester.pump();
      expect(
        tester
            .getSemantics(find.byKey(const Key('editor-color-Lila')))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      await tester.ensureVisible(find.byTooltip('Kiemelőszín'));
      await tester.tap(find.byTooltip('Kiemelőszín'));
      await tester.pump();
      expect(palette, findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('editor-color-Sárga')));
      await tester.tap(find.byKey(const Key('editor-color-Sárga')));
      await tester.pump();
      expect(saved!.json, contains('"background":"#FFE082"'));
      expect(saved!.json, contains('"color":"#6549C3"'));
      expect(field.controller.selection, selection);
      expect(editor.focusNode.hasFocus, isTrue);

      await tester.tap(find.byTooltip('Kiemelőszín'));
      await tester.pump();
      await tester.tap(find.byTooltip('Színpaletta bezárása'));
      await tester.pump();
      expect(palette, findsNothing);
      expect(field.controller.selection, selection);
      expect(editor.focusNode.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  testWidgets('palette closes with IME and cannot return on the next opening', (
    tester,
  ) async {
    viewport(tester);
    final editor = HajnalEditorController(EditorDocument.open(null, 'szöveg'));
    addTearDown(editor.dispose);
    await tester.pumpWidget(screen(editor));
    editor.focusNode.requestFocus();
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('Betűszín'));
    await tester.tap(find.byTooltip('Betűszín'));
    await tester.pump();
    expect(find.byKey(const Key('editor-color-palette')), findsOneWidget);
    await tester.pumpWidget(screen(editor, inset: 0));
    await tester.pump();
    expect(find.byKey(const Key('editor-color-palette')), findsNothing);
    await tester.pumpWidget(screen(editor));
    await tester.pump();
    expect(find.byKey(const Key('editor-color-palette')), findsNothing);
    expect(find.byTooltip('Félkövér'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('native IME samples remain the only effective geometry owner', (
    tester,
  ) async {
    viewport(tester);
    final insets = StreamController<double?>();
    addTearDown(insets.close);
    final editor = HajnalEditorController(EditorDocument.open(null, 'szöveg'));
    addTearDown(editor.dispose);
    await tester.pumpWidget(screen(editor, nativeInsets: insets.stream));
    editor.focusNode.requestFocus();
    await tester.pump();
    insets.add(120);
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(find.byKey(const Key('editor-rail'))).bottom, 520);
    insets.add(0);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('editor-rail')), findsNothing);
    insets.add(null);
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(find.byKey(const Key('editor-rail'))).bottom, 400);
    expect(editor.focusNode.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing the editor owner clears the open color palette', (
    tester,
  ) async {
    viewport(tester);
    final writing = HajnalEditorController(EditorDocument.open(null, 'írás'));
    final note = HajnalEditorController(
      EditorDocument.open(null, 'megjegyzés'),
    );
    addTearDown(writing.dispose);
    addTearDown(note.dispose);
    await tester.pumpWidget(screen(writing));
    writing.focusNode.requestFocus();
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('Betűszín'));
    await tester.tap(find.byTooltip('Betűszín'));
    await tester.pump();
    expect(find.byKey(const Key('editor-color-palette')), findsOneWidget);

    await tester.pumpWidget(screen(note));
    await tester.pump();
    expect(find.byKey(const Key('editor-color-palette')), findsNothing);
    expect(
      tester
          .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
          .controller
          .document
          .toPlainText(),
      'megjegyzés\n',
    );
    expect(tester.takeException(), isNull);
  });
}
