import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import 'reflection_widget_test.dart' show MemoryReflection;

class RetryPractice extends MemoryReflection {
  bool fail = true;
  @override
  Future<ReflectionPracticeView> loadPractice(int id) async {
    if (fail) throw StateError('synthetic query failure');
    return super.loadPractice(id);
  }
}

void main() {
  final destination =
      Platform.environment['HAJNAL_REFLECTION_V4_PRACTICE_CAPTURE'];
  final boundary = GlobalKey();
  Future<void> capture(WidgetTester tester, String name) async {
    if (destination == null) return;
    await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(destination).create(recursive: true);
      await File(
        '$destination/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets('practice query failure has retry, true empty can finish', (
    tester,
  ) async {
    final store = RetryPractice()..useActive(null);
    final c = ReflectionController(store);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await c.close();
      c.dispose();
      await store.enabled.close();
    });
    await c.open(1, DateTime.now());
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          theme: hajnalTheme(),
          home: ReflectionPage(controller: c),
        ),
      ),
    );
    await c.navigateTo(2);
    await tester.pumpAndSettle();
    expect(
      find.text('A gyakorlat nem tölthető be. Próbáld újra.').hitTestable(),
      findsOneWidget,
    );
    expect(find.text('Nincs aktív gyakorlatod.'), findsNothing);
    store.fail = false;
    await tester.tap(find.text('Újrapróbálás'));
    await tester.pumpAndSettle();
    expect(find.text('Nincs aktív gyakorlatod.').hitTestable(), findsOneWidget);
    expect(find.text('Befejezés').hitTestable(), findsOneWidget);
    expect(c.entry!.completed, isFalse);
  });
  testWidgets(
    'active B and legacy A are separate; historical page has no live controls',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      if (destination != null) {
        await tester.runAsync(() async {
          final font = FontLoader('Roboto')
            ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
          final icons = FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
          await font.load();
          await icons.load();
        });
      }
      final store = MemoryReflection();
      store.entry = store.entry.copyWith(
        snapshot: const PracticeSnapshot(title: 'Old A', text: 'Old question'),
        observation: 'attempted',
        note: 'Old answer',
      );
      store.useActive(
        const PracticeSnapshot(title: 'Current B', text: 'Current question'),
      );
      final c = ReflectionController(store);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await c.close();
        c.dispose();
        await store.enabled.close();
      });
      await c.open(1, DateTime.now());
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            theme: hajnalTheme(),
            home: ReflectionPage(controller: c),
          ),
        ),
      );
      await c.navigateTo(2);
      await tester.pumpAndSettle();
      expect(find.text('Current B'), findsOneWidget);
      expect(find.text('Old A'), findsOneWidget);
      expect(find.text('Old answer', findRichText: true), findsOneWidget);
      expect(c.practiceAnswer!.observation, isNull);
      expect(
        find.byKey(const Key('reflection-observation-attempted')),
        findsOneWidget,
      );
      await capture(tester, 'practice-live-legacy');
      store.live = false;
      await c.navigateTo(1);
      await c.navigateTo(2);
      await tester.pumpAndSettle();
      expect(find.text('Ezt gyakoroltam'), findsOneWidget);
      expect(find.text('Old A'), findsOneWidget);
      expect(find.text('Old answer', findRichText: true), findsOneWidget);
      expect(find.text('Current B'), findsNothing);
      await capture(tester, 'practice-history');
      expect(
        find.byKey(const Key('reflection-observation-attempted')),
        findsNothing,
      );
    },
  );
  testWidgets(
    'saved A and B render separately and returning A restores its own answer',
    (tester) async {
      final store = MemoryReflection()
        ..useActive(
          const PracticeSnapshot(title: 'Card A', text: 'Question A'),
        );
      final a = store.activeCard!;
      final now = DateTime.now();
      final b = PracticeCard(
        id: 2,
        title: 'Card B',
        text: 'Question B',
        status: 'active',
        createdAt: now,
        updatedAt: now,
      );
      store.answers[1] = const ReflectionPracticeAnswer(
        reflectionId: 1,
        cardId: 1,
        title: 'Card A',
        cardText: 'Question A',
        observation: 'attempted',
        note: 'Answer A',
      );
      store.answers[2] = const ReflectionPracticeAnswer(
        reflectionId: 1,
        cardId: 2,
        title: 'Card B',
        cardText: 'Question B',
        observation: 'remembered',
        note: 'Answer B',
      );
      store.activeCard = b;
      final c = ReflectionController(store);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await c.close();
        c.dispose();
        await store.enabled.close();
      });
      await c.openById(1);
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: ReflectionPage(controller: c),
        ),
      );
      await c.navigateTo(2);
      await tester.pumpAndSettle();
      expect(c.practiceAnswer!.cardId, 2);
      expect(c.practiceAnswer!.observation, 'remembered');
      for (final text in ['Card A', 'Card B', 'Answer A', 'Answer B']) {
        expect(find.text(text, findRichText: true), findsOneWidget);
      }
      store.activeCard = a;
      await c.navigateTo(1);
      await c.navigateTo(2);
      await tester.pumpAndSettle();
      expect(c.practiceAnswer!.cardId, 1);
      expect(c.practiceAnswer!.observation, 'attempted');
      for (final text in ['Card A', 'Card B', 'Answer A', 'Answer B']) {
        expect(find.text(text, findRichText: true), findsOneWidget);
      }
      expect(store.entry.completed, isFalse);
    },
  );
}
