import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/app/hajnal_app.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/water_entry_diagnostics.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';

import '../dashboard/dashboard_layout_test.dart' show Store, Picker;
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

// Reproducible CPU/software controls, never phone latency or paired GPU data.
void main() {
  testWidgets(
    'same-board old/new main-menu, camera and placement controls',
    (tester) async {
      final full = Platform.environment['RENDER_AB_FULL'] == '1';
      final repetitions = int.parse(
        Platform.environment['RENDER_AB_REPETITIONS'] ?? (full ? '10' : '1'),
      );
      final modeFilter = Platform.environment['RENDER_AB_MODE'];
      final rows = <Map<String, Object?>>[];
      final output = Platform.environment['RENDER_AB_OUTPUT'];
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => BoardMetrics.enabled = false);
      addTearDown(() {
        if (output == null) return;
        final file = File(output)..parent.createSync(recursive: true);
        file.writeAsStringSync(
          jsonEncode({
            'base': 'b68be8a3531a86ac4967f2e5fc992f86b9d42e79',
            'environment':
                'Ubuntu proot ARM64 Flutter test debug/JIT software Skia; SQLite memory; 412x892 DPR1; no Android profile, no paired engine/GPU data',
            'coldDefinition':
                'new route-owned picture cache; process/bundle/Skia caches may be warm',
            'percentile': 'nearest rank p95; samples grouped by operation',
            'repetitions': repetitions,
            'rows': rows,
          }),
        );
      });

      Future<void> until(bool Function() condition, String reason) async {
        final time = Stopwatch()..start();
        while (!condition() && time.elapsed < const Duration(seconds: 45)) {
          // Route/reward animations need advancing test time to present content.
          await tester.pump(const Duration(milliseconds: 16));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
        }
        expect(condition(), isTrue, reason: reason);
      }

      Future<void> tap(Finder finder) async {
        expect(finder, findsOneWidget);
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> loadFixture(
        HajnalDatabase db,
        WaterState fixture, {
        bool perspective = true,
        bool extended = true,
        bool cards = false,
      }) => finishBoardWork(tester, () async {
        await db.customStatement('DELETE FROM water_tiles');
        await db.customStatement('DELETE FROM water_milestones');
        await db.customStatement('DELETE FROM water_rewards');
        await db.customStatement('DELETE FROM water_inventory');
        for (final tile in fixture.tiles) {
          await db.customStatement(
            'INSERT INTO water_tiles ("column","row",type,turns,variant_id,visual_seed,art_version) VALUES (?,?,?,?,?,?,?)',
            [
              tile.column,
              tile.row,
              tile.type.name,
              tile.turns,
              tile.variantId,
              tile.visualSeed,
              tile.artVersion,
            ],
          );
        }
        for (final station in fixture.stations.values) {
          await db.customStatement(
            'INSERT INTO water_milestones (key,"column","row",size,reached) VALUES (?,?,?,?,?)',
            [
              station.key,
              station.anchor.column,
              station.anchor.row,
              station.size,
              station.reached ? 1 : 0,
            ],
          );
        }
        for (final type in TileType.values) {
          await db.customStatement(
            'INSERT INTO water_inventory(type,count) VALUES (?,10)',
            [type.name],
          );
        }
        await db.customStatement(
          'UPDATE water_game SET revision=42,perspective=?,tile_engine=?,board_seed=466,placement_serial=8,show_station_cards=? WHERE id=1',
          [perspective ? 1 : 0, extended ? 'extended' : 'basic', cards ? 1 : 0],
        );
      }());

      Map<String, Object?> counters() => {
        'worldBuilds': BoardMetrics.worldBuilds,
        'localBuilds': BoardMetrics.localBuilds,
        'contourBuilds': BoardMetrics.contourBuilds,
        'imagePreparations': BoardMetrics.imagePreparations,
        'landClipBuilds': BoardMetrics.landClipBuilds,
        'templateBuilds': BoardMetrics.templateBuilds,
      };

      Future<void> record(
        BoardDiagnostics trace,
        Map<String, Object?> metadata,
        Future<void> Function() action, {
        bool armed = false,
        String terminal = 'draw_submitted',
        String? summaryTerminal,
        bool stopAfter = true,
      }) async {
        if (!armed) {
          trace.startLagCapture({'appSha': 'software-ab', ...metadata});
        }
        BoardMetrics.enabled = true;
        BoardMetrics.reset();
        final time = Stopwatch()..start();
        await action();
        try {
          await until(
            () => trace.capture.any((r) => r['stage'] == terminal),
            'no $terminal for $metadata',
          );
        } catch (_) {
          stdout.writeln('RENDER_AB_FAILED ${trace.report}');
          rethrow;
        }
        final wallUs = time.elapsedMicroseconds;
        if (stopAfter) trace.stop();
        final report = jsonDecode(trace.report) as Map<String, dynamic>;
        for (final field in [
          'dropped',
          'lossesDropped',
          'hudDropped',
          'operationSummariesDropped',
          'operationDetailsDropped',
          'unpairedFramesDropped',
        ]) {
          expect(report[field] ?? 0, 0, reason: '$metadata $field');
        }
        expect(report['losses'], isEmpty);
        final operations = report['operations'] as List;
        expect(operations, isNotEmpty);
        expect(operations.last['terminal_stage'], summaryTerminal ?? terminal);
        if (metadata['mode'] == 'new' &&
            const {'pan', 'zoom'}.contains(metadata['action'])) {
          for (final entry in counters().entries) {
            expect(entry.value, 0, reason: '$metadata camera ${entry.key}');
          }
          final events = (report['events'] as List).cast<Map>();
          for (final event in events.where(
            (event) => event['stage'] == 'retained_counts',
          )) {
            expect(
              event['created'] ?? 0,
              0,
              reason: '$metadata retained record',
            );
          }
        }
        rows.add({
          ...metadata,
          'harnessElapsed_us': wallUs,
          'counters': counters(),
          'report': report,
        });
        stdout.writeln('RENDER_AB ${jsonEncode(metadata)} $terminal');
      }

      for (final prepared in [false, true]) {
        final mode = prepared ? 'new' : 'old';
        if (modeFilter != null && modeFilter != mode) continue;
        Future<void> waitForCompleteWorld() async {
          await waitForWaterBoard(tester);
          if (prepared) {
            await until(
              () => find
                  .byKey(const Key('water-world-complete'))
                  .evaluate()
                  .isNotEmpty,
              'camera/edit controls start after complete world preparation',
            );
          }
        }

        // Entry starts at the actual dashboard control, with capture prearmed.
        for (final roads in full ? [0, 8, 50] : [8]) {
          final fixture = roads == 0
              ? osvenyFixture(0).copyWith(stations: const {})
              : osvenyStationFixture(roads);
          final db = HajnalDatabase(NativeDatabase.memory());
          final repo = WaterBoardRepository(db, choose: (_) => 0);
          await finishBoardWork(tester, repo.load());
          await loadFixture(db, fixture);
          for (var i = 0; i < repetitions; i++) {
            final recovery = Store();
            final bootstrap = BootstrapController(
              recovery,
              () => DateTime(2026, 12, 11),
            );
            final settings = WaterEntryDiagnostics(
              usePreparedTerrain: prepared,
            );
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
            for (final cache in ['cold-route', 'warm-route']) {
              final trace = settings.arm({'appSha': 'software-ab'});
              await record(
                trace,
                {
                  'mode': mode,
                  'roads': roads,
                  'action': 'open',
                  'cache': cache,
                  'repetition': i,
                },
                () async {
                  await tester.tap(find.text('Mérföldkövek'));
                  await tester.pumpAndSettle();
                  await until(
                    () => find.byType(WaterPage).evaluate().isNotEmpty,
                    'actual main-menu route opens',
                  );
                  await waitForWaterBoard(tester);
                },
                armed: true,
                terminal: roads == 0 ? 'empty_board' : 'draw_submitted',
              );
              expect(
                trace.capture.any((r) => r['stage'] == 'route_start'),
                isTrue,
              );
              await tap(find.byType(BackButton));
            }
            await tester.pumpWidget(const SizedBox());
            await tester.pumpAndSettle();
            bootstrap.dispose();
            await recovery.stream.close();
          }
          await finishBoardWork(tester, db.close());
        }

        // Rows cover each control axis without claiming a reduced fixture is faster.
        final cases = full
            ? [
                (0, false, false, false, MapArtworkTheme.classic),
                (8, false, true, true, MapArtworkTheme.classic),
                (8, true, false, false, MapArtworkTheme.dusk),
                (8, true, true, false, MapArtworkTheme.dusk),
                (50, true, true, true, MapArtworkTheme.classic),
                (50, true, true, false, MapArtworkTheme.classic),
                (50, true, true, true, MapArtworkTheme.dusk),
                (50, true, true, false, MapArtworkTheme.dusk),
              ]
            : [(8, true, true, false, MapArtworkTheme.dusk)];
        for (final config in cases) {
          final (roads, perspective, extended, cards, theme) = config;
          final fixture = roads == 0
              ? osvenyFixture(0).copyWith(stations: const {})
              : osvenyStationFixture(roads);
          final db = HajnalDatabase(NativeDatabase.memory());
          final repo = WaterBoardRepository(db, choose: (_) => 0);
          await finishBoardWork(tester, repo.load());
          await loadFixture(
            db,
            fixture,
            perspective: perspective,
            extended: extended,
            cards: cards,
          );
          final controller = WaterController(repo);
          final trace = BoardDiagnostics();
          await tester.pumpWidget(
            MaterialApp(
              home: WaterPage(
                controller: controller,
                diagnostics: trace,
                usePreparedTerrain: prepared,
              ),
            ),
          );
          await waitForCompleteWorld();
          if (theme == MapArtworkTheme.dusk) {
            await tap(find.text('Alkony'));
            await until(
              () =>
                  tester
                      .widget<WaterBoardView>(find.byType(WaterBoardView))
                      .theme ==
                  theme,
              'requested artwork must be ready',
            );
          }
          await tap(find.byTooltip('Teljes képernyős térkép'));
          controller.move(
            7 - controller.origin.column,
            4 - controller.origin.row,
          );
          await tester.pumpAndSettle();
          await waitForCompleteWorld();
          for (final zoom in full ? [0.5, 0.75, 1.0, 2.0] : [1.0]) {
            while (controller.zoom > zoom) {
              controller.zoomOut();
            }
            while (controller.zoom < zoom) {
              controller.zoomIn();
            }
            await tester.pumpAndSettle();
            await waitForCompleteWorld();
            final meta = <String, Object?>{
              'mode': mode,
              'roads': roads,
              'perspective': perspective,
              'extended': extended,
              'cards': cards,
              'theme': theme.name,
              'zoom': zoom,
            };
            for (final action in ['pan', 'zoom']) {
              for (var i = 0; i < repetitions; i++) {
                final before = controller.cameraChanges.value;
                if (action == 'pan' && !controller.canMove(-1, 0)) {
                  await record(
                    trace,
                    {
                      ...meta,
                      'action': action,
                      'repetition': i,
                      'outcome': 'camera_bounds',
                    },
                    () async {
                      controller.move(-1, 0);
                    },
                    terminal: 'rejected',
                  );
                  expect(controller.cameraChanges.value, before);
                  continue;
                }
                await record(
                  trace,
                  {...meta, 'action': action, 'repetition': i},
                  () async {
                    await tester.tap(
                      find.byTooltip(
                        action == 'pan'
                            ? 'Nézet balra'
                            : zoom == 2
                            ? 'Kicsinyítés'
                            : 'Nagyítás',
                      ),
                    );
                  },
                  terminal: roads == 0 ? 'empty_board' : 'draw_submitted',
                );
                expect(controller.cameraChanges.value, greaterThan(before));
                if (action == 'pan') {
                  controller.move(1, 0);
                } else {
                  zoom == 2 ? controller.zoomIn() : controller.zoomOut();
                }
                await tester.pumpAndSettle();
                await waitForCompleteWorld();
              }
            }
          }
          if (roads > 0 && extended && !cards) {
            while (controller.zoom > .5) {
              controller.zoomOut();
            }
            for (final action in ['place', 'deploy_station']) {
              for (var i = 0; i < repetitions; i++) {
                await loadFixture(
                  db,
                  fixture,
                  perspective: perspective,
                  extended: extended,
                  cards: cards,
                );
                await finishBoardWork(tester, controller.refresh());
                controller.move(
                  7 - controller.origin.column,
                  7 - controller.origin.row,
                );
                await tester.pumpAndSettle();
                await waitForCompleteWorld();
                if (action == 'place') {
                  final view = tester.widget<WaterBoardView>(
                    find.byType(WaterBoardView),
                  );
                  final target = view.frame!.visibleTargets.firstWhere(
                    (target) => target.cell == const Cell(11, 7),
                  );
                  await tester.tapAt(
                    tester.getTopLeft(find.byType(WaterBoardView)) +
                        target.center,
                  );
                  await tester.pumpAndSettle();
                  expect(controller.canPlace, isTrue);
                  await waitForCompleteWorld();
                } else {
                  await tap(find.byTooltip('Fényszövő'));
                }
                await record(
                  trace,
                  {
                    'mode': mode,
                    'roads': roads,
                    'action': action,
                    'theme': theme.name,
                    'perspective': perspective,
                    'extended': extended,
                    'cards': cards,
                    'zoom': .5,
                    'repetition': i,
                  },
                  () => tester.tap(
                    find.text(action == 'place' ? 'Lerakás' : '3×3'),
                  ),
                );
                expect(controller.state!.revision, 43);
                if (action == 'place') {
                  expect(controller.state!.tiles.length, roads + 1);
                  expect(controller.state!.counts[TileType.straight], 9);
                } else {
                  expect(controller.state!.stations['fenyszovo']!.size, 3);
                  expect(
                    controller.state!.stations['fenyszovo']!.anchor,
                    const Cell(8, 3),
                  );
                  expect(controller.state!.counts, fixture.counts);
                  expect(controller.state!.placementSerial, 8);
                }
              }
            }
          }
          if (roads > 0 && cards) {
            while (controller.zoom > .5) {
              controller.zoomOut();
            }
            controller.move(
              3 - controller.origin.column,
              3 - controller.origin.row,
            );
            await tester.pumpAndSettle();
            await waitForCompleteWorld();
            for (var i = 0; i < repetitions; i++) {
              // Keep a real matching map paint in the same capture. A fresh
              // capture cannot pair a retained paint from an earlier session.
              trace.startLagCapture({'appSha': 'software-ab'});
              controller.zoomIn();
              await tester.pumpAndSettle();
              await waitForCompleteWorld();
              controller.zoomOut();
              await tester.pumpAndSettle();
              await waitForCompleteWorld();
              final station = find.byKey(
                const ValueKey(('station-card-semantics', 'lookout')),
              );
              expect(station, findsOneWidget);
              await record(
                trace,
                {
                  'mode': mode,
                  'roads': roads,
                  'action': 'photo_open',
                  'theme': theme.name,
                  'cards': cards,
                  'worldPaintControl': 'zoom-in-out-before-photo',
                  'repetition': i,
                },
                () => tester.tapAt(tester.getCenter(station)),
                terminal: 'image_presented',
                summaryTerminal: 'image_content_submit',
                armed: true,
                stopAfter: false,
              );
              await tester.pumpAndSettle();
              await record(
                trace,
                {
                  'mode': mode,
                  'roads': roads,
                  'action': 'photo_close',
                  'theme': theme.name,
                  'cards': cards,
                  'worldPaintControl': 'zoom-in-out-before-photo',
                  'repetition': i,
                },
                () => tester.tap(
                  find.descendant(
                    of: find.byType(RewardPage),
                    matching: find.byTooltip('Vissza'),
                  ),
                ),
                terminal: 'map_usable',
                armed: true,
              );
            }
          }
          await tester.pumpWidget(const SizedBox());
          await finishBoardWork(tester, controller.close());
          controller.dispose();
          await finishBoardWork(tester, db.close());
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 50)),
  );
}
