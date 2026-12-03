import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/dashboard/presentation/dashboard.dart';
import 'package:hajnal/features/onboarding/application/onboarding_draft.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';

class _RecoveryStore implements RecoveryStore {
  @override
  Stream<ActiveRecovery?> watchStart() => const Stream.empty();
  @override
  Future<void> correctStart(int id, DateTime date, DateTime now) async {}
  @override
  Future<void> initialize(DateTime date, DateTime now) async {}
}

void main() {
  testWidgets('meetings menu follows saved module and opens its route', (
    tester,
  ) async {
    final controller = BootstrapController(_RecoveryStore(), DateTime.now);
    final modules = StreamController<Set<OnboardingModule>>.broadcast();
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Dashboard(
          controller: controller,
          onOnboarding: () {},
          modules: modules.stream,
          onMeetings: () => opened++,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Menü'));
    await tester.pumpAndSettle();
    modules.add({});
    await tester.pumpAndSettle();
    expect(find.text('Gyűlések'), findsNothing);
    modules.add({OnboardingModule.meetings});
    await tester.pumpAndSettle();
    expect(find.text('Gyűlések'), findsOneWidget);
    await tester.tap(find.text('Gyűlések'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    await tester.tap(find.byTooltip('Menü'));
    await tester.pumpAndSettle();
    modules.add({});
    await tester.pumpAndSettle();
    expect(find.text('Gyűlések'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await modules.close();
    controller.dispose();
  });

  testWidgets('only confirmed application reset triggers the intent', (
    tester,
  ) async {
    final controller = BootstrapController(_RecoveryStore(), DateTime.now);
    var resets = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Dashboard(
          controller: controller,
          onOnboarding: () {},
          onStyle: () {},
          onApplicationReset: () => resets++,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Menü'));
    await tester.pumpAndSettle();
    final style = find.text('Stílus');
    final reset = find.text('Alkalmazás alaphelyzetbe állítása');
    expect(style, findsOneWidget);
    expect(reset, findsOneWidget);
    expect(
      tester.getTopLeft(reset).dy,
      greaterThan(tester.getTopLeft(style).dy),
    );
    expect(find.byIcon(Icons.restart_alt), findsOneWidget);
    expect(
      tester.widget<Text>(reset).style!.color,
      Theme.of(tester.element(reset)).colorScheme.error,
    );

    Future<void> openConfirmation() async {
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(find.text('Alaphelyzetbe állítod a Hajnalt?'), findsOneWidget);
      expect(
        find.text(
          'Törlődnek a tiszta napok, az előzmények, a feljegyzések, '
          'a hangmemók, a gyakorlókártyák és a beállítások. Ezután újra be kell '
          'állítanod a Hajnalt.',
        ),
        findsOneWidget,
      );
    }

    await openConfirmation();
    await tester.tap(find.text('Mégse'));
    await tester.pumpAndSettle();
    expect(resets, 0);

    await openConfirmation();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(resets, 0);

    await openConfirmation();
    await tester.tapAt(const Offset(790, 10));
    await tester.pumpAndSettle();
    expect(resets, 0);

    await openConfirmation();
    await tester.tap(find.text('Minden törlése'));
    await tester.pumpAndSettle();
    expect(resets, 1);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
