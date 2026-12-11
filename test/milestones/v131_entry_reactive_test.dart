import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/app/hajnal_app.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_entry_diagnostics.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';
import '../dashboard/dashboard_layout_test.dart' show Store, Picker;
import 'support/board_test_helpers.dart';
import 'support/v131_dense_fixture.dart';

void main() {
  testWidgets(
    'prearmed cold and warm empty and dense entry marks matching reactive map',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final empty in [true, false]) {
        final db = HajnalDatabase(NativeDatabase.memory());
        final repo = WaterBoardRepository(db, choose: (_) => 0);
        await finishBoardWork(tester, repo.load());
        final fixture = v131DenseFixture();
        await loadDenseFixture(
          tester,
          db,
          empty ? fixture.copyWith(tiles: [], stations: {}) : fixture,
        );
        final recovery = Store();
        final bootstrap = BootstrapController(recovery, DateTime.now);
        final settings = WaterEntryDiagnostics();
        await tester.pumpWidget(
          HajnalApp(
            key: UniqueKey(),
            controller: bootstrap,
            picker: Picker(),
            waterBoard: repo,
            waterEntryDiagnostics: settings,
          ),
        );
        recovery.stream.add(ActiveRecovery(1, DateTime(2026, 1, 1)));
        await tester.pumpAndSettle();
        for (final temperature in ['cold-route', 'warm-route']) {
          final trace = settings.arm({
            'appSha': 'entry-control',
            'fixture': empty ? 'empty' : 'dense22-stations8',
            'temperature': temperature,
          });
          await tester.tap(find.text('Mérföldkövek'));
          await tester.pumpAndSettle();
          await waitForWaterBoard(tester, complete: true);
          final reactive = trace.capture.where(
            (r) => r['stage'] == 'entry_map_reactive',
          );
          expect(reactive, hasLength(1), reason: '$empty/$temperature');
          expect(reactive.single['hitTest'], isTrue);
          expect(reactive.single['matchingPublication'], isTrue);
          expect(
            reactive.single['content'],
            empty ? 'empty_board' : 'draw_submitted',
          );
          expect(trace.capture.any((r) => r['stage'] == 'shell_ready'), isTrue);
          trace.stop();
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
        }
        await tester.pumpWidget(const SizedBox());
        bootstrap.dispose();
        await recovery.stream.close();
        await finishBoardWork(tester, db.close());
      }
    },
  );
}
