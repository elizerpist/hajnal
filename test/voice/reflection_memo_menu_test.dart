import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide VoiceMemo;
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/theme/domain/style_roles.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/presentation/voice_memos.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/voice_memos.dart';
import '../reflection/reflection_widget_test.dart' show MemoryReflection;
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;

void main() {
  testWidgets(
    'reflection adapter persists rename and reopens its current title',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final db = HajnalDatabase(NativeDatabase.memory());
      final reflections = ReflectionRepository(db, PracticeRepository(db));
      final memos = VoiceRepository(db, reflections.afterVoiceDeletion);
      final id = 'a' * 32;
      final platform = FakePlatform();
      final voice = VoiceCoordinator(memos, platform);
      final controller = ReflectionController(reflections, voice: voice);
      await tester.runAsync(() async {
        final period = await RecoveryRepository(
          db,
        ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
        final entry = await reflections.open(period.id, DateTime(2026, 1, 2));
        await memos.createPendingFor(
          id,
          VoiceOwner.reflection(entry.id),
          DateTime.utc(2026),
        );
        await memos.confirmStarted(id);
        await memos.markReady(id, const VoiceMedia(Duration(seconds: 24), 512));
        await controller.openById(entry.id);
      });
      final owner = VoiceOwner.reflection(controller.entry!.id);
      Future<void> show() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: Scaffold(
              body: VoiceMemosSection(
                controller: controller,
                reflectionId: owner.id,
                compact: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show();
      await tester.tap(find.byTooltip('Hangmemó 1 menüje'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Átnevezés'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField),
        '  Megőrzött esti hangmemó  ',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Mentés'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await memos
            .watchOwner(owner)
            .firstWhere(
              (items) => items.single.displayTitle == 'Megőrzött esti hangmemó',
            )
            .timeout(const Duration(seconds: 5));
        await controller.idle;
      });
      await tester.pumpAndSettle();
      expect(find.text('Megőrzött esti hangmemó'), findsOneWidget);
      expect(controller.entry!.completed, isFalse);
      await tester.pumpWidget(const SizedBox());
      await show();
      expect(find.text('Megőrzött esti hangmemó'), findsOneWidget);
      await tester.tap(find.byTooltip('Hangmemó lejátszása'));
      await tester.pumpAndSettle();
      expect(voice.playingId, id);
      expect(platform.plays, 1);
      await tester.tap(find.byTooltip('Hangmemó 1 menüje'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Átnevezés'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(find.byType(TextFormField)).initialValue,
        'Megőrzött esti hangmemó',
      );
      await tester.tap(find.text('Mégse'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      // Drain Drift's deferred stream-cache removal in the widget test clock.
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await controller.idle;
        controller.dispose();
        await voice.close();
        await db.close();
      });
    },
  );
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
      var fail = false;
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
                if (fail) throw StateError('disk');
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
      fail = true;
      await tester.tap(find.byTooltip('Hangmemó 1 menüje'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Átnevezés'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Sikertelen név');
      await tester.tap(find.text('Mentés'));
      await tester.pumpAndSettle();
      expect(
        find.text('Az átnevezés nem sikerült. Próbáld újra.'),
        findsOneWidget,
      );
      expect(renamedTitle, 'Jegyzet estére');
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
  testWidgets(
    'reflection memo uses the normal opaque mood card and anchored menu',
    (tester) async {
      if (Platform.environment['HAJNAL_V4_CAPTURE'] == '1') {
        await (FontLoader(
          'Roboto',
        )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      }
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final memos = FakeStore();
      memos.ready['a' * 32] = VoiceMemo(
        id: 'a' * 32,
        owner: const VoiceOwner.reflection(1),
        createdAt: DateTime.utc(2026),
        duration: const Duration(seconds: 24),
        byteLength: 256,
      );
      final voice = VoiceCoordinator(memos, FakePlatform());
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('voice-capture'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: hajnalTheme(),
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomRight,
                child: VoiceMemosPanel(
                  voice: voice,
                  owner: const VoiceOwner.reflection(1),
                  compact: true,
                  saving: false,
                  start: () async {},
                  stop: () async {},
                  play: (_) async {},
                  remove: (_) async => true,
                  recover: () async {},
                  rename: (_, _) async => true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = tester.widget<Container>(
        find.byKey(const Key('voice-memo-card')),
      );
      final decoration = card.decoration! as BoxDecoration;
      final style = HajnalStyle.of(
        tester.element(find.byType(VoiceMemosPanel)),
      );
      expect(decoration, style.card(CardRole.small));
      expect(decoration.color!.a, 1);
      expect(decoration.gradient, isNull);
      Future<void> capture(String name) async {
        if (Platform.environment['HAJNAL_V4_CAPTURE'] != '1') return;
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('voice-capture')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final directory = Directory('evidence/napi-reflexio-v4');
          await directory.create(recursive: true);
          await File(
            '${directory.path}/$name.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      await capture('voice-card');
      await tester.tap(find.byTooltip('Hangmemó 1 menüje'));
      await tester.pumpAndSettle();
      await capture('voice-popup');
      expect(find.byType(PopupMenuDivider), findsOneWidget);
      expect(find.text('Átnevezés').hitTestable(), findsOneWidget);
      expect(find.text('Törlés').hitTestable(), findsOneWidget);
      final rename = tester.getRect(find.text('Átnevezés'));
      final delete = tester.getRect(find.text('Törlés'));
      expect(rename.left, greaterThanOrEqualTo(0));
      expect(rename.right, lessThanOrEqualTo(320));
      expect(delete.bottom, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(voice.close);
    },
  );
}
