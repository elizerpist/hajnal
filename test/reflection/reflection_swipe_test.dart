import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

import '../voice/voice_coordinator_test.dart' show FakePlatform, FakeStore;
import 'reflection_widget_test.dart' show MemoryReflection;

class _Store extends MemoryReflection {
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
  Future<(ReflectionController, _Store)> open(
    WidgetTester tester, {
    bool active = true,
    VoiceCoordinator? voice,
  }) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _Store();
    store.entry = ReflectionEntry(
      id: 1,
      periodId: 1,
      date: DateTime(2026, 11, 5),
      snapshot: active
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
        home: ReflectionPage(controller: c),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() async {
      if (store.gate != null && !store.gate!.isCompleted) {
        store.gate!.complete();
      }
      await tester.pumpWidget(const SizedBox());
      await c.idle;
      c.dispose();
      await store.enabled.close();
    });
    return (c, store);
  }

  Future<void> swipe(WidgetTester tester, double distance) async {
    await tester.dragFrom(const Offset(320, 175), Offset(distance, 0));
    await tester.pumpAndSettle();
  }

  Future<void> expectPractice(WidgetTester tester) async {
    expect(find.text('Nemet mondani').hitTestable(), findsOneWidget);
    expect(find.text('Határt húzok.').hitTestable(), findsOneWidget);
    expect(find.text('Sikerült alkalmaznom').hitTestable(), findsOneWidget);
    expect(find.text('Ma nem alkalmaztam').hitTestable(), findsOneWidget);
    expect(find.text('Befejezés').hitTestable(), findsOneWidget);
  }

  testWidgets(
    'one swipe changes one page; practice and answer survive back and forth',
    (tester) async {
      final (c, store) = await open(tester);
      await tester.tap(find.text('Jó volt'));
      await tester.pumpAndSettle();
      await swipe(tester, -250);
      expect(c.step, 1);
      expect(find.text('Napi jegyzet'), findsOneWidget);
      expect(
        find.byKey(const Key('reflection-title')).hitTestable(),
        findsOneWidget,
      );
      await swipe(tester, -250);
      expect(c.step, 2);
      await expectPractice(tester);
      expect(c.practiceAnswer!.observation, isNull);
      await tester.tap(find.text('Sikerült alkalmaznom'));
      await tester.pumpAndSettle();
      await swipe(tester, 250);
      expect(c.step, 1);
      await swipe(tester, -250);
      expect(c.step, 2);
      await expectPractice(tester);
      expect(c.practiceAnswer!.observation, 'applied');
      expect(c.entry!.date, DateTime(2026, 11, 5));
      expect(c.entry!.mood, 5);
      expect(store.finishes, 0);
      expect(store.entry.completed, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('existing CTA also opens the actual active practice', (
    tester,
  ) async {
    final (c, store) = await open(tester);
    await tester.tap(find.text('Tovább'));
    await tester.pumpAndSettle();
    expect(c.step, 1);
    await tester.tap(find.text('Mentés és tovább'));
    await tester.pumpAndSettle();
    expect(c.step, 2);
    await expectPractice(tester);
    expect(store.finishes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no practice cards opens a clear skippable page with finish', (
    tester,
  ) async {
    final (c, store) = await open(tester, active: false);
    await swipe(tester, -250);
    await swipe(tester, -250);
    expect(c.step, 2);
    expect(
      find
          .text('Még nincs gyakorlatkártyád. Ezt a lépést kihagyhatod.')
          .hitTestable(),
      findsOneWidget,
    );
    expect(find.text('Befejezés').hitTestable(), findsOneWidget);
    expect(find.text('Gyakorlás').hitTestable(), findsOneWidget);
    expect(store.finishes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('progress marks have no tap or semantics button action', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final (c, _) = await open(tester);
    for (var i = 0; i < 3; i++) {
      final mark = find.byKey(Key('reflection-step-$i'));
      expect(mark, findsOneWidget);
      final node = tester.getSemantics(mark);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      expect(node.flagsCollection.isButton, isFalse);
      await tester.tap(mark);
      await tester.pump();
      expect(c.step, 0);
    }
    semantics.dispose();
  });

  testWidgets('recording and a pending write block swipe', (tester) async {
    final voice = VoiceCoordinator(FakeStore(), FakePlatform());
    addTearDown(voice.dispose);
    final (c, store) = await open(tester, voice: voice);
    await swipe(tester, -250);
    await c.startVoice();
    await tester.pump();
    expect(voice.recording, isTrue);
    await swipe(tester, -250);
    expect(c.step, 1);
    await c.stopVoice();
    await tester.pumpAndSettle();
    store.gate = Completer<void>();
    c.update(c.entry!.copyWith(text: 'Piszkozat'));
    final flush = c.flush();
    await tester.pump();
    await swipe(tester, -250);
    expect(c.step, 1);
    store.gate!.complete();
    await flush;
    store.gate = null;
    await tester.pumpAndSettle();
    await swipe(tester, -250);
    expect(c.step, 2);
    expect(c.entry!.text, 'Piszkozat');
    expect(store.finishes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('vertical drag scrolls instead of changing pages', (
    tester,
  ) async {
    final (c, _) = await open(tester);
    tester.view.physicalSize = const Size(320, 400);
    await tester.pumpAndSettle();
    final first = find.byKey(const ValueKey('reflection-mood-1'));
    final initialY = tester.getTopLeft(first).dy;
    await tester.dragFrom(const Offset(250, 300), const Offset(8, -150));
    await tester.pumpAndSettle();
    expect(c.step, 0);
    expect(tester.getTopLeft(first).dy, lessThan(initialY));
    expect(tester.takeException(), isNull);
  });

  testWidgets('long press text selection and formatting remain usable', (
    tester,
  ) async {
    final (c, _) = await open(tester);
    addTearDown(tester.view.resetViewInsets);
    await swipe(tester, -250);
    expect(c.step, 1);
    final editor = tester.widget<quill.QuillEditor>(
      find.byType(quill.QuillEditor),
    );
    const value = 'Kijelölhető saját gondolat';
    editor.controller.replaceText(
      0,
      0,
      value,
      const TextSelection.collapsed(offset: 0),
    );
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byType(quill.QuillEditor));
    final gesture = await tester.startGesture(
      Offset(rect.left + 45, rect.top + 16),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(c.step, 1);
    expect(editor.controller.selection.isCollapsed, isFalse);
    editor.focusNode.requestFocus();
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Félkövér'));
    await tester.tap(find.byTooltip('Félkövér'));
    await tester.pumpAndSettle();
    expect(c.step, 1);
    expect(c.entry!.text, value);
    expect(c.entry!.textDocument, contains('"bold":true'));
    expect(tester.takeException(), isNull);
  });
}
