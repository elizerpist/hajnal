import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';

void main() {
  test(
    'reward rendering retains callback boundary without persistence access',
    () {
      for (final name in ['reward_page', 'station_card']) {
        final source = File(
          'lib/features/milestones/presentation/$name.dart',
        ).readAsStringSync();
        for (final forbidden in [
          'core/database',
          '/data/',
          'WaterBoardRepository',
          'SystemChrome.setPreferredOrientations',
        ]) {
          expect(
            source,
            isNot(contains(forbidden)),
            reason: '$name $forbidden',
          );
        }
      }
    },
  );
  testWidgets('title is semantic identification only, back button stays safe', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.padding = const FakeViewPadding(top: 30, bottom: 20);
    addTearDown(tester.view.resetPadding);
    await tester.pumpWidget(
      MaterialApp(
        home: const RewardPage(
          asset: 'assets/artwork/milestones/rewards/rambo_panda.png',
          title: 'Kertmozi',
        ),
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/artwork/milestones/rewards/rambo_panda.png'),
        tester.element(find.byType(RewardPage)),
      ),
    );
    await tester.pumpAndSettle();
    final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
    );
    expect(overlay.value.statusBarColor, Colors.transparent);
    expect(overlay.value.systemNavigationBarColor, Colors.transparent);
    expect(overlay.value.systemNavigationBarDividerColor, Colors.transparent);
    expect(overlay.value.systemStatusBarContrastEnforced, isFalse);
    expect(overlay.value.systemNavigationBarContrastEnforced, isFalse);
    expect(find.text('Kertmozi'), findsNothing);
    expect(find.bySemanticsLabel('Kertmozi'), findsOneWidget);
    expect(find.byTooltip('Vissza'), findsOneWidget);
    expect(
      tester.getRect(find.byType(IconButton)).top,
      greaterThanOrEqualTo(30),
    );
    semantics.dispose();
  });
}
