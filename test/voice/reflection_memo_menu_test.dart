import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/presentation/voice_memos.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/voice_memos.dart';
import '../reflection/reflection_widget_test.dart' show MemoryReflection;
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;

void main() {
  testWidgets('compact memo menu retains guarded delete and legacy name', (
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
    var removes = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Scaffold(
          body: VoiceMemosPanel(
            voice: voice,
            owner: const VoiceOwner.reflection(1),
            compact: true,
            saving: false,
            start: () async {},
            stop: () async {},
            play: (_) async {},
            remove: (_) async {
              removes++;
              return true;
            },
            recover: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hangmemó 1'), findsOneWidget);
    expect(find.text('0:24'), findsOneWidget);
    expect(find.byTooltip('Hangmemó 1 törlése'), findsNothing);
    await tester.tap(find.byTooltip('Hangmemó 1 menüje'));
    await tester.pumpAndSettle();
    expect(find.text('Átnevezés'), findsOneWidget);
    await tester.tap(find.text('Törlés'));
    await tester.pumpAndSettle();
    expect(find.text('Hangmemó törlése?'), findsOneWidget);
    expect(removes, 0);
    await tester.tap(find.text('Mégse'));
    await tester.pumpAndSettle();
    expect(removes, 0);
    await tester.tap(find.byTooltip('Hangmemó 1 menüje'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Törlés'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Törlés'));
    await tester.pumpAndSettle();
    expect(removes, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(voice.close);
  });

  testWidgets('reflection microphone is a labelled floating start and stop', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final platform = FakePlatform();
    final memos = FakeStore();
    final voice = VoiceCoordinator(memos, platform, newId: () => 'a' * 32);
    final store = MemoryReflection();
    final controller = ReflectionController(store, voice: voice);
    await controller.open(1, store.entry.date);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Scaffold(body: ReflectionVoiceButton(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byType(FloatingActionButton);
    expect(button, findsOneWidget);
    expect(tester.getSize(button), const Size(56, 56));
    await tester.tap(find.byTooltip('Hangmemó rögzítése'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(voice.recording, isTrue);
    expect(find.byTooltip('Hangmemó rögzítésének leállítása'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Hangmemó felvétel folyamatban, 0:00')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Hangmemó rögzítésének leállítása'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(voice.recording, isFalse);
    expect(platform.starts, 1);
    expect(platform.stops, 1);
    expect(memos.ready.length, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    await tester.runAsync(voice.close);
    await store.enabled.close();
    semantics.dispose();
  });

  testWidgets(
    'rename forwards a trimmed display title and rejects empty input',
    (tester) async {
      final memos = FakeStore();
      final id = 'a' * 32;
      memos.ready[id] = VoiceMemo(
        id: id,
        owner: const VoiceOwner.reflection(1),
        createdAt: DateTime.utc(2026),
        duration: const Duration(seconds: 24),
        byteLength: 256,
      );
      final voice = VoiceCoordinator(memos, FakePlatform());
      String? renamedId;
      String? renamedTitle;
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: VoiceMemosPanel(
              voice: voice,
              owner: const VoiceOwner.reflection(1),
              compact: true,
              saving: false,
              start: () async {},
              stop: () async {},
              play: (_) async {},
              remove: (_) async => false,
              recover: () async {},
              rename: (memoId, title) async {
                renamedId = memoId;
                renamedTitle = title;
                return true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Hangmemó 1 menüje'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Átnevezés'));
      await tester.pumpAndSettle();
      expect(find.text('Hangmemó átnevezése'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(find.byType(TextFormField)).initialValue,
        'Hangmemó 1',
      );
      await tester.enterText(find.byType(TextFormField), '  ');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Mentés'))
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextFormField), '  Jegyzet estére  ');
      await tester.pump();
      await tester.tap(find.text('Mentés'));
      await tester.pumpAndSettle();
      expect(renamedId, id);
      expect(renamedTitle, 'Jegyzet estére');
      expect(memos.ready.keys, [id]);
      expect(memos.cleanup, isEmpty);
      expect(memos.pendingItems, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(voice.close);
    },
  );

  testWidgets('shared recording button keeps its nonfloating default', (
    tester,
  ) async {
    final voice = VoiceCoordinator(FakeStore(), FakePlatform());
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Scaffold(
          body: VoiceMemoRecordButton(
            voice: voice,
            saving: false,
            start: () async {},
            stop: () async {},
          ),
        ),
      ),
    );
    expect(find.text('Hangmemó'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(voice.close);
  });
}
