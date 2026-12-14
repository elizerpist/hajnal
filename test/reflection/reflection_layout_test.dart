import '../editor/ime_fixture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/theme/domain/style_roles.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import 'reflection_widget_test.dart' show MemoryReflection;

void main() {
  Future<ReflectionController> open(
    WidgetTester tester, {
    String note = '',
  }) async {
    final store = MemoryReflection();
    store.entry = ReflectionEntry(
      id: 1,
      periodId: 1,
      date: DateTime(2026, 12, 12),
      snapshot: const PracticeSnapshot(
        title: 'Nemet mondani',
        text: 'Határt húzok.',
      ),
      note: note,
    );
    store.useActive(store.entry.snapshot);
    if (store.entry.note.isNotEmpty) {
      store.answers[1] = ReflectionPracticeAnswer(
        reflectionId: 1,
        cardId: 1,
        title: store.entry.snapshot!.title,
        cardText: store.entry.snapshot!.text,
        note: store.entry.note,
      );
      store.entry = store.entry.copyWith(note: '');
    }
    final controller = ReflectionController(store);
    await controller.open(1, store.entry.date);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await store.enabled.close();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: withImeTarget(ReflectionPage(controller: controller), 240),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('moods are equal height full-width rows with a selection shape', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = await open(tester);
    final rects = [
      for (var i = 1; i <= 5; i++)
        tester.getRect(find.byKey(ValueKey('reflection-mood-$i'))),
    ];
    expect(rects.map((r) => r.height).toSet(), hasLength(1));
    expect(rects.every((r) => r.width > 330), isTrue);
    expect(rects[1].top, greaterThan(rects[0].bottom));
    await tester.tapAt(rects[2].centerRight - const Offset(12, 0));
    await tester.pump();
    expect(c.entry!.mood, 3);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'optional prompts never alter document selection or legacy prompt',
    (tester) async {
      final c = await open(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      expect(find.text('Adj egy kérdést'), findsOneWidget);
      expect(
        find.text('Melyik pillanathoz térsz vissza fejben?'),
        findsNothing,
      );
      final editor = tester
          .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
          .controller;
      editor.replaceText(
        0,
        0,
        'Saját mondat',
        const TextSelection.collapsed(offset: 5),
      );
      await tester.pump();
      final document = editor.document;
      final selection = editor.selection;
      final savedDocument = c.entry!.textDocument;
      await tester.tap(find.text('Adj egy kérdést'));
      await tester.pump();
      expect(
        find.text('Melyik pillanathoz térsz vissza fejben?'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Másik kérdés'));
      await tester.pump();
      expect(find.text('Mi segített ma akár csak egy kicsit?'), findsOneWidget);
      await tester.tap(find.byTooltip('Kérdés elrejtése'));
      await tester.pump();
      expect(editor.document, same(document));
      expect(editor.selection, selection);
      expect(c.entry!.textDocument, savedDocument);
      expect(c.entry!.prompt, 'best');
    },
  );

  testWidgets('practice note is optional and existing note opens unchanged', (
    tester,
  ) async {
    final c = await open(tester, note: 'Meglévő jegyzet');
    c.move(2);
    await tester.pumpAndSettle();
    expect(find.text('Mai gyakorlat'), findsOneWidget);
    expect(find.text('Nemet mondani'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Nemet mondani')).style,
      HajnalStyle.of(
        tester.element(find.byType(ReflectionPage)),
      ).text(TextRole.cardTitle),
    );
    expect(find.byType(HajnalEditor), findsOneWidget);
    expect(find.text('Meglévő jegyzet', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Megpróbáltam alkalmazni.'));
    await tester.pump();
    expect(c.practiceAnswer!.observation, 'attempted');
    expect(c.practiceAnswer!.note, 'Meglévő jegyzet');
  });

  testWidgets(
    'empty practice note only opens on request; all skips stay empty',
    (tester) async {
      final c = await open(tester);
      await tester.scrollUntilVisible(
        find.text('Kihagyom'),
        180,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kihagyom'));
      await tester.pumpAndSettle();
      expect(c.step, 1);
      expect(find.text('Napi jegyzet'), findsOneWidget);
      await tester.tap(find.text('Mentés és tovább'));
      await tester.pumpAndSettle();
      expect(c.step, 2);
      expect(find.byType(HajnalEditor), findsNothing);
      await tester.ensureVisible(find.text('Hozzáfűzök valamit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hozzáfűzök valamit'));
      await tester.pumpAndSettle();
      expect(find.byType(HajnalEditor), findsOneWidget);
      expect(c.entry!.hasContent, isFalse);
      await tester.scrollUntilVisible(
        find.text('Kihagyom'),
        180,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kihagyom'));
      await tester.pumpAndSettle();
      expect(c.entry!.hasContent, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('long writing stays scrollable above IME and fixed rail at 150%', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.resetViewInsets);
    final c = await open(tester);
    await tester.scrollUntilVisible(
      find.text('Tovább'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tovább'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reflection-date')), findsOneWidget);
    final originalState = tester.state(find.byType(quill.QuillEditor));
    final editorWidget = tester.widget<quill.QuillEditor>(
      find.byType(quill.QuillEditor),
    );
    final editor = editorWidget.controller;
    editorWidget.focusNode.requestFocus();
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pumpAndSettle();
    expect(find.text('Kihagyom').hitTestable(), findsNothing);
    expect(find.text('Mentés és tovább').hitTestable(), findsNothing);
    expect(find.text('Adj egy kérdést'), findsNothing);
    final longText = List.generate(
      40,
      (i) => 'Ez a saját $i. sorom.',
    ).join('\n');
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: '$longText\n',
        selection: TextSelection.collapsed(offset: longText.length),
      ),
    );
    await tester.pumpAndSettle();
    expect(c.entry!.text, longText);
    final rail = tester.getRect(find.byKey(const Key('editor-rail')));
    expect(rail.bottom, lessThanOrEqualTo(400));
    expect(
      editorWidget.scrollController.position.maxScrollExtent,
      greaterThan(0),
    );
    final editorRect = tester.getRect(find.byType(quill.QuillEditor));
    // The editor's visible viewport ends above the rail; Quill owns caret scrolling.
    final render = editorWidget.config.editorKey!.currentState!.renderEditor;
    final caret = render.localToGlobal(
      render.getLocalRectForCaret(editor.selection.extent).bottomLeft,
    );
    expect(caret.dy, lessThan(rail.top));
    expect(caret.dy, greaterThan(editorRect.top));
    expect(editor.selection.extentOffset, longText.length);
    expect(tester.state(find.byType(quill.QuillEditor)), same(originalState));
    final document = editor.document;
    final selection = editor.selection;
    editorWidget.focusNode.unfocus();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('editor-rail')).hitTestable(), findsNothing);
    expect(find.text('Mentés és tovább'), findsOneWidget);
    for (final finder in [
      find.text('Adj egy kérdést'),
      find.byTooltip('Másik kérdés'),
      find.byTooltip('Kérdés elrejtése'),
    ]) {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      final viewport = Scrollable.of(tester.element(finder)).position;
      expect(
        finder.hitTestable(),
        findsOneWidget,
        reason:
            'control=${tester.getRect(finder)} viewport=${viewport.viewportDimension} offset=${viewport.pixels}/${viewport.maxScrollExtent} editor=${tester.getRect(find.byType(quill.QuillEditor))}',
      );
      await tester.tap(finder);
      await tester.pumpAndSettle();
      expect(editor.document, same(document));
      expect(editor.selection, selection);
      expect(tester.state(find.byType(quill.QuillEditor)), same(originalState));
    }
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
  });
}
