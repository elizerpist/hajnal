import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

// Software widget controls only. Engine/raster and physical display stay unpaired.
void main() {
  final label = Platform.environment['OSVENY_LABEL'] ?? 'ci-control';
  final all = <Map<String, Object?>>[];
  for (final roads in [8, 50]) {
    for (final zoom in [1, 2]) {
      testWidgets(
        'lag controls roads=$roads zoom=$zoom',
        (tester) async {
          Future<void> completeDatabase(Future<void> work) async {
            var done = false;
            Object? error;
            work.then(
              (_) => done = true,
              onError: (Object e) {
                error = e;
                done = true;
              },
            );
            final deadline = Stopwatch()..start();
            while (!done && deadline.elapsed < const Duration(seconds: 15)) {
              await tester.pump();
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 2)),
              );
            }
            expect(
              done,
              isTrue,
              reason: 'fixture database reset did not complete',
            );
            if (error != null) throw error!;
          }

          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(() async {
            await Directory('evidence/osveny-lag').create(recursive: true);
            await File('evidence/osveny-lag/$label.json').writeAsString(
              jsonEncode({
                'environment':
                    'Ubuntu proot ARM64 Flutter 3.41.4 debug software raster; no ADB',
                'fixture':
                    'osveny-v1, seed=466, 412x892 DPR1, classic/Extended/3D/fullscreen',
                'sourceBase': '63ee2f9610516f5ac19112e2e62a657bb784eaa6',
                'samples': all,
              }),
            );
          });
          final db = HajnalDatabase(NativeDatabase.memory());
          final repo = WaterBoardRepository(db, choose: (_) => 0);
          await repo.load();
          await db.customStatement('DELETE FROM water_tiles');
          await db.customStatement('DELETE FROM water_milestones');
          final fixture = osvenyFixture(roads);
          for (final station in fixture.stations.values) {
            await db.customStatement(
              'INSERT INTO water_milestones (key,"column","row",size,reached) VALUES (?,?,?,1,1)',
              [station.key, station.anchor.column, station.anchor.row],
            );
          }
          for (final tile in fixture.tiles) {
            await db.customStatement(
              'INSERT INTO water_tiles ("column","row",type,turns,variant_id,visual_seed,art_version) VALUES (?,?,?,0,?,?,1)',
              [
                tile.column,
                tile.row,
                tile.type.name,
                tile.variantId,
                tile.visualSeed,
              ],
            );
          }
          await db.customStatement(
            "UPDATE water_game SET perspective=1, tile_engine='extended', board_seed=466, placement_serial=8, show_station_cards=0 WHERE id=1",
          );
          for (final type in TileType.values) {
            await db.customStatement(
              'INSERT INTO water_inventory(type,count) VALUES (?,10)',
              [type.name],
            );
          }
          final trace = BoardDiagnostics();
          final c = WaterController(repo);
          addTearDown(() async {
            await tester.pumpWidget(const SizedBox());
            await completeDatabase(c.close());
            c.dispose();
            await completeDatabase(db.close());
          });
          await tester.pumpWidget(
            MaterialApp(
              home: WaterPage(controller: c, diagnostics: trace),
            ),
          );
          await waitForWaterBoard(tester, complete: true);
          await tester.tap(find.byTooltip('Teljes képernyős térkép'));
          await tester.pumpAndSettle();
          await waitForWaterBoard(tester, complete: true);
          c.move(7 - c.origin.column, 4 - c.origin.row);
          if (zoom == 2) {
            c.zoomIn();
            c.zoomIn();
          }
          await tester.pumpAndSettle();
          await waitForWaterBoard(tester, complete: true);
          for (final action in ['pan', 'zoom', 'place']) {
            for (var repetition = 0; repetition < 10; repetition++) {
              if (action == 'place') {
                final frame = tester
                    .widget<WaterBoardView>(find.byType(WaterBoardView))
                    .frame!;
                final target = frame.visibleTargets
                    .where(
                      (p) => p.cell == const Cell(11, 7) && p.markerVisible,
                    )
                    .firstOrNull;
                expect(
                  target,
                  isNotNull,
                  reason: 'repeatable warm target must stay visible',
                );
                final topLeft = tester.getTopLeft(find.byType(WaterBoardView));
                await tester.tapAt(topLeft + target!.center);
                await tester.pumpAndSettle();
                expect(c.canPlace, isTrue, reason: '${c.diagnosticState()}');
                await waitForWaterBoard(tester, complete: true);
              }
              trace.startLagCapture({'appSha': label});
              if (action == 'pan') {
                await tester.tap(find.byTooltip('Nézet jobbra'));
              } else if (action == 'zoom') {
                await tester.tap(
                  find.byTooltip(zoom == 1 ? 'Nagyítás' : 'Kicsinyítés'),
                );
              } else {
                await tester.tap(find.text('Lerakás'));
              }
              final wait = Stopwatch()..start();
              while (wait.elapsed < const Duration(seconds: 15) &&
                  !trace.capture.any((r) => r['stage'] == 'draw_submitted')) {
                await tester.pump();
                await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 5)),
                );
              }
              trace.stop();
              final report = jsonDecode(trace.report) as Map<String, dynamic>;
              all.add({
                'roads': roads,
                'stations': 4,
                'zoom': zoom,
                'action': action,
                'repetition': repetition,
                'report': report,
              });
              stdout.writeln(
                'OSVENY $roads/$zoom/$action/$repetition draw=${trace.capture.any((r) => r['stage'] == 'draw_submitted')}',
              );
              expect(
                trace.capture.any((r) => r['stage'] == 'draw_submitted'),
                isTrue,
                reason:
                    '$roads/$zoom/$action/$repetition: ${trace.shortReport}',
              );
              final readiness = trace.capture.lastWhere(
                (r) => r['stage'] == 'asset_readiness',
              );
              final paint = trace.capture.lastWhere(
                (r) => r['stage'] == 'paint_counts',
              );
              expect(
                readiness['ready'],
                isTrue,
                reason:
                    'a background catalog request must not imply a blocked warm draw',
              );
              expect(paint['pictures_drawn'], paint['pictures_attempted']);
              if (action == 'pan') {
                c.move(-1, 0);
              }
              if (action == 'zoom') {
                zoom == 1 ? c.zoomOut() : c.zoomIn();
              }
              if (action == 'place') {
                expect(c.state!.tiles.length, roads + 1);
                await completeDatabase(() async {
                  await db.customStatement(
                    'DELETE FROM water_tiles WHERE "column"=11 AND "row"=7',
                  );
                  await db.customStatement(
                    'UPDATE water_game SET revision=revision+1, placement_serial=8 WHERE id=1',
                  );
                  await db.customStatement(
                    'UPDATE water_inventory SET count=10',
                  );
                  await c.refresh();
                }());
              }
              await tester.pumpAndSettle();
              await waitForWaterBoard(tester, complete: true);
            }
          }
        },
        timeout: const Timeout(Duration(minutes: 8)),
      );
    }
  }
}
