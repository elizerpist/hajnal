import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

// Reproducible software controls; no phone data or paired engine frame claims.
void main() {
  testWidgets(
    'Alkony III station phases and real manual camera exports',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final directory = Directory(
        Platform.environment['OSVENY_EVIDENCE_ROOT'] ??
            'evidence/osveny-trace-v2/legacy-controls',
      )..createSync(recursive: true);
      final samples = <Map<String, Object?>>[];
      addTearDown(
        () => File('${directory.path}/raw.json').writeAsString(
          jsonEncode({
            'environment':
                'Ubuntu proot ARM64; Flutter 3.41.4 debug software raster; SQLite NativeDatabase.memory; no ADB',
            'sourceBase': '65fcda426720dde4bceabeb21dd28f748b9319fe',
            'fixture':
                'osveny-v1 roads 8/50; same four stations, fenyszovo replaced by viharkertesz; seed466; rev42; stock10/type; serial8; 412x892 DPR1; Extended/3D/fullscreen',
            'samples': samples,
          }),
        ),
      );
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = call.arguments['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      Future<void> tap(Finder finder) async {
        expect(finder, findsOneWidget);
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> until(bool Function() done) async {
        final clock = Stopwatch()..start();
        while (!done() && clock.elapsed < const Duration(seconds: 15)) {
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
        }
        expect(
          done(),
          isTrue,
          reason: 'expected real app endpoint within the manual window',
        );
      }

      for (final roads in [8, 50]) {
        final fixture = osvenyStationFixture(roads);
        final stations = fixture.stations;
        final db = HajnalDatabase(NativeDatabase.memory());
        final repo = WaterBoardRepository(db, choose: (_) => 0);
        await repo.load();
        await db.customStatement('DELETE FROM water_tiles');
        await db.customStatement('DELETE FROM water_inventory');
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
        for (final type in TileType.values) {
          await db.customStatement(
            'INSERT INTO water_inventory(type,count) VALUES (?,10)',
            [type.name],
          );
        }
        Future<void> reset() async {
          await db.customStatement('DELETE FROM water_milestones');
          await db.customStatement('DELETE FROM water_rewards');
          for (final station in stations.values) {
            await db.customStatement(
              'INSERT INTO water_milestones (key,"column","row",size,reached) VALUES (?,?,?,1,1)',
              [station.key, station.anchor.column, station.anchor.row],
            );
          }
          await db.customStatement(
            "UPDATE water_game SET revision=42,perspective=1,tile_engine='extended',board_seed=466,placement_serial=8,show_station_cards=0 WHERE id=1",
          );
        }

        await reset();
        final controller = WaterController(repo);
        final trace = BoardDiagnostics();
        await tester.pumpWidget(
          MaterialApp(
            home: WaterPage(controller: controller, diagnostics: trace),
          ),
        );
        await waitForWaterBoard(tester, complete: true);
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
          await waitForWaterBoard(tester, complete: true);
          await tap(find.byTooltip('Teljes képernyős térkép'));
          await waitForWaterBoard(tester, complete: true);
          Future<void> begin() async {
            await tap(find.byTooltip('Diagnosztikai terminál'));
            await tap(find.text('20 mp mérés indítása'));
            expect(trace.lagCapture, isTrue);
            expect(trace.capture, isEmpty);
            await tap(find.byTooltip('Bezárás'));
          }

          Future<void> export(
            String name,
            Map<String, Object?> metadata,
            String action,
          ) async {
            await until(
              () => trace.capture.any((r) => r['stage'] == 'draw_submitted'),
            );
            await tap(find.byTooltip('Diagnosztikai terminál'));
            await tap(find.text('Mérés leállítása'));
            copied = null;
            await tap(find.text('Másolás a vágólapra'));
            await until(() => copied != null);
            expect(copied, contains('UI/raster unpaired'));
            expect(copied, contains('schema=2'));
            expect(copied, contains('"action":"$action"'));
            expect(copied, contains('draw_submitted'));
            expect(utf8.encode(copied!).length, lessThanOrEqualTo(256 * 1024));
            File('${directory.path}/$name.txt').writeAsStringSync(copied!);
            samples.add({
              ...metadata,
              'action': action,
              'export': '$name.txt',
              'report': jsonDecode(trace.report),
            });
            stdout.writeln('ALKONY_III $name valid-draw');
            await tap(find.byTooltip('Bezárás'));
          }

          for (final zoom in [1.0, 2.0]) {
            while (controller.zoom < zoom) {
              controller.zoomIn();
            }
            while (controller.zoom > zoom) {
              controller.zoomOut();
            }
            controller.move(
              7 - controller.origin.column,
              4 - controller.origin.row,
            );
            await tester.pumpAndSettle();
            await waitForWaterBoard(tester, complete: true);
            for (final action in ['pan', 'zoom']) {
              final before = tester
                  .widget<WaterBoardView>(find.byType(WaterBoardView))
                  .frame!
                  .visibleCells
                  .toSet();
              await begin();
              await tap(
                find.byTooltip(
                  action == 'pan'
                      ? 'Nézet jobbra'
                      : zoom == 1
                      ? 'Nagyítás'
                      : 'Kicsinyítés',
                ),
              );
              final after = tester
                  .widget<WaterBoardView>(find.byType(WaterBoardView))
                  .frame!
                  .visibleCells
                  .toSet();
              await export('$roads-${theme.name}-$zoom-$action', {
                'roads': roads,
                'theme': theme.name,
                'zoom': zoom,
                'repetition': 0,
                'sameCoverage': setEquals(before, after),
                'beforeCells': before.length,
                'afterCells': after.length,
              }, action);
              if (action == 'pan') {
                controller.move(-1, 0);
              } else if (zoom == 1) {
                controller.zoomOut();
              } else {
                controller.zoomIn();
              }
              await tester.pumpAndSettle();
            }
          }
          if (theme == MapArtworkTheme.dusk) {
            while (controller.zoom > .5) {
              controller.zoomOut();
            }
            for (var repetition = 0; repetition <= 10; repetition++) {
              await finishBoardWork(tester, () async {
                await reset();
                await controller.refresh();
              }());
              controller.move(
                7 - controller.origin.column,
                7 - controller.origin.row,
              );
              await tester.pumpAndSettle();
              await waitForWaterBoard(tester, complete: true);
              expect(controller.state!.revision, 42);
              expect(controller.state!.placementSerial, 8);
              expect(controller.state!.counts, fixture.counts);
              await tap(find.byTooltip('Fényszövő'));
              await begin();
              await tap(find.text('3×3'));
              await until(
                () => trace.capture.any((r) => r['stage'] == 'draw_submitted'),
              );
              if (repetition == 0) {
                expect(
                  trace.capture.any((r) => r['stage'] == 'templates_ready'),
                  isTrue,
                );
                expect(
                  trace.capture.any((r) => r['stage'] == 'decode_timings'),
                  isTrue,
                );
              }
              await export(
                '$roads-station-${repetition == 0 ? 'cold' : repetition}',
                {
                  'roads': roads,
                  'theme': theme.name,
                  'zoom': .5,
                  'visibleCells': tester
                      .widget<WaterBoardView>(find.byType(WaterBoardView))
                      .frame!
                      .visibleCells
                      .length,
                  'repetition': repetition,
                  'asset': repetition == 0
                      ? 'cold selected ground/template'
                      : 'warm selected ground/template',
                },
                'deploy_station',
              );
              expect(controller.state!.stations['fenyszovo']!.size, 3);
              expect(controller.state!.counts, fixture.counts);
              expect(controller.state!.placementSerial, 8);
              expect(controller.state!.revision, 43);
            }
          } else {
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          }
        }
        await tester.pumpWidget(const SizedBox());
        await finishBoardWork(tester, controller.close());
        controller.dispose();
        await finishBoardWork(tester, db.close());
      }
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
