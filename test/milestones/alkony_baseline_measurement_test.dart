import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';

import 'support/board_test_helpers.dart';

class _FixtureStore implements WaterBoardStore {
  _FixtureStore(this.state);
  WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a local placement updates only its spatial index cells', (
    tester,
  ) async {
    WaterState state(int count) => WaterState(
      {},
      [
        for (var x = 3; x < 3 + count; x++)
          WaterTile(x, 6, TileType.straight, 0, variantId: 'straight_meadow'),
      ],
      extended: true,
      showStationCards: false,
    );
    final store = _FixtureStore(state(7));
    final controller = WaterController(store);
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 380,
          height: 380,
          child: AnimatedBuilder(
            animation: controller,
            builder: (_, _) =>
                WaterBoardView(controller: controller, onOpenCinema: () {}),
          ),
        ),
      ),
    );
    await waitForWaterBoard(tester);
    final terrainState = tester.state(find.byKey(const Key('forest-ground')));
    BoardMetrics.enabled = true;
    BoardMetrics.reset();
    addTearDown(() => BoardMetrics.enabled = false);
    store.state = state(8);
    await controller.refresh();
    await tester.pump();
    await waitForWaterBoard(tester);
    expect(
      tester.state(find.byKey(const Key('forest-ground'))),
      same(terrainState),
    );
    expect(BoardMetrics.spatialIndexCellsChanged, 1);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
  final fixture =
      jsonDecode(
            File(
              'android/app/src/androidTest/assets/v4_load_fixture.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final source = (fixture['tiles'] as List).cast<Map<String, dynamic>>();
  final stations = <String, StationState>{
    for (final s in (fixture['stations'] as List).cast<Map<String, dynamic>>())
      s['key'] as String: StationState(
        s['key'] as String,
        Cell(s['column'] as int, s['row'] as int),
        s['size'] as int,
        s['key'] == 'lookout',
      ),
  };
  for (final perspective in [false, true]) {
    for (final count in [0, 20, 50]) {
      for (final withStations in [false, true]) {
        testWidgets('classic $count roads stations=$withStations 3D=$perspective', (
          tester,
        ) async {
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final state = WaterState(
            {},
            [
              for (final entry in source.take(count).indexed)
                WaterTile(
                  entry.$2['column'] as int,
                  entry.$2['row'] as int,
                  TileType.values.byName(entry.$2['type'] as String),
                  entry.$2['turns'] as int,
                  variantId: switch (entry.$2['type']) {
                    'straight' => 'straight_meadow',
                    'curve' => 'curve_meadow',
                    _ => 'tee_glade',
                  },
                  visualSeed: entry.$1,
                ),
            ],
            stations: withStations ? stations : const {},
            perspective: perspective,
            extended: true,
            showStationCards: false,
          );
          final controller = WaterController(_FixtureStore(state));
          await controller.refresh();
          controller.move(
            3 - controller.origin.column,
            1 - controller.origin.row,
          );
          final samples = <Map<String, Object?>>[];
          await tester.pumpWidget(
            MaterialApp(
              home: Center(
                child: SizedBox(
                  width: 380,
                  height: 380,
                  child: WaterBoardView(
                    controller: controller,
                    onOpenCinema: () {},
                    onPaintStats: (_, stats) => samples.add(stats),
                  ),
                ),
              ),
            ),
          );
          await waitForWaterBoard(tester);
          await tester.pump();
          final painter = find.descendant(
            of: find.byKey(const Key('forest-ground')),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is CustomPaint &&
                  w.painter.runtimeType.toString() == '_ForestPainter',
            ),
          );
          expect(painter, findsOneWidget);
          samples.clear();
          for (var i = 0; i < 5; i++) {
            tester.renderObject<RenderCustomPaint>(painter).markNeedsPaint();
            await tester.pump();
          }
          expect(samples, hasLength(5));
          // Values are software-test counters and instrumented Dart durations, not phone frame timings.
          stdout.writeln(
            'ALKONY_BASELINE ${jsonEncode({'roads': count, 'stations': withStations, 'projection': perspective ? '3D' : '2D', 'samples': samples})}',
          );
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
        });
      }
    }
  }
  for (final perspective in [false, true]) {
    testWidgets(
      'same visible roads with and without distant roads, 3D=$perspective',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final all = [
          for (final entry in source.indexed)
            WaterTile(
              entry.$2['column'] as int,
              entry.$2['row'] as int,
              TileType.values.byName(entry.$2['type'] as String),
              entry.$2['turns'] as int,
              variantId: switch (entry.$2['type']) {
                'straight' => 'straight_meadow',
                'curve' => 'curve_meadow',
                _ => 'tee_glade',
              },
              visualSeed: entry.$1,
            ),
        ];
        WaterState state(List<WaterTile> roads) => WaterState(
          {},
          roads,
          stations: stations,
          perspective: perspective,
          extended: true,
          showStationCards: false,
        );
        final cameraController = WaterController(_FixtureStore(state(all)));
        await cameraController.refresh();
        cameraController.move(
          3 - cameraController.origin.column,
          1 - cameraController.origin.row,
        );
        final camera = BoardFrame.capture(cameraController, 380).camera;
        final visible = all
            .where(
              (tile) => camera
                  .clippedWorldPolygon(
                    Rect.fromLTWH(
                      tile.column.toDouble(),
                      tile.row.toDouble(),
                      1,
                      1,
                    ),
                  )
                  .isNotEmpty,
            )
            .toList();
        expect(visible.length, lessThan(all.length));
        await cameraController.close();
        cameraController.dispose();
        for (final roads in [visible, all]) {
          final controller = WaterController(_FixtureStore(state(roads)));
          await controller.refresh();
          controller.move(
            3 - controller.origin.column,
            1 - controller.origin.row,
          );
          final samples = <Map<String, Object?>>[];
          await tester.pumpWidget(
            MaterialApp(
              home: Center(
                child: SizedBox(
                  width: 380,
                  height: 380,
                  child: WaterBoardView(
                    controller: controller,
                    onOpenCinema: () {},
                    onPaintStats: (_, stats) => samples.add(stats),
                  ),
                ),
              ),
            ),
          );
          await waitForWaterBoard(tester);
          await tester.pump();
          final painter = find.descendant(
            of: find.byKey(const Key('forest-ground')),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is CustomPaint &&
                  w.painter.runtimeType.toString() == '_ForestPainter',
            ),
          );
          expect(painter, findsOneWidget);
          samples.clear();
          for (var i = 0; i < 5; i++) {
            tester.renderObject<RenderCustomPaint>(painter).markNeedsPaint();
            await tester.pump();
          }
          expect(samples, hasLength(5));
          if (!perspective && roads.length == all.length) {
            expect(
              samples.last['pieces_visited'] as int,
              lessThan(samples.last['pieces_total'] as int),
            );
          }
          stdout.writeln(
            'ALKONY_PAIR ${jsonEncode({'roads': roads.length, 'visible_roads': visible.length, 'projection': perspective ? '3D' : '2D', 'samples': samples})}',
          );
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
        }
      },
    );
  }
}
