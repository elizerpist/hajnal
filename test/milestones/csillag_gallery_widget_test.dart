import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

import 'support/board_test_helpers.dart';

class _GalleryStore implements WaterBoardStore {
  _GalleryStore(this.state);
  WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WaterState _state(MilestoneDefinition station, {required bool connected}) =>
    WaterState(
      {},
      [
        const WaterTile(3, 7, TileType.straight, 0),
        const WaterTile(4, 7, TileType.straight, 0),
        if (connected) const WaterTile(5, 7, TileType.straight, 0),
      ],
      stations: {
        'lookout': const StationState('lookout', Cell(2, 7), 1, true),
        station.key: StationState(station.key, const Cell(6, 7), 1, true),
      },
      // Even an earned photo must remain inaccessible while the road is cut.
      earnedRewards: station.rewardKeys.toSet(),
      extended: true,
      showStationCards: true,
    );

void main() {
  for (final stationKey in [
    'forditott_obszervatorium',
    'csillagvonat',
    'garden_cinema',
    'holdsteg',
    'fenyszovo',
  ]) {
    testWidgets(
      '$stationKey has three independently accessible cards after connection',
      (tester) async {
        const gray = ColorFilter.matrix(<double>[
          .2126,
          .7152,
          .0722,
          0,
          0,
          .2126,
          .7152,
          .0722,
          0,
          0,
          .2126,
          .7152,
          .0722,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]);
        const color = ColorFilter.mode(Colors.transparent, BlendMode.dst);
        final station = stationDefinitions[stationKey]!;
        expect(station.media, hasLength(3));
        final store = _GalleryStore(_state(station, connected: false));
        final controller = WaterController(store);
        await controller.refresh();
        final catalog = await tester.runAsync(ForestCatalog.load);
        final opened = <(String, String?)>[];
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox.square(
                  dimension: 350,
                  child: AnimatedBuilder(
                    animation: controller,
                    builder: (_, _) => WaterBoardView(
                      controller: controller,
                      preparedCatalog: catalog,
                      onOpenCinema: () {},
                      onOpenStation: (key, media) => opened.add((key, media)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await waitForWaterBoard(tester, complete: true);
        Finder card(String? media) => find.byKey(
          ValueKey(('station-card-semantics', (stationKey, media))),
        );
        void verifyArt(String? key, String asset, ColorFilter expectedFilter) {
          final art = find.byKey(
            ValueKey(('station-card-art', (stationKey, key))),
          );
          expect(art, findsOneWidget, reason: key);
          final filter = find.descendant(
            of: art,
            matching: find.byType(ColorFiltered),
          );
          expect(filter, findsOneWidget, reason: key);
          expect(
            tester.widget<ColorFiltered>(filter).colorFilter,
            expectedFilter,
          );
          final picture = find.descendant(
            of: art,
            matching: find.byType(Image),
          );
          expect(picture, findsOneWidget, reason: key);
          final provider = tester.widget<Image>(picture).image;
          expect(provider, isA<ResizeImage>());
          expect((provider as ResizeImage).width, 96);
          expect(provider.height, 96);
          expect(provider.imageProvider, isA<AssetImage>());
          expect((provider.imageProvider as AssetImage).assetName, asset);
        }

        final lockedRects = <Rect>[];
        for (final media in station.media) {
          verifyArt(media.key, media.cardAsset, gray);
          final finder = card(media.key);
          expect(finder, findsOneWidget, reason: media.key);
          final node = tester.getSemantics(finder).getSemanticsData();
          expect(node.label, contains(media.label));
          expect(node.label, contains('zárolva'));
          expect(node.hasAction(SemanticsAction.tap), isFalse);
          final rect = tester.getRect(finder);
          expect(rect.size, const Size(48, 48));
          expect(lockedRects.any(rect.overlaps), isFalse);
          lockedRects.add(rect);
          await tester.tapAt(rect.center);
          await tester.pump();
          expect(opened, isEmpty);
        }
        store.state = _state(station, connected: true);
        await controller.refresh();
        await tester.pump();
        await waitForWaterBoard(tester, complete: true);
        final openRects = <Rect>[];
        for (final media in station.media) {
          verifyArt(media.key, media.cardAsset, color);
          final finder = card(media.key);
          expect(finder, findsOneWidget, reason: media.key);
          final node = tester.getSemantics(finder).getSemanticsData();
          expect(node.label, contains(media.label));
          expect(node.label, contains('megnyitás'));
          expect(node.hasAction(SemanticsAction.tap), isTrue);
          final rect = tester.getRect(finder);
          expect(rect.size, const Size(48, 48));
          expect(openRects.any(rect.overlaps), isFalse);
          openRects.add(rect);
          await tester.tapAt(rect.center);
          await tester.pump();
          expect(opened.last, (stationKey, media.key));
        }
        expect(opened, [
          for (final media in station.media) (stationKey, media.key),
        ]);
        semantics.dispose();
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
