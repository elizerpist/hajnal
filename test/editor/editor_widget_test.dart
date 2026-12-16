import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:hajnal/core/editor/domain/editor_document.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';

void main() {
  test('Android input wire preserves a downstream selection range', () {
    TextEditingValue echo(TextSelection selection) =>
        TextEditingValue.fromJSON({
          'text': 'Synthetic input\n',
          'selectionBase': selection.baseOffset,
          'selectionExtent': selection.extentOffset,
          'composingBase': -1,
          'composingExtent': -1,
        });
    const range = TextSelection(baseOffset: 2, extentOffset: 6);
    expect(echo(range).selection, range);
    const tappedLineEnd = TextSelection.collapsed(
      offset: 6,
      affinity: TextAffinity.upstream,
    );
    expect(echo(tappedLineEnd).selection.baseOffset, 6);
    expect(echo(tappedLineEnd).selection.affinity, TextAffinity.downstream);
  });

  testWidgets(
    'protected legacy document keeps recording available without formatting',
    (tester) async {
      final editor = HajnalEditorController(
        EditorDocument.open('{bad json', 'Meglévő szöveg'),
      );
      addTearDown(editor.dispose);
      var starts = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: Scaffold(
            body: HajnalEditorHost(
              controller: editor,
              compactRail: true,
              railLeading: TextButton(
                onPressed: () => starts++,
                child: const Text('Hangmemó'),
              ),
              child: HajnalEditor(
                controller: editor,
                expands: true,
                onChanged: (_) => fail('Protected document changed'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Hangmemó').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Hangmemó'));
      expect(starts, 1);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Aa'))
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'expanded editor fills its bounded height without changing defaults',
    (tester) async {
      final editor = HajnalEditorController(
        EditorDocument.open(null, 'szöveg'),
      );
      addTearDown(editor.dispose);
      Widget screen(bool expands) => MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: Scaffold(
          body: SizedBox(
            height: 450,
            child: HajnalEditor(
              controller: editor,
              expands: expands,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpWidget(screen(false));
      expect(
        tester
            .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
            .config
            .maxHeight,
        280,
      );
      await tester.pumpWidget(screen(true));
      expect(tester.getSize(find.byType(quill.QuillEditor)).height, 450);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact rail keeps fixed controls, editor and caret above one IME inset',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final editor = HajnalEditorController(
        EditorDocument.open(null, List.filled(40, 'Hosszú sor').join('\n')),
      );
      addTearDown(editor.dispose);
      Widget screen(double inset, double scale) => MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(320, 640),
            textScaler: TextScaler.linear(scale),
            viewInsets: EdgeInsets.only(bottom: inset),
          ),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: HajnalEditorHost(
              controller: editor,
              compactRail: true,
              railLeading: TextButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.mic_none),
                label: const Text('Hangmemó'),
              ),
              child: HajnalEditor(
                controller: editor,
                expands: true,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(screen(0, 1.5));
      expect(find.text('Hangmemó').hitTestable(), findsOneWidget);
      expect(find.text('Aa').hitTestable(), findsOneWidget);
      final state = tester.state(find.byType(quill.QuillEditor));
      final field = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      final document = field.controller.document;
      editor.focusNode.requestFocus();
      await tester.pump();
      field.controller.updateSelection(
        TextSelection.collapsed(offset: document.length - 1),
        quill.ChangeSource.local,
      );
      final selection = field.controller.selection;
      await tester.pumpWidget(screen(240, 1.5));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Aa'));
      await tester.pump();
      expect(find.byTooltip('Félkövér'), findsOneWidget);
      final tools = find.descendant(
        of: find.byKey(const Key('editor-rail')),
        matching: find.byType(ListView),
      );
      await tester.drag(tools, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Hangmemó').hitTestable(), findsOneWidget);
      expect(find.text('Aa').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Aa'));
      await tester.pump();
      expect(tester.state(find.byType(quill.QuillEditor)), same(state));
      expect(field.controller.document, same(document));
      expect(field.controller.selection, selection);
      expect(editor.focusNode.hasFocus, isTrue);
      final rail = tester.getRect(find.byKey(const Key('editor-rail')));
      expect(rail.bottom, 400);
      final render = field.config.editorKey!.currentState!.renderEditor;
      final caret = render.localToGlobal(
        render.getLocalRectForCaret(selection.extent).bottomLeft,
      );
      expect(caret.dy, lessThan(rail.top));
      expect(caret.dy, greaterThan(0));
      await tester.pumpWidget(screen(0, 3));
      await tester.pump();
      expect(find.text('Hangmemó').hitTestable(), findsOneWidget);
      expect(find.text('Aa').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('dock tracks each measured inset without double padding', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final editor = HajnalEditorController(EditorDocument.open(null, 'szöveg'));
    addTearDown(editor.dispose);
    for (final inset in [0.0, 40.0, 150.0, 260.0]) {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(400, 800),
              viewInsets: EdgeInsets.only(bottom: inset),
              viewPadding: const EdgeInsets.only(bottom: 20),
            ),
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: HajnalEditorHost(
                controller: editor,
                child: HajnalEditor(controller: editor, onChanged: (_) {}),
              ),
            ),
          ),
        ),
      );
      if (inset == 0) {
        editor.focusNode.requestFocus();
        await tester.pump();
      }
      final rail = tester.getRect(find.byKey(const Key('editor-rail')));
      expect(rail.bottom, 800 - (inset > 20 ? inset : 20));
    }
  });

  testWidgets('typing after bold stores formatted text and keeps focus', (
    tester,
  ) async {
    final editor = HajnalEditorController(EditorDocument.open(null, ''));
    EditorDocument? saved;
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: HajnalEditorHost(
            controller: editor,
            child: HajnalEditor(
              controller: editor,
              onChanged: (value) => saved = value,
            ),
          ),
        ),
      ),
    );
    editor.focusNode.requestFocus();
    await tester.pump();
    await tester.tap(find.byTooltip('Félkövér'));
    await tester.pump();
    expect(editor.focusNode.hasFocus, isTrue);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Árvíz 🌈\n',
        selection: TextSelection.collapsed(offset: 8),
      ),
    );
    await tester.pump();
    expect(saved?.plainText, 'Árvíz 🌈');
    expect(saved?.json, contains('"bold":true'));
  });

  testWidgets(
    'a selection ending at the next paragraph excludes that paragraph',
    (tester) async {
      final editor = HajnalEditorController(
        EditorDocument.open(null, 'első\nmásodik'),
      );
      EditorDocument? saved;
      addTearDown(editor.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: HajnalEditorHost(
              controller: editor,
              child: HajnalEditor(
                controller: editor,
                onChanged: (value) => saved = value,
              ),
            ),
          ),
        ),
      );
      editor.focusNode.requestFocus();
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'első\nmásodik\n',
          selection: TextSelection(baseOffset: 0, extentOffset: 5),
        ),
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Behúzás növelése'));
      await tester.pump();
      final ops = saved!.ops;
      expect(ops.where((op) => op['attributes']?['indent'] == 1).length, 1);
      expect(ops.last['attributes'], isNull);
    },
  );

  testWidgets('Android progress overrides metrics only while subscribed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    MockStreamHandlerEventSink? sink;
    var cancelled = false;
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('hu.elizerpist.hajnal/ime_insets'),
      MockStreamHandler.inline(
        onListen: (_, events) {
          sink = events;
        },
        onCancel: (_) {
          cancelled = true;
        },
      ),
    );
    final editor = HajnalEditorController(EditorDocument.open(null, 'szöveg'));
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      HajnalImeInsets(
        stream: const EventChannel(
          'hu.elizerpist.hajnal/ime_insets',
        ).receiveBroadcastStream().map((value) => (value as num?)?.toDouble()),
        child: MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 800),
              viewInsets: EdgeInsets.only(bottom: 220),
              viewPadding: EdgeInsets.only(bottom: 20),
            ),
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: HajnalEditorHost(
                controller: editor,
                child: HajnalEditor(controller: editor, onChanged: (_) {}),
              ),
            ),
          ),
        ),
      ),
    );
    editor.focusNode.requestFocus();
    await tester.pump();
    expect(sink, isNotNull);
    sink!.success(180);
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(find.byKey(const Key('editor-rail'))).bottom, 710);
    sink!.success(0);
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(find.byKey(const Key('editor-rail'))).bottom, 780);
    sink!.success(null);
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(find.byKey(const Key('editor-rail'))).bottom, 580);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(cancelled, isTrue);
  });

  testWidgets('list hierarchy is stored for every selected paragraph', (
    tester,
  ) async {
    final editor = HajnalEditorController(
      EditorDocument.open(null, 'első\nmásodik'),
    );
    EditorDocument? saved;
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: HajnalEditorHost(
            controller: editor,
            child: HajnalEditor(
              controller: editor,
              onChanged: (value) => saved = value,
            ),
          ),
        ),
      ),
    );
    editor.focusNode.requestFocus();
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'első\nmásodik\n',
        selection: TextSelection(baseOffset: 0, extentOffset: 12),
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Felsorolás'));
    await tester.pump();
    await tester.tap(find.byTooltip('Behúzás növelése'));
    await tester.pump();
    final lines = saved!.ops
        .where((op) => op['attributes']?['list'] == 'bullet')
        .toList();
    expect(lines.length, 2);
    expect(lines.every((op) => op['attributes']['indent'] == 1), isTrue);
    expect(EditorDocument.open(saved!.json, saved!.plainText).canEdit, isTrue);
    expect(editor.focusNode.hasFocus, isTrue);
  });

  testWidgets('selection color and size survive reopening', (tester) async {
    final editor = HajnalEditorController(
      EditorDocument.open(null, 'színes szöveg'),
    );
    EditorDocument? saved;
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: HajnalEditorHost(
            controller: editor,
            child: HajnalEditor(
              controller: editor,
              onChanged: (value) => saved = value,
            ),
          ),
        ),
      ),
    );
    editor.focusNode.requestFocus();
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'színes szöveg\n',
        selection: TextSelection(baseOffset: 0, extentOffset: 6),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('Betűszín'));
    await tester.tap(find.byTooltip('Betűszín'));
    await tester.pump();
    await tester.ensureVisible(find.text('Lila'));
    await tester.tap(find.text('Lila'));
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('Betűméret'));
    await tester.tap(find.byTooltip('Betűméret'));
    await tester.pump();
    await tester.ensureVisible(find.text('Nagy'));
    await tester.tap(find.text('Nagy'));
    await tester.pump();
    expect(saved!.json, contains('"color":"#6549C3"'));
    expect(saved!.json, contains('"size":"large"'));
    expect(EditorDocument.open(saved!.json, saved!.plainText).canEdit, isTrue);
    expect(editor.focusNode.hasFocus, isTrue);
  });

  testWidgets('inline formatting preserves selection and paragraph alignment', (
    tester,
  ) async {
    final editor = HajnalEditorController(
      EditorDocument.open(null, 'első\nmásodik'),
    );
    EditorDocument? saved;
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: HajnalEditorHost(
            controller: editor,
            child: HajnalEditor(
              controller: editor,
              onChanged: (value) => saved = value,
            ),
          ),
        ),
      ),
    );
    editor.focusNode.requestFocus();
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'első\nmásodik\n',
        selection: TextSelection(baseOffset: 0, extentOffset: 4),
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Dőlt'));
    await tester.tap(find.byTooltip('Aláhúzott'));
    await tester.pump();
    expect(
      tester
          .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
          .controller
          .selection,
      const TextSelection(baseOffset: 0, extentOffset: 4),
    );
    expect(saved!.json, contains('"italic":true'));
    expect(saved!.json, contains('"underline":true'));
    await tester.ensureVisible(find.byTooltip('Szövegigazítás'));
    await tester.tap(find.byTooltip('Szövegigazítás'));
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('Középre igazítás'));
    await tester.tap(find.byTooltip('Középre igazítás'));
    await tester.pump();
    expect(
      saved!.ops.where((op) => op['attributes']?['align'] == 'center').length,
      1,
    );
    expect(saved!.ops.last['attributes'], isNull);
  });

  testWidgets('caret remains visible when keyboard reduces the viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final editor = HajnalEditorController(EditorDocument.open(null, 'szöveg'));
    addTearDown(editor.dispose);
    Widget screen(double inset) => MaterialApp(
      localizationsDelegates: const [FlutterQuillLocalizations.delegate],
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 800),
          viewInsets: EdgeInsets.only(bottom: inset),
        ),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: HajnalEditorHost(
            controller: editor,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 850),
                  HajnalEditor(controller: editor, onChanged: (_) {}),
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(screen(0));
    editor.focusNode.requestFocus();
    await tester.pump();
    await tester.pump();
    await tester.pumpWidget(screen(260));
    await tester.pump();
    await tester.pump();
    final field = tester.widget<quill.QuillEditor>(
      find.byType(quill.QuillEditor),
    );
    final render = field.config.editorKey!.currentState!.renderEditor;
    final caret = render.localToGlobal(
      render.getLocalRectForCaret(field.controller.selection.extent).bottomLeft,
    );
    final railTop = tester.getTopLeft(find.byKey(const Key('editor-rail'))).dy;
    expect(caret.dy, lessThan(railTop));
    expect(caret.dy, greaterThan(0));
  });

  testWidgets('rail remains usable with large system text', (tester) async {
    tester.view.physicalSize = const Size(220, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final editor = HajnalEditorController(EditorDocument.open(null, 'szöveg'));
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(220, 320),
            textScaler: TextScaler.linear(3),
          ),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: HajnalEditorHost(
              controller: editor,
              child: SingleChildScrollView(
                child: HajnalEditor(controller: editor, onChanged: (_) {}),
              ),
            ),
          ),
        ),
      ),
    );
    editor.focusNode.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(find.byTooltip('Félkövér'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history reader restores formatting and cannot be edited', (
    tester,
  ) async {
    const document =
        '{"version":1,"format":"quill-delta","ops":[{"insert":"fontos","attributes":{"bold":true}},{"insert":"\\n"}]}';
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: const Scaffold(
          body: HajnalEditorReader(document: document, text: 'fontos'),
        ),
      ),
    );
    final field = tester.widget<quill.QuillEditor>(
      find.byType(quill.QuillEditor),
    );
    expect(field.controller.readOnly, isTrue);
    expect(
      field.controller.document.toDelta().toJson().first['attributes']['bold'],
      isTrue,
    );
  });
}
