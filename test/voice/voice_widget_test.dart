import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import 'package:hajnal/features/reflection/presentation/voice_memos.dart';
import '../reflection/reflection_widget_test.dart' show MemoryReflection;
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;

class BlockingDeleteStore extends FakeStore {
  final gate = Completer<void>();
  @override
  Future<bool> removeMemo(String id, int reflectionId) async {
    await gate.future;
    return super.removeMemo(id, reflectionId);
  }
}

class RetryDeleteStore extends FakeStore {
  bool fail = true;
  @override
  Future<bool> removeMemo(String id, int reflectionId) async {
    if (fail) throw StateError('Temporary failure');
    return super.removeMemo(id, reflectionId);
  }
}

void main() {
  testWidgets(
    'reflection shows saved memos and disables actions while recording',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = FakeStore();
      final now = DateTime.utc(2026);
      store.ready['a' * 32] = VoiceMemo(
        id: 'a' * 32,
        reflectionId: 1,
        createdAt: now,
        duration: const Duration(seconds: 24),
        byteLength: 10,
      );
      store.ready['b' * 32] = VoiceMemo(
        id: 'b' * 32,
        reflectionId: 1,
        createdAt: now,
        duration: const Duration(seconds: 68),
        byteLength: 10,
      );
      final audio = VoiceCoordinator(
        store,
        FakePlatform(),
        newId: () => 'c' * 32,
      );
      final reflection = MemoryReflection();
      final controller = ReflectionController(reflection, voice: audio);
      await controller.open(1, reflection.entry.date);
      controller.move(1);
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: ReflectionPage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Új felvétel'));
      await tester.pumpAndSettle();
      expect(find.text('Hangmemó 1'), findsOneWidget);
      expect(find.text('Hangmemó 2'), findsOneWidget);
      expect(find.text('0:24'), findsOneWidget);
      expect(find.text('1:08'), findsOneWidget);
      await tester.tap(find.text('Új felvétel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Felvétel folyamatban'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find
                  .byWidgetPredicate(
                    (w) =>
                        w is IconButton && w.tooltip == 'Hangmemó lejátszása',
                  )
                  .first,
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Mentés'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Leállítás'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.recording, isFalse);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await tester.pumpAndSettle();
      await tester.runAsync(audio.close);
      await reflection.enabled.close();
    },
  );
  testWidgets('voice controls remain reachable at large text size', (
    tester,
  ) async {
    final store = FakeStore();
    final now = DateTime.utc(2026);
    store.ready['a' * 32] = VoiceMemo(
      id: 'a' * 32,
      reflectionId: 1,
      createdAt: now,
      duration: const Duration(minutes: 12, seconds: 34),
      byteLength: 10,
    );
    final audio = VoiceCoordinator(
      store,
      FakePlatform(),
      newId: () => 'b' * 32,
    );
    final reflection = MemoryReflection();
    final controller = ReflectionController(reflection, voice: audio);
    await controller.open(1, reflection.entry.date);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(3)),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 172,
                child: SingleChildScrollView(
                  child: VoiceMemosSection(
                    controller: controller,
                    reflectionId: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.runAsync(() => audio.start(1));
    await tester.pump();
    expect(find.text('Leállítás'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.runAsync(audio.stop);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    await tester.runAsync(audio.close);
    await reflection.enabled.close();
  });
  testWidgets(
    'deletion flushes text and prevents new input until it finishes',
    (tester) async {
      final store = BlockingDeleteStore();
      final id = 'a' * 32;
      store.ready[id] = VoiceMemo(
        id: id,
        reflectionId: 1,
        createdAt: DateTime.utc(2026),
        duration: const Duration(seconds: 4),
        byteLength: 10,
      );
      final audio = VoiceCoordinator(store, FakePlatform());
      final reflection = MemoryReflection();
      final controller = ReflectionController(reflection, voice: audio);
      await controller.open(1, reflection.entry.date);
      controller.move(1);
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: ReflectionPage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(HajnalEditor));
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Megmarad a szöveg\n',
          selection: TextSelection.collapsed(offset: 17),
        ),
      );
      await tester.pump();
      final delete = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Hangmemó 1 törlése',
      );
      await tester.ensureVisible(delete);
      await tester.pumpAndSettle();
      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Törlés'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.saving, isTrue);
      expect(
        tester
            .widget<HajnalEditor>(find.byType(HajnalEditor))
            .controller
            .focusNode
            .hasFocus,
        isFalse,
      );
      final barrier = find.ancestor(
        of: find.byType(HajnalEditor),
        matching: find.byType(AbsorbPointer),
      );
      expect(
        tester.widgetList<AbsorbPointer>(barrier).any((w) => w.absorbing),
        isTrue,
      );
      expect(reflection.entry.text, 'Megmarad a szöveg');
      store.gate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.saving, isFalse);
      expect(controller.entry!.text, 'Megmarad a szöveg');
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await tester.pumpAndSettle();
      await tester.runAsync(audio.close);
      await reflection.enabled.close();
    },
  );
  test('a successful deletion retry clears the previous error', () async {
    final store = RetryDeleteStore();
    final id = 'a' * 32;
    store.ready[id] = VoiceMemo(
      id: id,
      reflectionId: 1,
      createdAt: DateTime.utc(2026),
      duration: const Duration(seconds: 4),
      byteLength: 10,
    );
    final audio = VoiceCoordinator(store, FakePlatform());
    final reflection = MemoryReflection();
    final controller = ReflectionController(reflection, voice: audio);
    await controller.open(1, reflection.entry.date);
    expect(await controller.deleteVoice(id), isFalse);
    expect(controller.error, isNotNull);
    store.fail = false;
    expect(await controller.deleteVoice(id), isTrue);
    expect(controller.error, isNull);
    controller.dispose();
    await audio.close();
    await reflection.enabled.close();
  });
}
