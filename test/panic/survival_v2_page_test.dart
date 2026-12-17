import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/application/writing_focus_preferences.dart';
import 'package:hajnal/core/editor/presentation/full_page_writing_shell.dart';
import 'package:hajnal/core/editor/presentation/writing_editor_pane.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/panic/domain/survival_v2_station.dart';
import 'package:hajnal/features/panic/presentation/panic_page.dart';
import 'package:hajnal/features/panic/presentation/survival_page.dart';
import 'package:hajnal/features/panic/presentation/survival_v2_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'package:hajnal/features/onboarding/application/onboarding_draft.dart';
import 'package:hajnal/features/sponsor/application/sponsor_store.dart';
import 'package:hajnal/features/panic/presentation/survival_breathing_circle.dart';
import 'panic_sponsor_test.dart' show FakeContactActions;
import 'survival_controller_test.dart';
import 'panic_flow_test.dart' show FakeDialer, FakeRestart;
import '../editor/writing_visual_fixture.dart' show drainWritingOperation;

void main() {
  testWidgets(
    'real panic menu opens separate7/6 routes and rejects rapid doubletap',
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
      expect(fresh.stepCount, 6);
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
      expect(find.text('Lélegezz.'), findsOneWidget);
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
      expect(fresh.station, SurvivalV2Station.connect);
      expect(find.text('Nem kell egyedül maradnod.'), findsOneWidget);
      expect(find.text('Erősebb lett'), findsNothing);
      expect(fresh.session!.startedAt, now);
      await tester.tap(find.text('Vissza az értékeléshez'));
      await tester.pumpAndSettle();
      expect(fresh.station, SurvivalV2Station.feeling);
      await tester.tap(find.text('Segítséget kérek'));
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
  testWidgets('writing swipe asks explicitly and feeling swipe never answers', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    final store = MemoryPanicStore()
      ..saved = SurvivalSession(startedAt: now, step: 2, note: 'Keep my draft');
    final panic = PanicController(
      MemoryPanicStore(),
      RestartRecovery(FakeRestart(), () => now),
      FakeDialer(),
      () => 1,
      () => now,
      v2Store: store,
    );
    final flow = panic.createSurvival(variant: SurvivalVariant.v2);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: SurvivalV2Page(controller: flow, panic: panic),
      ),
    );
    await tester.pumpAndSettle();
    await flow.navigateTo(SurvivalV2Station.smallStep.storageId);
    await tester.pump(const Duration(milliseconds: 20));
    await flow.navigateTo(SurvivalV2Station.writing.storageId);
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    await tester.dragFrom(
      tester.getCenter(find.byKey(const Key('survival-v2-station-swipe'))),
      const Offset(-240, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hogyan lépsz tovább?'), findsOneWidget);
    expect(flow.station, SurvivalV2Station.writing);
    expect(store.notes, isEmpty);
    expect(flow.session!.note, 'Keep my draft');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Kihagyom'),
      ),
    );
    await tester.pumpAndSettle();
    expect(flow.station, SurvivalV2Station.feeling);
    expect(flow.session!.note, 'Keep my draft');
    expect(store.notes, isEmpty);
    await tester.drag(find.text('Hogy vagy most?'), const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(flow.station, SurvivalV2Station.feeling);
    expect(flow.session!.reassessment, Reassessment.none);
    await tester.tap(find.text('Még nehéz'));
    await tester.pumpAndSettle();
    expect(flow.station, SurvivalV2Station.connect);
    expect(find.byKey(const Key('survival-v2-contact-call')), findsNothing);
    expect(find.text('Tovább'), findsNothing);
    await tester.drag(
      find.text('Nem kell egyedül maradnod.'),
      const Offset(240, 0),
    );
    await tester.pumpAndSettle();
    expect(flow.station, SurvivalV2Station.feeling);
    expect(store.notes, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await panic.close();
    panic.dispose();
  });

  testWidgets(
    'contact shows the configured name and calls only after a tap',
    (tester) async {
      final modules = StreamController<Set<OnboardingModule>>.broadcast(
        sync: true,
      );
      final contacts = StreamController<SponsorProfile?>.broadcast(sync: true);
      final actions = FakeContactActions();
      final now = DateTime.utc(2026);
      final store = MemoryPanicStore()
        ..saved = SurvivalSession(startedAt: now, step: 5);
      final dialer = FakeDialer();
      final panic = PanicController(
        MemoryPanicStore(),
        RestartRecovery(FakeRestart(), () => now),
        dialer,
        () => 1,
        () => now,
        v2Store: store,
        sponsorModules: modules.stream,
        sponsorContacts: contacts.stream,
        contactActions: actions,
      );
      modules.add({OnboardingModule.sponsor});
      contacts.add(const SponsorProfile(name: 'Anna', phone: '123456'));
      final flow = panic.createSurvival(variant: SurvivalVariant.v2);
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: SurvivalV2Page(controller: flow, panic: panic),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Anna'), findsOneWidget);
      expect(actions.calls, isEmpty);
      expect(dialer.calls, 0);
      await tester.tap(find.byKey(const Key('survival-v2-contact-call')));
      await tester.pumpAndSettle();
      expect(actions.calls, ['tel:123456']);
      expect(dialer.calls, 0);
      contacts.add(const SponsorProfile(name: 'Anna', phone: '  '));
      await tester.pump();
      expect(find.byKey(const Key('survival-v2-contact-call')), findsNothing);
      contacts.add(const SponsorProfile(name: '  ', phone: '123456'));
      await tester.pump();
      expect(find.byKey(const Key('survival-v2-contact-call')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await drainWritingOperation(
        tester,
        panic.close,
        'PanicController contact',
      );
      panic.dispose();
      await drainWritingOperation(tester, modules.close, 'Sponsor modules');
      await drainWritingOperation(tester, contacts.close, 'Sponsor contacts');
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );

  testWidgets(
    'shared breathing pauses, respects reduced motion and disposes with station',
    (tester) async {
      var paused = false;
      var reduced = false;
      var live = true;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: reduced),
                child: Scaffold(
                  body: live
                      ? SurvivalBreathingCircle(
                          paused: paused,
                          onToggle: () => setState(() => paused = !paused),
                        )
                      : const Text('Next station'),
                ),
              );
            },
          ),
        ),
      );
      double scale() => tester
          .widget<Transform>(find.byKey(const Key('survival-breathing-scale')))
          .transform
          .storage[0];
      await tester.pump(const Duration(milliseconds: 100));
      final start = scale();
      await tester.pump(const Duration(seconds: 2));
      expect(scale(), isNot(start));
      await tester.tap(find.text('Szüneteltetés'));
      await tester.pump();
      expect(scale(), 1);
      await tester.pump(const Duration(seconds: 2));
      expect(scale(), 1);
      await tester.tap(find.text('Folytatás'));
      await tester.pump();
      update(() => reduced = true);
      await tester.pump();
      expect(find.text('Lélegezz'), findsOneWidget);
      expect(scale(), 1);
      update(() {
        reduced = false;
        live = false;
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(SurvivalBreathingCircle), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
