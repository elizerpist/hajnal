import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/dashboard/presentation/dashboard.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';
import 'dashboard/dashboard_layout_test.dart' show Store;

void main() {
  testWidgets('separate old/new menu targets fit 320px with 150% text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = Store();
    final bootstrap = BootstrapController(store, DateTime.now);
    var old = 0, next = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Dashboard(
          controller: bootstrap,
          onOnboarding: () {},
          onMilestones: () => old++,
          onWalkablePath: () => next++,
        ),
      ),
    );
    store.stream.add(ActiveRecovery(1, DateTime(2026, 1, 1)));
    await tester.pumpAndSettle();
    final left = find.byKey(const Key('milestones-old')),
        right = find.byKey(const Key('milestones-new'));
    expect(tester.getRect(left).overlaps(tester.getRect(right)), isFalse);
    expect(tester.getRect(left).height, greaterThanOrEqualTo(48));
    expect(tester.getRect(right).height, greaterThanOrEqualTo(48));
    expect(tester.getTopLeft(left).dx, lessThan(tester.getTopLeft(right).dx));
    await tester.tap(left);
    await tester.pump();
    expect(old, 1);
    expect(next, 0);
    await tester.tap(right);
    await tester.pump();
    expect(old, 1);
    expect(next, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    bootstrap.dispose();
    await store.stream.close();
  });
}
