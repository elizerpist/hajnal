import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide SurvivalSession;
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/data/panic_repository.dart';
import 'package:hajnal/features/panic/presentation/panic_page.dart';
import 'package:hajnal/features/panic/presentation/survival_page.dart';
import 'package:hajnal/features/panic/presentation/survival_v2_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'panic_flow_test.dart' show FakeDialer, FakeRestart;

Future<void> _until(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 180 && !ready(); i++) {
    await tester.pump(const Duration(milliseconds: 20));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
  }
  expect(
    ready(),
    isTrue,
    reason: 'Route and its durable operation must complete',
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('real menu exit reentry resets route while daily draft survives', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 17, 10);
    final db = HajnalDatabase(NativeDatabase.memory());
    await tester.runAsync(
      () => db.customStatement(
        "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (1,'2026-12-01',1)",
      ),
    );
    final panic = PanicController(
      PanicRepository(db),
      RestartRecovery(FakeRestart(), () => now),
      FakeDialer(),
      () => 1,
      () => now,
      v2Store: PanicRepository(db, variant: SurvivalVariant.v2),
    );
    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          localizationsDelegates: const [
            quill.FlutterQuillLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: PanicPage(controller: panic),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('15 perces\ntúlélőcsomag'));
      await _until(
        tester,
        () =>
            find.byType(SurvivalPage).evaluate().isNotEmpty &&
            !tester
                .widget<SurvivalPage>(find.byType(SurvivalPage))
                .controller
                .loading,
      );
      final old = tester
          .widget<SurvivalPage>(find.byType(SurvivalPage))
          .controller;
      final start = old.session!.startedAt;
      old.next();
      old.setTitle('Daily title');
      old.setNote('Daily draft', document: '[{"insert":"Daily draft\\n"}]');
      await tester.pump();
      await tester.tap(find.byTooltip('Vissza a Pánik módba'));
      await _until(tester, () => find.byType(SurvivalPage).evaluate().isEmpty);
      now = now.add(const Duration(minutes: 2));
      await tester.tap(find.text('15 perces\ntúlélőcsomag 2'));
      await _until(
        tester,
        () =>
            find.byType(SurvivalV2Page).evaluate().isNotEmpty &&
            !tester
                .widget<SurvivalV2Page>(find.byType(SurvivalV2Page))
                .controller
                .loading,
      );
      final modern = tester
          .widget<SurvivalV2Page>(find.byType(SurvivalV2Page))
          .controller;
      expect(modern.session!.step, 0);
      expect(modern.session!.startedAt, now);
      expect(modern.session!.startedAt, isNot(start));
      expect(modern.session!.title, 'Daily title');
      expect(modern.session!.note, 'Daily draft');
      expect(modern.session!.noteDocument, '[{"insert":"Daily draft\\n"}]');
      expect(
        (await tester.runAsync(() => db.select(db.survivalNotes).get()))!,
        isEmpty,
      );
      final retainedStart = modern.session!.startedAt;
      await tester.runAsync(() => modern.navigateTo(2));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await _until(tester, () => modern.session!.step == 1);
      expect(
        modern.session!.startedAt,
        retainedStart,
        reason: 'Internal back is not a new route',
      );
      await tester.tap(find.byTooltip('Segítséget kérek'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vissza a Pánik módba'));
      await _until(
        tester,
        () => find.byType(SurvivalV2Page).evaluate().isEmpty,
      );
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await panic.close();
        panic.dispose();
        await db.close();
      });
    }
  });
}
