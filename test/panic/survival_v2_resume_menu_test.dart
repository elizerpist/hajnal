import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/panic/presentation/panic_page.dart';
import 'package:hajnal/features/panic/presentation/survival_page.dart';
import 'package:hajnal/features/panic/presentation/survival_v2_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'panic_flow_test.dart' show FakeDialer, FakeRestart;
import 'survival_controller_test.dart' show MemoryPanicStore;

Future<void> _mount(WidgetTester tester, PanicController panic) async {
  tester.view.physicalSize = const Size(412, 892);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: hajnalTheme(),
      localizationsDelegates: const [quill.FlutterQuillLocalizations.delegate],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: PanicPage(controller: panic),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void _write(WidgetTester tester, String text) {
  tester
      .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
      .controller
      .replaceText(0, 0, text, TextSelection.collapsed(offset: text.length));
}

Future<void> _exitV2(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Segítséget kérek'));
  await tester.pumpAndSettle();
  await _tap(tester, 'Vissza a Pánik módba');
}

void main() {
  testWidgets(
    'menu alternates legacy and V2 twice retaining their own drafts and clocks',
    (tester) async {
      final old = MemoryPanicStore(), v2 = MemoryPanicStore();
      var now = DateTime.utc(2026, 12, 16, 10);
      final panic = PanicController(
        old,
        RestartRecovery(FakeRestart(), () => now),
        FakeDialer(),
        () => 1,
        () => now,
        v2Store: v2,
      );
      try {
        await _mount(tester, panic);
        await _tap(tester, '15 perces\ntúlélőcsomag');
        var legacy = tester
            .widget<SurvivalPage>(find.byType(SurvivalPage))
            .controller;
        final legacyStart = legacy.session!.startedAt;
        expect(legacy.stepCount, 7);
        for (final action in [
          'Tovább',
          'Tovább',
          'Ittam egy kortyot',
          'Helyet váltottam',
          'Most még nem szeretnék beszélni',
          'Írd ki, ami benned van',
        ]) {
          await _tap(tester, action);
        }
        _write(tester, 'Régi csomag saját piszkozata');
        await tester.pump();
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Vissza a Pánik módba'));
        await tester.pumpAndSettle();
        expect(old.saved!.note, 'Régi csomag saját piszkozata');
        expect(old.notes, isEmpty);

        now = now.add(const Duration(minutes: 2));
        await _tap(tester, '15 perces\ntúlélőcsomag 2');
        var modern = tester
            .widget<SurvivalV2Page>(find.byType(SurvivalV2Page))
            .controller;
        final v2Start = modern.session!.startedAt;
        expect(modern.stepCount, 6);
        expect(v2Start, isNot(legacyStart));
        await _tap(tester, 'Tovább');
        await _tap(tester, 'Tovább');
        await _tap(tester, 'Tovább');
        _write(tester, 'Új csomag külön piszkozata');
        await tester.pump();
        await _exitV2(tester);
        expect(v2.saved!.note, 'Új csomag külön piszkozata');
        expect(v2.notes, isEmpty);

        now = now.add(const Duration(minutes: 2));
        await _tap(tester, '15 perces\ntúlélőcsomag');
        legacy = tester
            .widget<SurvivalPage>(find.byType(SurvivalPage))
            .controller;
        expect(legacy.stepCount, 7);
        expect(legacy.session!.step, 5);
        expect(legacy.session!.startedAt, legacyStart);
        expect(legacy.session!.note, 'Régi csomag saját piszkozata');
        expect(legacy.remaining, const Duration(minutes: 11));
        await tester.tap(find.byTooltip('Vissza a Pánik módba'));
        await tester.pumpAndSettle();

        now = now.add(const Duration(minutes: 2));
        await _tap(tester, '15 perces\ntúlélőcsomag 2');
        modern = tester
            .widget<SurvivalV2Page>(find.byType(SurvivalV2Page))
            .controller;
        expect(modern.stepCount, 6);
        expect(modern.session!.step, 2);
        expect(modern.session!.startedAt, v2Start);
        expect(modern.session!.note, 'Új csomag külön piszkozata');
        expect(modern.remaining, const Duration(minutes: 11));
        expect(
          tester
              .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
              .controller
              .document
              .toPlainText(),
          'Új csomag külön piszkozata\n',
        );
        expect(old.saved!.startedAt, legacyStart);
        expect(old.saved!.note, 'Régi csomag saját piszkozata');
        await _exitV2(tester);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await panic.close();
        panic.dispose();
      }
    },
  );

  testWidgets(
    'Könnyebb lett closes the real V2 route and reopening keeps its original clock',
    (tester) async {
      final old = MemoryPanicStore(), v2 = MemoryPanicStore();
      var now = DateTime.utc(2026, 12, 16, 10);
      final panic = PanicController(
        old,
        RestartRecovery(FakeRestart(), () => now),
        FakeDialer(),
        () => 1,
        () => now,
        v2Store: v2,
      );
      try {
        await _mount(tester, panic);
        await _tap(tester, '15 perces\ntúlélőcsomag 2');
        final started = tester
            .widget<SurvivalV2Page>(find.byType(SurvivalV2Page))
            .controller
            .session!
            .startedAt;
        await _tap(tester, 'Tovább');
        await _tap(tester, 'Tovább');
        await _tap(tester, 'Tovább');
        await _tap(tester, 'Kihagyom');
        now = now.add(const Duration(minutes: 5));
        await _tap(tester, 'Könnyebb lett');
        expect(find.byType(SurvivalV2Page), findsNothing);
        expect(find.byType(PanicPage), findsOneWidget);
        expect(find.text('Adtál magadnak egy kis időt.'), findsOneWidget);
        expect(v2.saved!.reassessment, Reassessment.complete);
        expect(v2.saved!.startedAt, started);
        expect(v2.notes, isEmpty);
        expect(old.saved, isNull);

        now = now.add(const Duration(minutes: 2));
        await _tap(tester, '15 perces\ntúlélőcsomag 2');
        final reopened = tester
            .widget<SurvivalV2Page>(find.byType(SurvivalV2Page))
            .controller;
        expect(reopened.complete, isTrue);
        expect(reopened.session!.step, 3);
        expect(reopened.session!.startedAt, started);
        expect(reopened.remaining, const Duration(minutes: 8));
        expect(find.text('Vissza a Pánik módba'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await panic.close();
        panic.dispose();
      }
    },
  );
}
