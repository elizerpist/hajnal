import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

void main() {
  testWidgets(
    'a mai piszkozat ID szerinti megnyitása betölti a később aktivált gyakorlatot',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = HajnalDatabase(NativeDatabase.memory());
      final practiceStore = PracticeRepository(db);
      late PracticeController practice;
      final store = ReflectionRepository(db, practiceStore);
      final reflection = ReflectionController(store);
      await tester.runAsync(() async {
        final now = DateTime.now();
        final period = await RecoveryRepository(db).initialize(now, now);
        final draft = await store.open(period.id, now);
        practice = PracticeController(practiceStore);
        await store.saveDraft(draft.copyWith(text: 'Megőrzött piszkozat'));
        expect(
          await practice.add(
            const PracticeContent(
              title: 'Aktív cím',
              text: 'Valódi aktív gyakorlat szövege',
            ),
            true,
          ),
          isTrue,
        );
        // Same controller path as HajnalApp._openReflection(id).
        await reflection.openById(draft.id);
        expect(reflection.entry!.snapshot, isNull);
        expect(reflection.practiceView!.live, isTrue);
        expect(reflection.practiceView!.activeCard?.title, 'Aktív cím');
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: ReflectionPage(controller: reflection),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mentés és tovább'));
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 200 && reflection.navigating; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('Aktív cím').hitTestable(), findsOneWidget);
      expect(
        find.text('Valódi aktív gyakorlat szövege').hitTestable(),
        findsOneWidget,
      );
      expect(
        find.text('Megpróbáltam alkalmazni.').hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Befejezés').hitTestable(), findsOneWidget);
      expect(reflection.entry?.text, 'Megőrzött piszkozat');
      expect(reflection.entry!.snapshot, isNull);
      expect(
        reflection.practiceAnswer!.cardId,
        reflection.practiceView!.activeCard!.id,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await reflection.close();
        reflection.dispose();
        await practice.close();
        practice.dispose();
        await db.close();
      });
    },
  );

  testWidgets(
    'a nyitott mai draft megkapja a munkamenet közben aktivált gyakorlatot',
    (tester) async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final practiceStore = PracticeRepository(db);
      late PracticeController practice;
      final store = ReflectionRepository(db, practiceStore);
      final reflection = ReflectionController(store);
      await tester.runAsync(() async {
        final now = DateTime.now();
        final period = await RecoveryRepository(db).initialize(now, now);
        await reflection.open(period.id, now);
        practice = PracticeController(practiceStore);
        expect(reflection.entry!.snapshot, isNull);
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: ReflectionPage(controller: reflection),
        ),
      );
      await tester.pumpAndSettle();
      reflection.update(reflection.entry!.copyWith(text: 'Az élő piszkozat'));
      await tester.runAsync(() async {
        expect(
          await practice.add(
            const PracticeContent(
              title: 'Friss aktív',
              text: 'Munkamenet közbeni gyakorlat',
            ),
            true,
          ),
          isTrue,
        );
      });
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mentés és tovább'));
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 200 && reflection.navigating; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();
      expect(reflection.entry!.snapshot, isNull);
      expect(reflection.practiceView!.activeCard?.title, 'Friss aktív');
      expect(find.text('Friss aktív').hitTestable(), findsOneWidget);
      expect(
        find.text('Munkamenet közbeni gyakorlat').hitTestable(),
        findsOneWidget,
      );
      expect(reflection.entry!.text, 'Az élő piszkozat');
      expect(reflection.entry!.completed, isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await reflection.close();
        reflection.dispose();
        await practice.close();
        practice.dispose();
        await db.close();
      });
    },
  );
}
