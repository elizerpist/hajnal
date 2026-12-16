import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/application/writing_focus_preferences.dart';
import 'package:hajnal/core/editor/presentation/full_page_writing_shell.dart';
import 'package:hajnal/core/editor/presentation/writing_editor_pane.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/panic/presentation/panic_page.dart';
import 'package:hajnal/features/panic/presentation/survival_page.dart';
import 'package:hajnal/features/panic/presentation/survival_v2_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'survival_controller_test.dart';
import 'panic_flow_test.dart' show FakeDialer, FakeRestart;

void main() {
  testWidgets(
    'real panic menu opens separate7/4 routes and rejects rapid doubletap',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final old = MemoryPanicStore(), v2 = MemoryPanicStore();
      final now = DateTime.utc(2026);
      final panic = PanicController(
        old,
        RestartRecovery(FakeRestart(), () => now),
        FakeDialer(),
        () => 1,
        () => now,
        v2Store: v2,
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          theme: hajnalTheme(),
          home: PanicPage(controller: panic),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('15 perces\ntúlélőcsomag'));
      await tester.pumpAndSettle();
      final legacy = tester
          .widget<SurvivalPage>(find.byType(SurvivalPage))
          .controller;
      expect(legacy.stepCount, 7);
      legacy.setNote('legacy unchanged');
      await legacy.flush();
      Navigator.of(tester.element(find.byType(SurvivalPage))).pop();
      await tester.pumpAndSettle();
      final button = find.text('15 perces\ntúlélőcsomag 2');
      await tester.tap(button);
      await tester.tap(button, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(SurvivalV2Page), findsOneWidget);
      final fresh = tester
          .widget<SurvivalV2Page>(find.byType(SurvivalV2Page))
          .controller;
      expect(fresh.stepCount, 4);
      expect(fresh.session!.note, isEmpty);
      await tester.tap(find.byTooltip('Segítséget kérek'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Segítséget kérek').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('emergency-112')), findsOneWidget);
      await tester.tap(find.text('Bezárás'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      expect(find.text('Tegyél egy apró lépést.'), findsOneWidget);
      expect(find.text('Igyál pár korty vizet'), findsOneWidget);
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      expect(find.byType(FullPageWritingShell), findsOneWidget);
      expect(find.byType(WritingEditorPane), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      fresh.setNote('V2 separate');
      await fresh.flush();
      expect(old.saved!.note, 'legacy unchanged');
      expect(v2.saved!.note, 'V2 separate');
      await tester.tap(find.text('Kihagyom'));
      await tester.pumpAndSettle();
      expect(find.text('Hogy vagy most?'), findsOneWidget);
      await tester.tap(find.text('Még nehéz'));
      await tester.pumpAndSettle();
      expect(fresh.session!.step, 3);
      expect(fresh.session!.startedAt, now);
      await tester.tap(find.text('Értékelem újra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Erősebb lett'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('emergency-112')), findsOneWidget);
      await tester.tap(find.text('Bezárás'));
      await tester.pumpAndSettle();
      expect(fresh.session!.step, 3);
      await tester.pumpWidget(const SizedBox());
      await panic.close();
      panic.dispose();
    },
  );

  testWidgets(
    'V2 uses shared focus cycle without replacing editor or title composition',
    (tester) async {
      final now = DateTime.utc(2026);
      final store = MemoryPanicStore()
        ..saved = SurvivalSession(startedAt: now, step: 2, note: 'Kept text');
      final panic = PanicController(
        MemoryPanicStore(),
        RestartRecovery(FakeRestart(), () => now),
        FakeDialer(),
        () => 1,
        () => now,
        v2Store: store,
      );
      final flow = panic.createSurvival(variant: SurvivalVariant.v2);
      final preferences = WritingFocusPreferences();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          theme: hajnalTheme(),
          home: SurvivalV2Page(
            controller: flow,
            panic: panic,
            focusPreferences: preferences,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final finder = find.byType(quill.QuillEditor);
      final state = tester.state(finder);
      await tester.enterText(
        find.byKey(const Key('reflection-title')),
        'Pánik cím',
      );
      final title = tester
          .widget<TextField>(find.byKey(const Key('reflection-title')))
          .controller!;
      title.value = title.value.copyWith(
        selection: const TextSelection.collapsed(offset: 4),
        composing: const TextRange(start: 1, end: 5),
      );
      for (final mode in WritingFocusMode.values) {
        expect(
          tester
              .widget<WritingFocusModeButton>(
                find.byType(WritingFocusModeButton),
              )
              .mode,
          mode,
        );
        await tester.tap(find.byType(WritingFocusModeButton));
        await tester.pump();
        expect(tester.state(finder), same(state));
        expect(title.selection.baseOffset, 4);
        expect(title.value.composing, const TextRange(start: 1, end: 5));
        expect(flow.session!.title, 'Pánik cím');
        expect(flow.session!.note, 'Kept text');
      }
      await tester.pumpWidget(const SizedBox());
      await panic.close();
      panic.dispose();
    },
  );
}
