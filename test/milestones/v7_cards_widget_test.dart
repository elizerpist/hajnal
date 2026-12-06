import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';

import 'support/board_test_helpers.dart';

class _Store implements WaterBoardStore {
  _Store(this.state);
  WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WaterState _state(
  int size,
  bool perspective, {
  bool cards = true,
  Set<String>? rewards,
}) => WaterState(
  {for (final type in TileType.values) type: 5},
  [
    const WaterTile(3, 7, TileType.straight, 0),
    const WaterTile(4, 7, TileType.straight, 0),
    if (size == 1)
      const WaterTile(5, 7, TileType.straight, 0)
    else ...[
      const WaterTile(5, 7, TileType.curve, 3),
      if (size == 3) const WaterTile(5, 8, TileType.straight, 1),
      WaterTile(5, 6 + size, TileType.curve, 1),
    ],
  ],
  perspective: perspective,
  stations: {
    'lookout': const StationState('lookout', Cell(2, 7), 1, true),
    'vampirkastely': StationState(
      'vampirkastely',
      const Cell(6, 7),
      size,
      true,
    ),
  },
  earnedRewards: rewards ?? vampireCastle.rewardKeys.toSet(),
  showStationCards: cards,
);

void main() {
  for (final size in [1, 2, 3]) {
    for (final perspective in [false, true]) {
      testWidgets(
        '$size × $size castle cards select their own media in ${perspective ? '3D' : '2D'}',
        (tester) async {
          final catalog = await tester.runAsync(ForestCatalog.load);
          final store = _Store(_state(size, perspective));
          final controller = WaterController(store);
          await controller.refresh();
          expect(controller.canOpenStation('vampirkastely'), isTrue);
          final opened = <(String, String?)>[];
          final semantics = tester.ensureSemantics();
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 350,
                    height: 350,
                    child: AnimatedBuilder(
                      animation: controller,
                      builder: (_, _) => WaterBoardView(
                        controller: controller,
                        preparedCatalog: catalog,
                        onOpenCinema: () {},
                        onOpenStation: (station, media) =>
                            opened.add((station, media)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await waitForWaterBoard(tester);
          final hits = <Rect>[];
          for (final media in vampireCastle.media) {
            final finder = find.byKey(
              ValueKey((
                'station-card-semantics',
                ('vampirkastely', media.key),
              )),
            );
            expect(finder, findsOneWidget, reason: media.key);
            final node = tester.getSemantics(finder).getSemanticsData();
            expect(node.label, contains(media.label));
            expect(node.hasAction(SemanticsAction.tap), isTrue);
            final rect = tester.getRect(finder);
            expect(rect.size, const Size(48, 48));
            expect(hits.any(rect.overlaps), isFalse);
            hits.add(rect);
            await tester.tapAt(rect.center);
            await tester.pump();
            expect(opened.last, ('vampirkastely', media.key));
          }
          store.state = _state(
            size,
            perspective,
            rewards: {vampireCastle.media.first.key!},
          );
          await controller.refresh();
          await tester.pump();
          for (final media in vampireCastle.media.skip(1)) {
            final finder = find.byKey(
              ValueKey((
                'station-card-semantics',
                ('vampirkastely', media.key),
              )),
            );
            final node = tester.getSemantics(finder).getSemanticsData();
            expect(node.label, contains('zárolva'));
            expect(node.hasAction(SemanticsAction.tap), isFalse);
          }
          store.state = _state(size, perspective, cards: false);
          await controller.refresh();
          await tester.pump();
          for (final media in vampireCastle.media) {
            expect(
              find.byKey(
                ValueKey((
                  'station-card-semantics',
                  ('vampirkastely', media.key),
                )),
              ),
              findsNothing,
            );
          }
          semantics.dispose();
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
        },
      );
    }
  }
  for (final size in [1, 2, 3]) {
    for (final perspective in [false, true]) {
      testWidgets(
        '2× castle at rail edge keeps all three targets in ${perspective ? '3D' : '2D'}, size $size',
        (tester) async {
          final catalog = await tester.runAsync(ForestCatalog.load);
          final controller = WaterController(_Store(_state(size, perspective)));
          await controller.refresh();
          controller.zoomIn();
          controller.zoomIn();
          final projection = perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat();
          const rail = Rect.fromLTWH(300, 0, 50, 350);
          final camera = BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 350, 350),
            calibrationSide: 350,
            worldFocus: Offset(6 + size / 2, 7 + size / 2),
            viewportFocus: const Offset(280, 175),
            projection: projection,
            zoom: controller.zoom,
            occlusions: const [rail],
          );
          final frame = BoardFrame.capture(controller, 350, camera: camera);
          final opened = <String?>[];
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 350,
                    height: 350,
                    child: WaterBoardView(
                      controller: controller,
                      frame: frame,
                      preparedCatalog: catalog,
                      onOpenCinema: () {},
                      onOpenStation: (_, media) => opened.add(media),
                    ),
                  ),
                ),
              ),
            ),
          );
          await waitForWaterBoard(tester);
          final boardTopLeft = tester.getTopLeft(find.byType(WaterBoardView));
          final hits = <Rect>[];
          for (final media in vampireCastle.media) {
            final finder = find.byKey(
              ValueKey((
                'station-card-semantics',
                ('vampirkastely', media.key),
              )),
            );
            expect(finder, findsOneWidget, reason: media.key);
            final rect = tester.getRect(finder);
            final local = rect.shift(-boardTopLeft);
            expect(local.size, const Size(48, 48));
            expect(local.overlaps(rail), isFalse);
            expect(hits.any(local.overlaps), isFalse);
            for (final target in frame.visibleTargets) {
              expect(local.overlaps(target.outline.getBounds()), isFalse);
            }
            hits.add(local);
            await tester.tapAt(rect.center);
            await tester.pump();
            expect(opened.last, media.key);
          }
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
        },
      );
    }
  }
}
