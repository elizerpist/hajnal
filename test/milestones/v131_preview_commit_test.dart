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
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/prepared_forest_sources.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'support/board_test_helpers.dart';
import 'support/v131_dense_fixture.dart';

void main() {
  testWidgets(
    'dense UI preview commits exact ordered terrain without a second fallback',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final rows = <Map<String, Object?>>[];
      final output = Platform.environment['V131_OUTPUT'];
      addTearDown(() {
        if (output != null) File(output).writeAsStringSync(jsonEncode(rows));
      });
      final repetitions = int.parse(Platform.environment['V131_N'] ?? '1');
      final observe = Platform.environment['V131_OBSERVE'] == '1';
      final db = HajnalDatabase(NativeDatabase.memory());
      final repo = WaterBoardRepository(db, choose: (_) => 0);
      await finishBoardWork(tester, repo.load());
      await loadDenseFixture(tester, db, v131DenseFixture());
      final loaded = await finishBoardWork(tester, repo.load());
      expect(
        PathRules.geometryValid(
          loaded.tiles,
          stations: [
            for (final s in loaded.stations.values)
              CinemaFootprint(s.anchor, s.size, key: s.key),
          ],
        ),
        isTrue,
      );
      final controller = WaterController(repo);
      final trace = BoardDiagnostics();
      await tester.pumpWidget(
        MaterialApp(
          home: WaterPage(controller: controller, diagnostics: trace),
        ),
      );
      await waitForWaterBoard(tester, complete: true);
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Alkony'));
      await waitForWaterBoard(tester, complete: true);
      await tap(find.byTooltip('Teljes képernyős térkép'));
      for (final type in ['Egyenes', 'Kanyar']) {
        for (var i = 0; i < repetitions; i++) {
          await loadDenseFixture(tester, db, v131DenseFixture());
          await finishBoardWork(tester, controller.refresh());
          controller.move(
            7 - controller.origin.column,
            7 - controller.origin.row,
          );
          await tester.pumpAndSettle();
          await waitForWaterBoard(tester, complete: true);
          await tap(find.byTooltip('$type ×10'));
          await waitForWaterBoard(tester, complete: true);
          expect(
            controller.target,
            isNull,
            reason: 'selection work must start inside the measured chain',
          );
          trace.startLagCapture({
            'appSha': 'v131-software-control',
            'fixture': 'dense22-stations8',
            'type': type,
            'repetition': i,
          });
          final view = tester.widget<WaterBoardView>(
            find.byType(WaterBoardView),
          );
          final target = view.frame!.visibleTargets.firstWhere(
            (t) => t.cell == const Cell(11, 7),
          );
          final chain = Stopwatch()..start();
          await tester.tapAt(
            tester.getTopLeft(find.byType(WaterBoardView)) + target.center,
          );
          await tester.pumpAndSettle();
          await waitForWaterBoard(tester, complete: true);
          expect(controller.target, const Cell(11, 7));
          expect(controller.canPlace, isTrue);
          final preview = tester
              .widget<ForestGround>(find.byType(ForestGround))
              .geometry;
          final fragments = preview.fragments.toList();
          final sources = PreparedForestSources();
          final beforeSources = sources.resolve(preview);
          final selectUs = chain.elapsedMicroseconds;
          final commit = Stopwatch()..start();
          await tap(find.text('Lerakás'));
          await waitForWaterBoard(tester, complete: true);
          final commitUs = commit.elapsedMicroseconds;
          final after = tester.widget<ForestGround>(find.byType(ForestGround));
          final nextFragments = after.shoreGeometry!.fragments.toList();
          final afterSources = sources.resolve(after.shoreGeometry!);
          trace.stop();
          final raw = jsonDecode(trace.report) as Map<String, dynamic>;
          final retained = (raw['events'] as List)
              .cast<Map>()
              .where((r) => r['stage'] == 'retained_counts')
              .toList();
          final commitRows = retained
              .where((r) => r['worldRevision'] == 43)
              .toList();
          final row = <String, Object?>{
            'type': type,
            'i': i,
            'selection_harness_us': selectUs,
            'commit_harness_us': commitUs,
            'chain_harness_us': chain.elapsedMicroseconds,
            'same_scene': identical(preview, after.shoreGeometry),
            'same_fragment_set':
                fragments.toSet().containsAll(nextFragments) &&
                fragments.length == nextFragments.length,
            'ordered_fragments':
                fragments.length == nextFragments.length &&
                fragments.indexed.every(
                  (e) => identical(e.$2, nextFragments[e.$1]),
                ),
            'ordered_sources':
                beforeSources.length == afterSources.length &&
                beforeSources.indexed.every(
                  (e) => identical(e.$2, afterSources[e.$1]),
                ),
            'commit_retained': commitRows,
            'report': raw,
          };
          rows.add(row);
          stdout.writeln(
            'V131_RESULT ${jsonEncode(Map.of(row)
              ..remove("report")
              ..remove("commit_retained"))}',
          );
          expect(controller.state!.tiles, hasLength(23));
          expect(controller.state!.revision, 43);
          expect(controller.state!.stations, hasLength(8));
          expect(controller.state!.counts[controller.selected], 9);
          expect(preview, same(after.shoreGeometry));
          if (!observe) {
            expect(
              row['ordered_fragments'],
              isTrue,
              reason: 'commit must preserve preview addPath order',
            );
            expect(row['ordered_sources'], isTrue);
            expect(commitRows, isNotEmpty);
            expect(
              commitRows.where((r) => r['promotion'] == 'accepted'),
              isNotEmpty,
            );
            expect(
              commitRows.fold<int>(
                0,
                (n, r) => n + (r['terrain_fallback_us'] as int? ?? 0),
              ),
              0,
            );
            expect(
              commitRows
                  .expand(
                    (r) =>
                        (r['terrain_component_decisions'] as List? ?? const []),
                  )
                  .every((d) => d['action'] == 'exact_hit'),
              isTrue,
            );
            expect(
              commitRows.fold<int>(
                0,
                (n, r) => n + (r['terrain_reused_edges'] as int? ?? 0),
              ),
              greaterThan(1400),
            );
            expect(
              commitRows.where(
                (r) => (r['terrain_rebuilt_components'] as int? ?? 0) > 0,
              ),
              isEmpty,
            );
          }
        }
      }
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();

      await finishBoardWork(tester, db.close());
    },
    timeout: const Timeout(Duration(minutes: 15)),
  );
}
