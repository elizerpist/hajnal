import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import '../voice/voice_coordinator_test.dart' show FakeStore, FakePlatform;
import 'reflection_widget_test.dart' show MemoryReflection;

class TrackedReflection extends MemoryReflection {
  int finishes = 0;
  Completer<void>? gate;
  @override
  Future<void> saveDraft(ReflectionEntry value) async {
    await gate?.future;
    await super.saveDraft(value);
  }

  @override
  Future<void> finish(ReflectionEntry value) async {
    finishes++;
    await super.finish(value);
  }
}

void main() {
  Future<(ReflectionController, TrackedReflection)> open(
    WidgetTester tester, {
    bool practice = true,
    VoiceCoordinator? voice,
  }) async {
    final store = TrackedReflection();
    store.entry = ReflectionEntry(
      id: 1,
      periodId: 1,
      date: DateTime(2026, 11, 5),
      snapshot: practice
          ? const PracticeSnapshot(
              title: 'Nemet mondani',
              text: 'Határt húzok.',
            )
          : null,
    );
    final c = ReflectionController(store, voice: voice);
    await c.open(1, store.entry.date);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: ReflectionPage(controller: c),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() async {
      store.gate?.complete();
      store.gate = null;
      await tester.pumpWidget(const SizedBox());
      await c.idle;
      c.dispose();
      await store.enabled.close();
    });
    return (c, store);
  }

  testWidgets(
    'segments navigate 1-3-2-1-3 and preserve dated draft and editor',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final (c, store) = await open(tester);
      await tester.tap(find.text('Jó volt'));
      await tester.tap(find.byKey(const Key('reflection-step-2')));
      await tester.pumpAndSettle();
      expect(c.step, 2);
      await tester.tap(find.text('Megpróbáltam alkalmazni.'));
      await tester.tap(find.byKey(const Key('reflection-step-1')));
      await tester.pumpAndSettle();
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      final state = tester.state(find.byType(quill.QuillEditor));
      editor.controller.replaceText(
        0,
        0,
        'Megőrzött mondat',
        const TextSelection(baseOffset: 0, extentOffset: 9),
      );
      editor.controller.formatSelection(quill.Attribute.bold);
      await tester.pump();
      final document = editor.controller.document;
      final selection = editor.controller.selection;
      for (final i in [0, 2, 1]) {
        await tester.tap(find.byKey(Key('reflection-step-$i')));
        await tester.pumpAndSettle();
        expect(c.step, i);
      }
      expect(tester.state(find.byType(quill.QuillEditor)), same(state));
      expect(
        tester
            .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
            .controller
            .document,
        same(document),
      );
      expect(editor.controller.selection, selection);
      expect(c.entry!.mood, 5);
      expect(c.entry!.observation, 'attempted');
      expect(c.entry!.date, DateTime(2026, 11, 5));
      expect(c.entry!.textDocument, contains('bold'));
      await c.flush();
      expect(store.entry.completed, isFalse);
      expect(store.finishes, 0);
      await tester.tap(find.byKey(const Key('reflection-step-2')));
      await tester.tap(find.byKey(const Key('reflection-step-2')));
      await tester.pumpAndSettle();
      expect(c.step, 2);
      expect(store.finishes, 0);
      for (var i = 0; i < 3; i++) {
        expect(
          tester.getSize(find.byKey(Key('reflection-step-$i'))).height,
          greaterThanOrEqualTo(48),
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unavailable practice remains labelled and cannot be selected', (
    tester,
  ) async {
    final (c, _) = await open(tester, practice: false);
    final segment = find.byKey(const Key('reflection-step-2'));
    expect(segment, findsOneWidget);
    await tester.tap(segment);
    await tester.pump();
    expect(c.step, 0);
    expect(
      find.bySemanticsLabel(RegExp('Gyakorlat.*nem érhető el')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('active recording blocks segment changes and retains draft', (
    tester,
  ) async {
    final voice = VoiceCoordinator(FakeStore(), FakePlatform());
    addTearDown(voice.dispose);
    final (c, store) = await open(tester, voice: voice);
    await tester.tap(find.byKey(const Key('reflection-step-1')));
    await tester.pumpAndSettle();
    await c.startVoice();
    await tester.pump();
    expect(voice.recording, isTrue);
    await tester.tap(find.byKey(const Key('reflection-step-2')));
    await tester.pump();
    expect(c.step, 1);
    expect(find.textContaining('Előbb állítsd le'), findsOneWidget);
    expect(store.finishes, 0);
    await c.stopVoice();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact memo exposes its three-dot context menu', (
    tester,
  ) async {
    final memos = FakeStore();
    memos.ready['a' * 32] = VoiceMemo(
      id: 'a' * 32,
      owner: const VoiceOwner.reflection(1),
      createdAt: DateTime.utc(2026),
      duration: const Duration(seconds: 24),
      byteLength: 256,
    );
    final voice = VoiceCoordinator(memos, FakePlatform());
    addTearDown(voice.dispose);
    final (c, _) = await open(tester, voice: voice);
    c.move(1);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hangmemó 1 menüje'), findsOneWidget);
    await tester.tap(find.byTooltip('Hangmemó 1 menüje'));
    await tester.pumpAndSettle();
    expect(find.text('Átnevezés'), findsOneWidget);
    expect(find.text('Törlés'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('writing has a lower CTA and keyboard-only direct formatting', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.resetViewInsets);
    final memos = FakeStore();
    memos.ready['a' * 32] = VoiceMemo(
      id: 'a' * 32,
      owner: const VoiceOwner.reflection(1),
      createdAt: DateTime.utc(2026),
      duration: const Duration(seconds: 24),
      byteLength: 256,
    );
    final voice = VoiceCoordinator(memos, FakePlatform());
    addTearDown(voice.dispose);
    final (c, _) = await open(tester, voice: voice);
    c.move(1);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('editor-rail')), findsNothing);
    final q = tester.widget<quill.QuillEditor>(find.byType(quill.QuillEditor));
    q.focusNode.requestFocus();
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Félkövér'), findsOneWidget);
    expect(find.text('Aa'), findsNothing);
    final rail = tester.getRect(find.byKey(const Key('editor-rail')));
    await Scrollable.ensureVisible(
      tester.element(find.widgetWithText(TextButton, 'Kihagyom')),
      alignment: 1,
    );
    await tester.pumpAndSettle();
    final cta = tester.getRect(find.text('Mentés és tovább'));
    expect(cta.bottom, lessThan(rail.top));
    expect(cta.top, greaterThan(tester.getRect(find.byType(HajnalEditor)).top));
    final longText = List.generate(
      40,
      (i) => 'Ez a saját $i. sorom.',
    ).join('\n');
    q.controller.replaceText(
      0,
      0,
      longText,
      TextSelection.collapsed(offset: longText.length),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Betűszín'));
    await tester.tap(find.byTooltip('Betűszín'));
    await tester.pumpAndSettle();
    final palette = tester.getRect(
      find.byKey(const Key('editor-color-palette')),
    );
    final tools = tester.getRect(find.byKey(const Key('editor-format-tools')));
    final fab = tester.getRect(find.byType(FloatingActionButton));
    final editor = tester.getRect(find.byType(quill.QuillEditor));
    final render = q.config.editorKey!.currentState!.renderEditor;
    final localCaret = render.getLocalRectForCaret(
      q.controller.selection.extent,
    );
    final caret = localCaret.shift(render.localToGlobal(Offset.zero));
    expect(palette.bottom, lessThanOrEqualTo(tools.top));
    expect(caret.bottom, lessThanOrEqualTo(editor.bottom));
    expect(caret.bottom, lessThanOrEqualTo(palette.top));
    expect(caret.top, greaterThanOrEqualTo(editor.top));
    expect(caret.overlaps(fab), isFalse);
    expect(fab.overlaps(editor), isFalse);
    // Short viewports scroll whole controls; the fixed palette/rail never cover them.
    await Scrollable.ensureVisible(
      tester.element(find.widgetWithText(TextButton, 'Kihagyom')),
      alignment: 1,
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const Key('reflection-primary-action'))).bottom,
      lessThanOrEqualTo(palette.top),
    );
    expect(
      tester.getRect(find.byType(FloatingActionButton)).bottom,
      lessThanOrEqualTo(
        tester.getRect(find.byKey(const Key('reflection-primary-action'))).top,
      ),
    );
    expect(find.byTooltip('Hangmemó rögzítése').hitTestable(), findsOneWidget);
    expect(find.text('Mentés és tovább').hitTestable(), findsOneWidget);
    expect(find.text('Hangmemó 1'), findsOneWidget);
    expect(q.focusNode.hasFocus, isTrue);
    expect(q.controller.selection.extentOffset, longText.length);
    expect(c.entry!.text, longText);
    expect(tester.takeException(), isNull);
  });
}
