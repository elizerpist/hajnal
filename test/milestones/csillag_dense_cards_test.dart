import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

import 'support/board_test_helpers.dart';
import 'support/v131_dense_fixture.dart';

class _DenseStore implements WaterBoardStore {
  _DenseStore(this.state);
  WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'dense board culls offscreen new stations and toggles their cards',
    (tester) async {
      final base = v131DenseFixture();
      expect(base.tiles, hasLength(22));
      expect(base.stations, hasLength(8));
      final store = _DenseStore(
        base.copyWith(
          stations: {
            ...base.stations,
            'forditott_obszervatorium': const StationState(
              'forditott_obszervatorium',
              Cell(11, 5),
              1,
              false,
            ),
            'csillagvonat': const StationState(
              'csillagvonat',
              Cell(1, 11),
              1,
              false,
            ),
          },
        ),
      );
      final controller = WaterController(store);
      await controller.refresh();
      final catalog = await tester.runAsync(ForestCatalog.load);
      var focus = const Offset(11.5, 5.5);
      var frame = BoardFrame.capture(
        controller,
        420,
        camera: BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 420, 420),
          calibrationSide: 420,
          worldFocus: focus,
          viewportFocus: const Offset(210, 210),
          projection: BoardProjection.perspective(),
          zoom: 1.5,
          constrainZoomOut: false,
        ),
      );
      Future<void> paint() async {
        frame = BoardFrame.capture(
          controller,
          420,
          camera: BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 420, 420),
            calibrationSide: 420,
            worldFocus: focus,
            viewportFocus: const Offset(210, 210),
            projection: BoardProjection.perspective(),
            zoom: 1.5,
            constrainZoomOut: false,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox.square(
                dimension: 420,
                child: WaterBoardView(
                  controller: controller,
                  frame: frame,
                  preparedCatalog: catalog,
                  onOpenCinema: () {},
                ),
              ),
            ),
          ),
        );
        await waitForWaterBoard(tester, complete: true);
      }

      Finder card(String station, String? media) =>
          find.byKey(ValueKey(('station-card-semantics', (station, media))));
      void visibleCards(String station, bool visible) {
        for (final media in stationDefinitions[station]!.media) {
          expect(
            card(station, media.key),
            visible ? findsOneWidget : findsNothing,
            reason: '$station ${media.key}',
          );
        }
      }

      await paint();
      expect(frame.visibleCells, contains(const Cell(11, 5)));
      expect(frame.visibleCells, isNot(contains(const Cell(1, 11))));
      visibleCards('forditott_obszervatorium', true);
      visibleCards('csillagvonat', false);
      store.state = store.state.copyWith(showStationCards: false);
      await controller.refresh();
      await paint();
      visibleCards('forditott_obszervatorium', false);
      visibleCards('csillagvonat', false);
      store.state = store.state.copyWith(showStationCards: true);
      await controller.refresh();
      focus = const Offset(1.5, 11.5);
      await paint();
      expect(frame.visibleCells, contains(const Cell(1, 11)));
      expect(frame.visibleCells, isNot(contains(const Cell(11, 5))));
      visibleCards('forditott_obszervatorium', false);
      visibleCards('csillagvonat', true);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );
}
