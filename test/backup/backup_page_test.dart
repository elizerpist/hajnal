import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/backup/application/backup_controller.dart';
import 'package:hajnal/features/backup/application/backup_service.dart';
import 'package:hajnal/features/backup/presentation/backup_page.dart';
import '../history/history_visual_fixture.dart';
import 'backup_cancel_test.dart' show PausedArchive;
import 'backup_service_test.dart'
    show Workspace, Snapshots, Archive, Files, Keys, Runtime;

void main() {
  testWidgets(
    'verification keeps cancellation visible and cleans the pending stage',
    (tester) async {
      final archive = PausedArchive();
      final snapshots = Snapshots();
      final flow = BackupController(
        BackupService(
          archive: archive,
          snapshots: snapshots,
          files: Files(),
          keys: Keys(),
          workspace: Workspace(),
          runtime: Runtime(),
        ),
      );
      await flow.pickImport();
      await tester.pumpWidget(historyVisualFrame(BackupPage(controller: flow)));
      final checking = flow.inspect('001234');
      await archive.entered.future;
      await tester.pump();
      await tester.tap(find.text('Mégsem'));
      await tester.pump();
      expect(find.text('Megszakítás folyamatban…'), findsOneWidget);
      archive.resume.complete();
      await checking;
      await tester.pumpAndSettle();
      expect(find.text('Mentés készítése'), findsOneWidget);
      expect(snapshots.writes, isEmpty);
      await tester.pumpWidget(const SizedBox());
      flow.dispose();
    },
  );

  testWidgets('failed recovery cannot publish an already reopened runtime', (
    tester,
  ) async {
    final flow = BackupController(
      BackupService(
        archive: Archive(),
        snapshots: Snapshots(),
        files: Files(),
        keys: Keys(),
        workspace: Workspace(),
        runtime: Runtime(),
      ),
    );
    await flow.restore();
    expect(flow.step, BackupStep.failure);
    var done = 0, retries = 0;
    await tester.pumpWidget(
      historyVisualFrame(
        BackupOperationPage(
          controller: flow,
          onDone: () => done++,
          onRetry: () => retries++,
        ),
      ),
    );
    expect(find.text('Vissza a Hajnalhoz'), findsNothing);
    await tester.tap(find.text('Helyreállítás újrapróbálása'));
    expect(done, 0);
    expect(retries, 1);
    await flow.retryRecovery();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vissza a Hajnalhoz'));
    expect(done, 1);
    await tester.pumpWidget(const SizedBox());
    flow.dispose();
  });
  testWidgets(
    'backup shows two cards and mandatory masked PIN; preview cancel writes nothing',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadHistoryVisualFonts(tester);
      final snapshots = Snapshots();
      final flow = BackupController(
        BackupService(
          archive: Archive(),
          snapshots: snapshots,
          files: Files(),
          keys: Keys(),
          workspace: Workspace(),
          runtime: Runtime(),
        ),
      );
      await tester.pumpWidget(historyVisualFrame(BackupPage(controller: flow)));
      expect(find.text('Mentés készítése'), findsOneWidget);
      expect(find.text('Visszaállítás fájlból'), findsOneWidget);
      await captureHistoryFrame(tester, 'human150-backup-overview');
      await tester.tap(find.text('Mentés készítése'));
      await tester.pumpAndSettle();
      final field = find.byKey(const Key('Mentési PIN'));
      expect(tester.widget<TextField>(field).obscureText, isTrue);
      expect(
        tester.widget<TextField>(field).enableIMEPersonalizedLearning,
        isFalse,
      );
      await tester.enterText(field, '00123456');
      await tester.enterText(
        find.byKey(const Key('PIN megerősítése')),
        '001234',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Mentés készítése'));
      await tester.pumpAndSettle();
      expect(find.textContaining('két PIN egyezzen'), findsOneWidget);
      expect(flow.step, BackupStep.exportPin);
      await flow.cancel();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Visszaállítás fájlból'));
      await tester.pumpAndSettle();
      await tester.enterText(field, '001234');
      await tester.tap(find.text('Ellenőrzés'));
      await tester.pumpAndSettle();
      expect(find.text('Időszakok: 2'), findsOneWidget);
      await tester.tap(find.text('Visszaállítás'));
      await tester.pumpAndSettle();
      expect(find.textContaining('helyi biztonsági másolat'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Mégsem').last);
      await tester.pumpAndSettle();
      expect(snapshots.writes, isEmpty);
      await tester.tap(find.widgetWithText(TextButton, 'Mégsem'));
      await tester.pumpAndSettle();
      expect(flow.step, BackupStep.home);
      expect(snapshots.writes, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      flow.dispose();
    },
  );
  testWidgets('narrow scaled PIN flow keeps cancellation reachable with IME', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final flow = BackupController(
      BackupService(
        archive: Archive(),
        snapshots: Snapshots(),
        files: Files(),
        keys: Keys(),
        workspace: Workspace(),
        runtime: Runtime(),
      ),
    )..beginExport();
    await tester.pumpWidget(
      historyVisualFrame(BackupPage(controller: flow), textScale: 1.8),
    );
    await tester.ensureVisible(find.text('Mégsem'));
    await tester.tap(find.text('Mégsem'));
    await tester.pumpAndSettle();
    expect(flow.step, BackupStep.home);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    flow.dispose();
  });
}
