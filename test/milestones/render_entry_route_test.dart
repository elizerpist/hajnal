import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/app/hajnal_app.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_entry_diagnostics.dart';
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';
import '../dashboard/dashboard_layout_test.dart' show Store, Picker;
import 'water_page_test.dart' show MemoryBoard;

class DelayedBoard extends MemoryBoard {
  int loads = 0;
  final release = Completer<void>();
  @override
  Future<WaterState> load() async {
    loads++;
    await release.future;
    return super.load();
  }
}

void main() {
  testWidgets('main menu opens a usable shell before starting the save load', (
    tester,
  ) async {
    final recovery = Store();
    final bootstrap = BootstrapController(recovery, DateTime.now);
    final board = DelayedBoard();
    final settings = WaterEntryDiagnostics();
    await tester.pumpWidget(
      HajnalApp(
        controller: bootstrap,
        picker: Picker(),
        waterBoard: board,
        waterEntryDiagnostics: settings,
      ),
    );
    recovery.stream.add(ActiveRecovery(1, DateTime(2026, 1, 1)));
    await tester.pumpAndSettle();
    BoardMetrics.enabled = false;
    final trace = settings.arm({'appSha': 'route-test'});
    expect(
      BoardMetrics.enabled,
      isTrue,
      reason: 'resources start at explicit arm',
    );
    final header = trace.report;
    expect(header, contains('refreshRate'));
    expect(header, contains('buildMode'));
    expect(header, contains('screenDp'));
    expect(header, contains('renderer'));
    await tester.tap(find.text('Mérföldkövek'));
    await tester.pump();
    expect(trace.capture.any((row) => row['stage'] == 'shell_ready'), isTrue);
    final open = trace.capture.singleWhere(
      (row) => row['action'] == 'open' && row['stage'] == 'begin',
    );
    final pointerUp = trace.capture.singleWhere(
      (row) => row['stage'] == 'pointer_up',
    );
    expect(pointerUp['op'], open['op']);
    expect(
      trace.capture.indexOf(pointerUp),
      lessThan(trace.capture.indexOf(open)),
    );
    final shell = trace.capture.singleWhere(
      (row) => row['stage'] == 'shell_ready',
    );
    expect(shell['op'], open['op']);
    expect(board.loads, 0);
    await tester.pump();
    expect(board.loads, 1);
    board.release.complete();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    expect(
      BoardMetrics.enabled,
      isFalse,
      reason: 'route exit stops the capture resources',
    );
    bootstrap.dispose();
    await recovery.stream.close();
  });
  testWidgets('main menu exposes diagnostic capture and renderer controls', (
    tester,
  ) async {
    final recovery = Store();
    final bootstrap = BootstrapController(recovery, DateTime.now);
    await tester.pumpWidget(
      HajnalApp(
        controller: bootstrap,
        picker: Picker(),
        waterBoard: MemoryBoard(),
      ),
    );
    recovery.stream.add(ActiveRecovery(1, DateTime(2026, 1, 1)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Térképdiagnosztika'));
    await tester.pumpAndSettle();
    expect(find.text('Mérés élesítése'), findsOneWidget);
    expect(find.text('Régi renderer'), findsOneWidget);
    expect(find.text('Új renderer'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    bootstrap.dispose();
    await recovery.stream.close();
  });
  testWidgets(
    'legacy route reports its first shell while starting storage eagerly',
    (tester) async {
      final recovery = Store();
      final bootstrap = BootstrapController(recovery, DateTime.now);
      final board = DelayedBoard();
      final settings = WaterEntryDiagnostics(usePreparedTerrain: false);
      await tester.pumpWidget(
        HajnalApp(
          controller: bootstrap,
          picker: Picker(),
          waterBoard: board,
          waterEntryDiagnostics: settings,
        ),
      );
      recovery.stream.add(ActiveRecovery(1, DateTime(2026, 1, 1)));
      await tester.pumpAndSettle();
      final trace = settings.arm({'appSha': 'legacy-test'});
      await tester.tap(find.text('Mérföldkövek'));
      await tester.pump();
      expect(board.loads, 1);
      final open = trace.capture.singleWhere(
        (row) => row['stage'] == 'begin' && row['action'] == 'open',
      );
      final shell = trace.capture.singleWhere(
        (row) => row['stage'] == 'shell_ready',
      );
      expect(shell['op'], open['op']);
      board.release.complete();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      bootstrap.dispose();
      await recovery.stream.close();
    },
  );
}
