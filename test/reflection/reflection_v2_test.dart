import '../editor/ime_fixture.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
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
    store.useActive(store.entry.snapshot);
    final c = ReflectionController(store, voice: voice);
    await c.open(1, store.entry.date);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: withImeTarget(ReflectionPage(controller: c), 240),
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
    'swipes preserve dated draft, editor and selection across pages',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final (c, store) = await open(tester);
      Future<void> goTo(int target) async {
        for (var attempt = 0; attempt < 3 && c.step != target; attempt++) {
          final forward = c.step < target;
          await tester.dragFrom(
            Offset(forward ? 320 : 90, 175),
            Offset(forward ? -220 : 220, 0),
          );
          await tester.pumpAndSettle();
        }
        expect(c.step, target);
      }

      await tester.tap(find.text('Jó volt'));
      await goTo(2);
      expect(c.step, 2);
      await tester.tap(find.text('Sikerült alkalmaznom'));
      await goTo(1);
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor).hitTestable(),
      );
      final state = tester.state(find.byType(quill.QuillEditor).hitTestable());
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
        await goTo(i);
        expect(c.step, i);
      }
      expect(
        tester.state(find.byType(quill.QuillEditor).hitTestable()),
        same(state),
      );
      expect(
        tester
            .widget<quill.QuillEditor>(
              find.byType(quill.QuillEditor).hitTestable(),
            )
            .controller
            .document,
        same(document),
      );
      expect(editor.controller.selection, selection);
      expect(c.entry!.mood, 5);
      expect(c.practiceAnswer!.observation, 'applied');
      expect(c.entry!.date, DateTime(2026, 11, 5));
      expect(c.entry!.textDocument, contains('bold'));
      await c.flush();
      expect(store.entry.completed, isFalse);
      expect(store.finishes, 0);
      await goTo(2);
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

  testWidgets('indicator taps do not navigate when there is no practice', (
    tester,
  ) async {
    final (c, _) = await open(tester, practice: false);
    await tester.tap(find.byKey(const Key('reflection-step-2')));
    await tester.pump();
    expect(c.step, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('active recording blocks swipes and retains draft', (
    tester,
  ) async {
    final voice = VoiceCoordinator(FakeStore(), FakePlatform());
    addTearDown(voice.dispose);
    final (c, store) = await open(tester, voice: voice);
    await tester.tap(find.text('Tovább'));
    await tester.pumpAndSettle();
    await c.startVoice();
    await tester.pump();
    expect(voice.recording, isTrue);
    await tester.dragFrom(const Offset(320, 175), const Offset(-220, 0));
    await tester.pump();
    expect(c.step, 1);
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

  testWidgets(
    'writing focus hides lower controls and keeps keyboard-only formatting',
    (tester) async {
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
      expect(find.byKey(const Key('editor-rail')).hitTestable(), findsNothing);
      final q = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      q.focusNode.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Félkövér'), findsOneWidget);
      expect(find.text('Aa'), findsNothing);
      expect(find.text('Mentés és tovább').hitTestable(), findsNothing);
      expect(find.text('Kihagyom').hitTestable(), findsNothing);
      expect(find.byTooltip('Hangmemó rögzítése'), findsNothing);
      expect(find.text('Hangmemó 1'), findsNothing);
      expect(find.text('Kész'), findsOneWidget);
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
      final tools = tester.getRect(
        find.byKey(const Key('editor-format-tools')),
      );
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
      expect(find.text('Mentés és tovább'), findsNothing);
      expect(find.byTooltip('Hangmemó rögzítése'), findsNothing);
      expect(find.text('Hangmemó 1'), findsNothing);
      expect(q.focusNode.hasFocus, isTrue);
      expect(q.controller.selection.extentOffset, longText.length);
      expect(c.entry!.text, longText);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('recording stop remains reachable in keyboard focus view', (
    tester,
  ) async {
    addTearDown(tester.view.resetViewInsets);
    final voice = VoiceCoordinator(FakeStore(), FakePlatform());
    addTearDown(voice.dispose);
    final (c, _) = await open(tester, voice: voice);
    await tester.tap(find.text('Tovább'));
    await tester.pumpAndSettle();
    await c.startVoice();
    await tester.pump();
    final editor = tester.widget<quill.QuillEditor>(
      find.byType(quill.QuillEditor),
    );
    editor.focusNode.requestFocus();
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pumpAndSettle();
    expect(
      find.byTooltip('Hangmemó rögzítésének leállítása').hitTestable(),
      findsOneWidget,
    );
    expect(find.text('Kész'), findsOneWidget);
    await tester.tap(find.byTooltip('Hangmemó rögzítésének leállítása'));
    await tester.pumpAndSettle();
    expect(voice.recording, isFalse);
    expect(c.step, 1);
    expect(tester.takeException(), isNull);
  });
}
