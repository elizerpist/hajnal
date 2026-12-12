import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/forest_choice.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

import 'historical_board_fixture.dart';
import 'support/board_test_helpers.dart';

const _variants = {
  TileType.straight: ['straight_meadow', 'straight_gorge', 'straight_pines'],
  TileType.curve: ['curve_meadow', 'curve_reeds', 'curve_fern'],
  TileType.tee: ['tee_glade', 'tee_spring', 'tee_waypost'],
};

Map<Cell, (String, int, int, int)> _identities(WaterState state) => {
  for (final tile in state.tiles)
    Cell(tile.column, tile.row): (
      tile.variantId,
      tile.visualSeed,
      tile.artVersion,
      tile.turns,
    ),
};

void main() {
  testWidgets(
    'nine repository seeded road variants survive real board sessions and theme changes',
    (tester) async {
      tester.view.physicalSize = const Size(700, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = HajnalDatabase(NativeDatabase.memory());
      final store = WaterBoardRepository(db);
      final saved = (await tester.runAsync(() async {
        await installHistoricalRoot(db);
        await store.setTileEngine(true);
        for (final entry in _variants.entries) {
          for (final variant in entry.value) {
            final before = await store.load();
            final targets = PathRules.targets(
              before.tiles,
              entry.key,
              stations: [historicalRoot],
            );
            final cells =
                targets.keys
                    .where(
                      (cell) =>
                          cell.column >= 3 &&
                          cell.column <= 9 &&
                          cell.row >= 3 &&
                          cell.row <= 9,
                    )
                    .toList()
                  ..sort((a, b) {
                    final ad = (a.column - 6).abs() + (a.row - 6).abs();
                    final bd = (b.column - 6).abs() + (b.row - 6).abs();
                    final d = ad.compareTo(bd);
                    if (d != 0) return d;
                    final y = a.row.compareTo(b.row);
                    return y != 0 ? y : a.column.compareTo(b.column);
                  });
            expect(
              cells,
              isNotEmpty,
              reason: 'legal old-board cell for $variant',
            );
            final cell = cells.first;
            final serial = before.placementSerial + 1;
            var seed = 0;
            while (ForestChoice.placement(
                  seed,
                  serial,
                  cell.column,
                  cell.row,
                  entry.key,
                ).variantId !=
                variant) {
              seed++;
              expect(seed, lessThan(1000));
            }
            await db.customStatement(
              'UPDATE water_game SET board_seed = ? WHERE id = 1',
              [seed],
            );
            final choice = ForestChoice.placement(
              seed,
              serial,
              cell.column,
              cell.row,
              entry.key,
            );
            await store.add(entry.key);
            expect(
              await store.place(
                cell.column,
                cell.row,
                entry.key,
                targets[cell]!.first,
              ),
              PlaceResult.placed,
            );
            final after = await store.load();
            final tile = after.tiles.singleWhere(
              (t) => t.column == cell.column && t.row == cell.row,
            );
            expect(tile.variantId, variant);
            expect(tile.visualSeed, choice.seed);
          }
        }
        final state = await store.load();
        expect(state.tiles, hasLength(9));
        expect(
          state.tiles.map((t) => t.variantId).toSet(),
          _variants.values.expand((x) => x).toSet(),
        );
        expect(state.tiles.every((t) => t.column < 14 && t.row < 14), isTrue);
        return (
          identities: _identities(state),
          boardSeed: state.boardSeed,
          serial: state.placementSerial,
        );
      }))!;

      for (final cache64 in [false, true]) {
        final controller = WaterController(store);
        await finishBoardWork(tester, controller.refresh());
        expect(_identities(controller.state!), saved.identities);
        expect(controller.state!.boardSeed, saved.boardSeed);
        expect(controller.state!.placementSerial, saved.serial);
        final pictures = cache64 ? ForestPictureCatalog() : null;
        if (pictures != null) expect(pictures.maximumPictures, 64);
        var actual = MapArtworkTheme.classic;
        var requested = actual;
        Map<String, Color>? palette;
        late StateSetter update;
        final draws = <ForestDraw>[];
        final camera = BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 700, 700),
          calibrationSide: 700,
          worldFocus: const Offset(6, 6),
          viewportFocus: const Offset(350, 350),
          projection: BoardProjection.flat(),
          zoom: .9,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return WaterBoardView(
                  controller: controller,
                  onOpenCinema: () {},
                  fullscreen: true,
                  calibrationSide: 700,
                  frame: BoardFrame.capture(controller, 700, camera: camera),
                  pictures: pictures,
                  theme: actual,
                  requestedTheme: requested,
                  themePalette: palette,
                  onThemeReady: (next, colors) {
                    if (next != requested) return;
                    setState(() {
                      actual = next;
                      palette = colors;
                    });
                  },
                  onDrawn: (_, items) => draws.addAll(items),
                );
              },
            ),
          ),
        );
        Future<void> waitForDraws(MapArtworkTheme theme) async {
          final expected = <Cell, String>{
            for (final entry in saved.identities.entries)
              entry.key: theme == MapArtworkTheme.dusk
                  ? 'assets/artwork/milestones/dusk/composition/tiles/${entry.value.$1}_detail_v4.svg'
                  : 'assets/artwork/milestones/forest/tiles/${entry.value.$1}.svg',
          };
          for (var i = 0; i < 1200; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)),
            );
            await tester.pump();
            if (actual == theme &&
                expected.entries.every(
                  (e) => draws.any(
                    (d) =>
                        d.cell == e.key &&
                        d.kind == 'road' &&
                        !d.preview &&
                        d.asset == e.value,
                  ),
                )) {
              break;
            }
          }
          expect(actual, theme, reason: 'theme publication, cache64=$cache64');
          for (final entry in expected.entries) {
            expect(
              draws.any(
                (d) =>
                    d.cell == entry.key &&
                    d.kind == 'road' &&
                    !d.preview &&
                    d.asset == entry.value,
              ),
              isTrue,
              reason: 'draw ${entry.key} ${entry.value}, cache64=$cache64',
            );
            if (pictures != null) {
              expect(
                pictures.contains(entry.value),
                isTrue,
                reason: entry.value,
              );
            }
          }
          final reloaded = (await tester.runAsync(store.load))!;
          expect(_identities(reloaded), saved.identities);
          expect(reloaded.boardSeed, saved.boardSeed);
          expect(reloaded.placementSerial, saved.serial);
        }

        await waitForWaterBoard(tester, complete: true);
        await waitForDraws(MapArtworkTheme.classic);
        draws.clear();
        update(() => requested = MapArtworkTheme.dusk);
        await tester.pump();
        await waitForDraws(MapArtworkTheme.dusk);
        draws.clear();
        update(() => requested = MapArtworkTheme.classic);
        await tester.pump();
        await waitForDraws(MapArtworkTheme.classic);
        await tester.pumpWidget(const SizedBox());
        await finishBoardWork(tester, controller.close());
        controller.dispose();
        pictures?.dispose();
      }
      await finishBoardWork(tester, db.close());
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
