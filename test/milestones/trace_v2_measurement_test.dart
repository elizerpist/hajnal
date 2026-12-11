import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

// Synthetic repeatable fixture only; no phone state or engine/app epoch pairing.
void main() {
  testWidgets(
    'trace v2 warm camera and road-placement controls',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final directory = Directory(
        Platform.environment['OSVENY_EVIDENCE_ROOT'] ??
            'evidence/osveny-trace-v2',
      )..createSync(recursive: true);
      final samples = <Map<String, Object?>>[];
      final label = Platform.environment['TRACE_V2_LABEL'] ?? 'candidate';
      addTearDown(
        () => File('${directory.path}/controls-$label.json').writeAsString(
          jsonEncode({
            'base': '63515fa00f9e59621ed21be381e4e32d7b2f2b10',
            'environment':
                'Ubuntu proot ARM64; Flutter 3.41.4 debug JIT software raster; SQLite NativeDatabase.memory; no ADB; raw engine frames unavailable',
            'fixture':
                'osveny-v1; seed466; same 4 stations; stock10/type; 412x892 DPR1; Extended/3D/fullscreen',
            'optimization': 'none; diagnostic candidate',
            'samples': samples,
          }),
        ),
      );
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> until(bool Function() done) async {
        final clock = Stopwatch()..start();
        while (!done() && clock.elapsed < const Duration(seconds: 15)) {
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 3)),
          );
        }
        expect(done(), isTrue);
      }

      for (final roads in [8, 50]) {
        final db = HajnalDatabase(NativeDatabase.memory());
        final repo = WaterBoardRepository(db, choose: (_) => 0);
        await repo.load();
        final fixture = osvenyFixture(roads);
        await db.customStatement('DELETE FROM water_tiles');
        await db.customStatement('DELETE FROM water_milestones');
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
        for (final type in fixture.counts.keys) {
          await db.customStatement(
            'INSERT OR REPLACE INTO water_inventory(type,count) VALUES (?,10)',
            [type.name],
          );
        }
        await db.customStatement(
          "UPDATE water_game SET revision=42,perspective=1,tile_engine='extended',board_seed=466,placement_serial=8,show_station_cards=0 WHERE id=1",
        );
        final c = WaterController(repo), trace = BoardDiagnostics();
        await tester.pumpWidget(
          MaterialApp(
            home: WaterPage(controller: c, diagnostics: trace),
          ),
        );
        await waitForWaterBoard(tester);
        for (final theme in MapArtworkTheme.values) {
          await tap(
            find.text(theme == MapArtworkTheme.classic ? 'Régi' : 'Alkony'),
          );
          await until(
            () =>
                tester
                    .widget<WaterBoardView>(find.byType(WaterBoardView))
                    .theme ==
                theme,
          );
          await tap(find.byTooltip('Teljes képernyős térkép'));
          for (final zoom in [1.0, 2.0, .5]) {
            while (c.zoom < zoom) {
              c.zoomIn();
            }
            while (c.zoom > zoom) {
              c.zoomOut();
            }
            c.move(7 - c.origin.column, 4 - c.origin.row);
            await tester.pumpAndSettle();
            await waitForWaterBoard(tester);
            for (final action
                in zoom == .5 ? ['pan', 'zoom'] : ['pan', 'zoom', 'place']) {
              for (var repeat = 0; repeat < 10; repeat++) {
                if (action == 'place') {
                  final frame = tester
                      .widget<WaterBoardView>(find.byType(WaterBoardView))
                      .frame!;
                  final target = frame.visibleTargets.firstWhere(
                    (p) =>
                        p.cell.column == 11 &&
                        p.cell.row == 7 &&
                        p.markerVisible,
                  );
                  await tester.tapAt(
                    tester.getTopLeft(find.byType(WaterBoardView)) +
                        target.center,
                  );
                  await tester.pumpAndSettle();
                  await waitForWaterBoard(tester);
                  expect(c.canPlace, isTrue);
                }
                final before = tester
                    .widget<WaterBoardView>(find.byType(WaterBoardView))
                    .frame!
                    .visibleCells
                    .toSet();
                await tap(find.byTooltip('Diagnosztikai terminál'));
                await tap(find.text('20 mp mérés indítása'));
                await tap(find.byTooltip('Bezárás'));
                await tap(
                  action == 'place'
                      ? find.text('Lerakás')
                      : find.byTooltip(
                          action == 'pan'
                              ? 'Nézet jobbra'
                              : zoom == 2
                              ? 'Kicsinyítés'
                              : 'Nagyítás',
                        ),
                );
                await until(
                  () => trace.capture.any(
                    (r) => const {
                      'draw_submitted',
                      'empty_board',
                      'rejected',
                    }.contains(r['stage']),
                  ),
                );
                final after = tester
                    .widget<WaterBoardView>(find.byType(WaterBoardView))
                    .frame!
                    .visibleCells
                    .toSet();
                if (!(zoom == .5 && action == 'pan')) {
                  expect(
                    trace.capture.any((r) => r['stage'] == 'draw_submitted'),
                    isTrue,
                  );
                  if (action == 'place') {
                    expect(c.state!.tiles.length, roads + 1);
                  }
                }
                trace.stop();
                samples.add({
                  'roads': roads,
                  'theme': theme.name,
                  'zoom': zoom,
                  'action': action,
                  'repetition': repeat,
                  'sameVisibleCells': setEquals(before, after),
                  'beforeCells': before.length,
                  'afterCells': after.length,
                  'report': jsonDecode(trace.report),
                });
                if (action == 'pan' && zoom != .5) c.move(-1, 0);
                if (action == 'zoom') {
                  zoom == 2 ? c.zoomIn() : c.zoomOut();
                }
                if (action == 'place') {
                  await finishBoardWork(tester, () async {
                    await db.customStatement(
                      'DELETE FROM water_tiles WHERE "column"=11 AND "row"=7',
                    );
                    await db.customStatement(
                      'UPDATE water_inventory SET count=10',
                    );
                    await db.customStatement(
                      'UPDATE water_game SET revision=revision+1,placement_serial=8 WHERE id=1',
                    );
                    await c.refresh();
                  }());
                }
                await tester.pumpAndSettle();
                await waitForWaterBoard(tester);
              }
              stdout.writeln(
                'TRACE_V2 $roads/${theme.name}/$zoom/$action n=10',
              );
            }
          }
          await tap(find.byTooltip('Kompakt térkép'));
        }
        await tester.pumpWidget(const SizedBox());
        await finishBoardWork(tester, c.close());
        c.dispose();
        await finishBoardWork(tester, db.close());
      }
    },
    timeout: const Timeout(Duration(minutes: 15)),
  );
}
