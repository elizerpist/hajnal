import 'dart:io';
import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/app/hajnal_app.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/application/water_entry_diagnostics.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';
import '../dashboard/dashboard_layout_test.dart' show Store, Picker;
import 'support/board_test_helpers.dart';

void main() {
  testWidgets(
    'armed legacy trace on production entry leads to a real manual clipboard capture',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> until(bool Function() done) async {
        final watch = Stopwatch()..start();
        while (!done() && watch.elapsed < const Duration(seconds: 20)) {
          await tester.pump(const Duration(milliseconds: 16));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
        }
        if (!done()) {
          final dir = Directory('evidence/osveny-trace-v2')
            ..createSync(recursive: true);
          final c = tester
              .widget<WaterBoardView>(find.byType(WaterBoardView).first)
              .controller;
          File(
            '${dir.path}/mixed-failure.json',
          ).writeAsStringSync(c.diagnostics!.report);
        }
        expect(done(), isTrue);
      }

      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final db = HajnalDatabase(NativeDatabase.memory());
      final repository = WaterBoardRepository(db);
      await repository.load();
      await db.customStatement(
        'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
        ['lookout', 2, 7, 1, 1],
      );
      await db.customStatement(
        "INSERT OR REPLACE INTO water_inventory(type,count) VALUES ('straight',4)",
      );
      await db.customStatement(
        "UPDATE water_game SET perspective=1,tile_engine='extended',show_station_cards=1 WHERE id=1",
      );
      final recovery = Store();
      final bootstrap = BootstrapController(recovery, DateTime.now);
      final entryDiagnostics = WaterEntryDiagnostics();
      await tester.pumpWidget(
        HajnalApp(
          controller: bootstrap,
          picker: Picker(),
          waterBoard: repository,
          waterEntryDiagnostics: entryDiagnostics,
        ),
      );
      recovery.stream.add(ActiveRecovery(1, DateTime(2026, 1, 1)));
      await tester.pumpAndSettle();
      final automatic = entryDiagnostics.arm({'appSha': 'trace-v2-legacy'});
      automatic.startPlacementTrace({'appSha': 'trace-v2-legacy'});
      await tester.tap(find.text('Mérföldkövek'));
      await tester.pumpAndSettle();
      await waitForWaterBoard(tester, complete: true);
      final controller = tester
          .widget<WaterBoardView>(find.byType(WaterBoardView).first)
          .controller;
      expect(
        controller.diagnostics!.recording,
        isTrue,
        reason: 'the real entry carries the explicitly armed legacy trace',
      );
      await tester.tap(find.byTooltip('Diagnosztikai terminál').first);
      await tester.pumpAndSettle();
      expect(find.text('20 mp mérés indítása'), findsOneWidget);
      expect(find.text('Mérés leállítása'), findsNothing);
      await tester.tap(find.text('Másolás a vágólapra'));
      await tester.pumpAndSettle();
      await until(() => copied != null);
      expect(copied, contains('Nincs kézi felvétel'));
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(find.text('20 mp mérés indítása'));
      await tester.pump();
      expect(controller.diagnostics!.lagCapture, isTrue);
      await tester.tap(find.byTooltip('Bezárás').last);
      await tester.pumpAndSettle();
      final frame = tester
          .widget<WaterBoardView>(find.byType(WaterBoardView).first)
          .frame!;
      final target = frame.visibleTargets.firstWhere((t) => t.markerVisible);
      await tester.ensureVisible(find.byType(WaterBoardView).first);
      await tester.tapAt(
        tester.getTopLeft(find.byType(WaterBoardView).first) + target.center,
      );
      await tester.pump();
      await waitForWaterBoard(tester, complete: true);
      await tester.ensureVisible(find.text('Lerakom a lapkát'));
      await tester.tap(find.text('Lerakom a lapkát'));
      await until(
        () => controller.diagnostics!.capture.any(
          (r) =>
              r['stage'] == 'draw_submitted' &&
              r['op'] == controller.diagnostics!.lastOperation,
        ),
      );
      await waitForWaterBoard(tester, complete: true);
      await tester.ensureVisible(find.byTooltip('Nézet jobbra'));
      await tester.tap(find.byTooltip('Nézet jobbra'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Nagyítás'));
      await tester.tap(find.byTooltip('Nagyítás'));
      await tester.pumpAndSettle();
      // Actual compact scroll, with the map still visible at the final offset.
      await tester.ensureVisible(find.byType(WaterBoardView).first);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -40),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(WaterBoardView).first);
      await tester.ensureVisible(find.byTooltip('Kicsinyítés'));
      await tester.tap(find.byTooltip('Kicsinyítés'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Nézet balra'));
      await tester.pumpAndSettle();
      for (var image = 0; image < 2; image++) {
        stdout.writeln(
          'PHOTO $image manual=${controller.diagnostics!.manualRecording}',
        );
        final station = find.byKey(
          const ValueKey(('station-card-semantics', 'lookout')),
        );
        expect(station, findsOneWidget);
        await tester.ensureVisible(station);
        await tester.tapAt(tester.getCenter(station));
        final before = controller.diagnostics!.capture
            .where((r) => r['stage'] == 'image_content_submit')
            .length;
        await until(
          () =>
              controller.diagnostics!.capture
                  .where((r) => r['stage'] == 'image_content_submit')
                  .length >
              before,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(RewardPage),
            matching: find.byTooltip('Vissza'),
          ),
        );
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Diagnosztikai terminál').first);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 21));
      expect(controller.diagnostics!.manualRecording, isFalse);
      expect(find.text('20 mp mérés indítása'), findsOneWidget);
      copied = null;
      await tester.tap(find.text('Másolás a vágólapra'));
      await tester.pumpAndSettle();
      await until(() => copied != null);
      expect(copied, contains('schema=2'));
      expect(copied, contains('UI/raster unpaired'));
      expect(copied, contains('pointer_down'));
      expect(copied, contains('draw_submitted'));
      expect(copied, contains('Lerakás'));
      expect(copied, contains('scroll_frame_submitted'));
      expect(copied, contains('provider_load_start'));
      expect(copied, contains('image_content_submit'));
      expect(copied, contains('map_usable'));
      for (final action in [
        'place',
        'pan',
        'zoom',
        'scroll',
        'photo_open',
        'photo_close',
      ]) {
        expect(copied, contains('"action":"$action"'));
      }
      final ordered =
          (jsonDecode(controller.diagnostics!.report)['events'] as List)
              .cast<Map<String, dynamic>>();
      final placed = ordered.firstWhere((r) => r['stage'] == 'published');
      expect(
        ordered.any(
          (r) =>
              r['op'] == placed['op'] &&
              r['stage'] == 'state_publish_begin' &&
              (r['us'] as int) <= (placed['us'] as int),
        ),
        isTrue,
        reason: 'road state publication has its own measured boundary',
      );
      for (var n = 1; n < ordered.length; n++) {
        expect(ordered[n]['us'], greaterThanOrEqualTo(ordered[n - 1]['us']));
      }
      for (final row in ordered.where((r) => r['stage'] == 'retained_counts')) {
        expect(
          row['surface_end_us'],
          greaterThanOrEqualTo(row['surface_start_us']),
        );
        expect(
          row['retained_end_us'],
          greaterThanOrEqualTo(row['surface_end_us']),
        );
        expect(row['us'], greaterThanOrEqualTo(row['retained_end_us']));
      }
      final dir = Directory('evidence/osveny-trace-v2')
        ..createSync(recursive: true);
      File('${dir.path}/production-mixed.txt').writeAsStringSync(copied!);
      File('${dir.path}/production-mixed.json').writeAsStringSync(
        jsonEncode(jsonDecode(controller.diagnostics!.report)),
      );
      copied = null;
      await tester.tap(find.text('20 mp mérés indítása'));
      await tester.pump();
      await tester.tap(find.byTooltip('Bezárás').last);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 21));
      expect(
        controller.diagnostics!.capture,
        isEmpty,
        reason: 'idle new window cannot reuse previous operations',
      );
      await tester.tap(find.byTooltip('Diagnosztikai terminál').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Másolás a vágólapra'));
      await until(() => copied != null);
      expect(copied, contains('FROZEN'));
      expect(copied, isNot(contains('"action":')));
      File(
        '${dir.path}/production-expired-idle.txt',
      ).writeAsStringSync(copied!);
      await tester.pumpWidget(const SizedBox());
      bootstrap.dispose();
      await recovery.stream.close();
      await db.close();
    },
  );
}
