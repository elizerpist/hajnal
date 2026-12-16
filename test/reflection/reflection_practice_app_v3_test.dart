import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/app/hajnal_app.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/recovery/data/drift_recovery_store.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import '../dashboard/dashboard_layout_test.dart' show Picker;
import 'reflection_practice_entry_v3_test.dart'
    show advanceReflectionWithSqlite;

void main() {
  for (final state in ['first', 'draft', 'completed']) {
    final existingDraft = state == 'draft';
    testWidgets('dashboard: $state állapotban az aktív gyakorlat jelenik meg', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = HajnalDatabase(NativeDatabase.memory());
      final practiceStore = PracticeRepository(db);
      late PracticeController practice;
      final reflection = ReflectionRepository(db, practiceStore);
      late BootstrapController bootstrap;
      late int periodId;
      await tester.runAsync(() async {
        final now = DateTime.now();
        final recovery = RecoveryRepository(db);
        periodId = (await recovery.initialize(now, now)).id;
        bootstrap = BootstrapController(
          DriftRecoveryStore(recovery),
          DateTime.now,
        );
        await bootstrap.waitUntilReady();
        practice = PracticeController(practiceStore);
        if (state == 'completed') {
          final empty = await reflection.open(periodId, now);
          await reflection.finish(empty.copyWith(text: 'Korábban befejezve'));
          final persisted = await db.select(db.dailyReflections).getSingle();
          expect(persisted.completed, isTrue);
          expect(persisted.practiceSnapshot, isNull);
        }
        if (existingDraft) {
          expect(
            await practice.add(
              const PracticeContent(
                title: 'Korábbi gyakorlat',
                text: 'Korábbi gyakorlat szövege',
              ),
              true,
            ),
            isTrue,
          );
          await reflection.open(periodId, now);
        }
        expect(
          await practice.add(
            const PracticeContent(
              title: 'Egy választott gyakorlat',
              text: 'Tényleges gyakorlati szöveg',
            ),
            false,
          ),
          isTrue,
        );
        await practiceStore.watch().firstWhere((cards) => cards.isNotEmpty);
      });
      await tester.pumpWidget(
        HajnalApp(
          controller: bootstrap,
          picker: Picker(),
          practice: practice,
          reflection: reflection,
        ),
      );
      await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('summary-card')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dashboard-practice')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Egy választott gyakorlat aktiválása'));
      await tester.pump();
      await tester.runAsync(
        () => practiceStore
            .watch()
            .firstWhere(
              (cards) => cards.any(
                (card) =>
                    card.title == 'Egy választott gyakorlat' &&
                    card.status == 'active',
              ),
            )
            .timeout(const Duration(seconds: 20)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bezárás'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      final button = find.byKey(const Key('daily-reflection-entry'));
      await tester.tap(button);
      await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReflectionPage), findsOneWidget);
      final session = tester
          .widget<ReflectionPage>(find.byType(ReflectionPage))
          .controller;
      expect(session.entry, isNotNull);
      await advanceReflectionWithSqlite(
        tester,
        session,
        label: 'Tovább',
        target: 1,
      );
      await advanceReflectionWithSqlite(
        tester,
        session,
        label: 'Mentés és tovább',
        target: 2,
      );
      expect(
        session.practiceView!.activeCard?.title,
        'Egy választott gyakorlat',
      );
      expect(
        session.practiceAnswer!.cardId,
        session.practiceView!.activeCard!.id,
      );
      expect(
        find.text('Egy választott gyakorlat').hitTestable(),
        findsOneWidget,
      );
      expect(
        find.text('Tényleges gyakorlati szöveg').hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Sikerült alkalmaznom').hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await bootstrap.close().timeout(const Duration(seconds: 20));
        bootstrap.dispose();
        await practice.close().timeout(const Duration(seconds: 20));
        practice.dispose();
        await db.close().timeout(const Duration(seconds: 20));
      });
    });
  }
}
