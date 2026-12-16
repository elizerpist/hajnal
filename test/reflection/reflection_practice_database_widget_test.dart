import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

void main() {
  Future<void> settleNavigation(
    WidgetTester tester,
    ReflectionController controller,
  ) async {
    await tester.pump();
    await tester.runAsync(() async {
      for (var i = 0; i < 200 && controller.navigating; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(controller.navigating, isFalse);
  }

  for (final viaSwipe in [true, false]) {
    testWidgets(
      'real SQLite active practice opens from writing by ${viaSwipe ? 'swipe' : 'CTA'}',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final db = HajnalDatabase(NativeDatabase.memory());
        final practice = PracticeRepository(db);
        final store = ReflectionRepository(db, practice);
        final controller = ReflectionController(store);
        await tester.runAsync(() async {
          final now = DateTime.now();
          final period = await RecoveryRepository(db).initialize(now, now);
          await practice.add(
            const PracticeContent(
              title: 'Az aktív gyakorlat címe',
              text: 'Ez az adatbázisból betöltött gyakorlat szövege.',
            ),
            activate: true,
          );
          await controller.open(period.id, now);
        });
        expect(controller.entry!.snapshot, isNull);
        expect(
          controller.practiceView!.activeCard?.title,
          'Az aktív gyakorlat címe',
        );
        final id = controller.entry!.id;
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: ReflectionPage(controller: controller),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tovább'));
        await tester.pumpAndSettle();
        expect(controller.step, 1);
        if (viaSwipe) {
          await tester.dragFrom(const Offset(320, 175), const Offset(-250, 0));
        } else {
          await tester.tap(find.text('Mentés és tovább'));
        }
        await settleNavigation(tester, controller);
        expect(controller.step, 2);
        expect(
          find.text('Az aktív gyakorlat címe').hitTestable(),
          findsOneWidget,
        );
        expect(
          find
              .text('Ez az adatbázisból betöltött gyakorlat szövege.')
              .hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Sikerült alkalmaznom').hitTestable(), findsOneWidget);
        expect(find.text('Befejezés').hitTestable(), findsOneWidget);
        expect(controller.practiceAnswer!.observation, isNull);
        expect(find.text('Ma nem alkalmaztam').hitTestable(), findsOneWidget);
        await tester.tap(find.text('Sikerült alkalmaznom'));
        await tester.pump();
        await tester.runAsync(() async {
          await controller.idle;
          final saved = await store.openById(id);
          expect(saved.snapshot, isNull);
          expect(saved.observation, isNull);
          expect(saved.completed, isFalse);
          final answer = (await store.loadPractice(id)).answers.single;
          expect(answer.cardId, controller.practiceAnswer!.cardId);
          expect(
            answer.cardText,
            'Ez az adatbázisból betöltött gyakorlat szövege.',
          );
          expect(answer.observation, 'applied');
          expect(
            (await HistoryRepository(db).watch().first).single.reflections,
            isEmpty,
          );
          expect(await db.select(db.waterRewards).get(), isEmpty);
        });
        await tester.pumpAndSettle();
        await tester.dragFrom(const Offset(70, 175), const Offset(250, 0));
        await settleNavigation(tester, controller);
        expect(controller.step, 1);
        await tester.dragFrom(const Offset(320, 175), const Offset(-250, 0));
        await settleNavigation(tester, controller);
        expect(controller.step, 2);
        expect(controller.entry!.observation, isNull);
        expect(controller.practiceAnswer!.observation, 'applied');
        expect(
          find.text('Az aktív gyakorlat címe').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Befejezés').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await controller.close();
          controller.dispose();
          await db.close();
        });
      },
    );
  }
}
