import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/presentation/starter_question_row.dart';
import 'package:hajnal/core/editor/presentation/full_page_writing_shell.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/presentation/practice_snapshot_surface.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart'
    show PracticeAnswerRequired;
import '../editor/writing_visual_fixture.dart';
import 'reflection_widget_test.dart' show MemoryReflection;

Future<ReflectionController> _open(
  WidgetTester tester,
  MemoryReflection store,
  int step,
) async {
  tester.view.physicalSize = const Size(412, 892);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await loadWritingVisualFonts(tester);
  final controller = ReflectionController(store);
  await controller.open(1, DateTime.now());
  await controller.navigateTo(step);
  await tester.pumpWidget(
    MaterialApp(
      theme: hajnalTheme(),
      home: ReflectionPage(controller: controller),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    await store.enabled.close();
  });
  return controller;
}

void main() {
  testWidgets(
    'reflection uses the same inline starter without changing writing',
    (tester) async {
      final store = MemoryReflection();
      final controller = await _open(tester, store, 1);
      await tester.tap(find.text('Adj egy kérdést'));
      await tester.pump();
      expect(find.byType(StarterQuestionRow), findsOneWidget);
      final row = tester.widget<StarterQuestionRow>(
        find.byType(StarterQuestionRow),
      );
      expect(
        tester.getCenter(find.text(row.text)).dy,
        tester.getCenter(find.byTooltip('Másik kérdés')).dy,
      );
      await tester.tap(find.byTooltip('Másik kérdés'));
      await tester.pump();
      expect(
        tester.widget<StarterQuestionRow>(find.byType(StarterQuestionRow)).text,
        isNot(row.text),
      );
      expect(controller.entry!.text, isEmpty);
      await tester.tap(find.byTooltip('Kérdés elrejtése'));
      await tester.pump();
      expect(find.text('Adj egy kérdést'), findsOneWidget);
      expect(controller.entry!.text, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'long practice body scrolls to last line and still pages horizontally',
    (tester) async {
      final store = MemoryReflection()
        ..useActive(
          PracticeSnapshot(
            title: 'Hosszú gyakorlat',
            text:
                '${List.generate(80, (i) => 'Gyakorlat sora $i').join('\n')}\nUtolsó sor',
          ),
        );
      final controller = await _open(tester, store, 2);
      final snapshot = find.byType(PracticeSnapshotSurface);
      final bodyScroll = find.descendant(
        of: snapshot,
        matching: find.byType(SingleChildScrollView),
      );
      expect(bodyScroll, findsOneWidget);
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: bodyScroll, matching: find.byType(Scrollable)),
          )
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
      final titleY = tester.getTopLeft(find.text('Hosszú gyakorlat')).dy;
      await tester.drag(bodyScroll, const Offset(0, -4000));
      await tester.pumpAndSettle();
      expect(position.extentAfter, closeTo(0, 1e-9));
      expect(tester.getTopLeft(find.text('Hosszú gyakorlat')).dy, titleY);
      expect(controller.step, 2);
      await tester.dragFrom(tester.getCenter(bodyScroll), const Offset(270, 0));
      await tester.pumpAndSettle();
      expect(controller.step, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('not applied hides writing and applied blank cannot finish', (
    tester,
  ) async {
    final store = MemoryReflection()
      ..useActive(
        const PracticeSnapshot(
          title: 'Saját gyakorlat',
          text: 'Egyszerű mondat.',
        ),
      );
    final controller = await _open(tester, store, 2);
    controller.updatePractice(
      controller.practiceAnswer!.copyWith(
        observation: 'not_applied',
        note: 'Megőrzött privát piszkozat',
      ),
    );
    await controller.flush();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reflection-practice-editor')), findsNothing);
    controller.updatePractice(
      controller.practiceAnswer!.copyWith(observation: 'applied', note: '  '),
    );
    await controller.flush();
    await tester.pumpAndSettle();
    expect(find.text('Hogyan sikerült alkalmaznod?'), findsOneWidget);
    final primary = tester.widget<WritingPrimaryAction>(
      find.byKey(const Key('reflection-primary-action')),
    );
    expect(primary.onPressed, isNull);
    expect(await controller.finish(), isFalse);
    expect(controller.error, isA<PracticeAnswerRequired>());
    expect(store.entry.completed, isFalse);
    controller.updatePractice(
      controller.practiceAnswer!.copyWith(note: 'Megálltam és figyeltem.'),
    );
    await controller.flush();
    await tester.pumpAndSettle();
    expect(controller.practiceCompletionAllowed, isTrue);
    expect(
      tester
          .widget<WritingPrimaryAction>(
            find.byKey(const Key('reflection-primary-action')),
          )
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });
}
