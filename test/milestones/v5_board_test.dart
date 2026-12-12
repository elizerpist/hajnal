import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

import 'support/board_test_helpers.dart';

class _Store implements WaterBoardStore {
  _Store(this.state);
  final WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('station card visibility in all sixteen board configurations', (
    tester,
  ) async {
    svg.cache.clear();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final catalog = await tester.runAsync(() async {
      final loaded = await ForestCatalog.load();
      await prepareForestAssets(
        tester.element(find.byType(SizedBox).first),
        loaded,
      );
      return loaded;
    });
    for (final extended in [false, true]) {
      for (final perspective in [false, true]) {
        for (final showCards in [false, true]) {
          final controller = WaterController(
            _Store(
              WaterState(
                {},
                [],
                extended: extended,
                perspective: perspective,
                showStationCards: showCards,
                stations: {
                  'lookout': const StationState('lookout', Cell(6, 6), 1, true),
                },
              ),
            ),
          );
          await controller.refresh();
          for (final fullscreen in [false, true]) {
            await tester.pumpWidget(
              MaterialApp(
                theme: hajnalTheme(),
                home: Center(
                  child: SizedBox(
                    width: 380,
                    height: fullscreen ? 700 : 380,
                    child: WaterBoardView(
                      controller: controller,
                      onOpenCinema: () {},
                      fullscreen: fullscreen,
                      calibrationSide: 380,
                      preparedCatalog: catalog,
                    ),
                  ),
                ),
              ),
            );
            await waitForWaterBoard(tester);
            expect(find.byKey(const Key('water-board')), findsOneWidget);
            expect(
              find.byKey(const ValueKey(('station-card', 'lookout'))),
              showCards ? findsOneWidget : findsNothing,
              reason: '$extended/$perspective/$showCards/$fullscreen',
            );
            expect(
              find.byKey(const ValueKey(('station-card-semantics', 'lookout'))),
              showCards ? findsOneWidget : findsNothing,
              reason: '$extended/$perspective/$showCards/$fullscreen',
            );
          }
          await tester.pumpWidget(const SizedBox());
          controller.dispose();
        }
      }
    }
  });

  testWidgets(
    'empty fullscreen has no phantom lookout, card or occupied cell',
    (tester) async {
      final controller = WaterController(_Store(WaterState({}, [])));
      await controller.refresh();
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: SizedBox(
            width: 412,
            height: 892,
            child: WaterBoardView(
              controller: controller,
              onOpenCinema: () {},
              fullscreen: true,
              calibrationSide: 380,
            ),
          ),
        ),
      );
      await waitForWaterBoard(tester);
      expect(find.text('Kilátó'), findsNothing);
      expect(
        find.byKey(const ValueKey(('station-card', 'lookout'))),
        findsNothing,
      );
      expect(
        tester.getSize(find.byKey(const Key('water-board'))).height,
        greaterThan(380),
      );
      controller.dispose();
    },
  );

  testWidgets('Basic legacy cinema has a card on its first ready frame', (
    tester,
  ) async {
    rootBundle.evict(forestCatalogAsset);
    final controller = WaterController(
      _Store(WaterState({}, [], cinema: const Cell(6, 6))),
    );
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Center(
          child: SizedBox(
            width: 350,
            child: WaterBoardView(controller: controller, onOpenCinema: () {}),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('water-board-loading')), findsOneWidget);
    await waitForWaterBoard(tester);
    expect(find.byKey(const Key('water-board-loading')), findsNothing);
    expect(
      find.byKey(const ValueKey(('station-card', 'garden_cinema'))),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets(
    '2x2 station selects from every cell and hidden cards have no semantics',
    (tester) async {
      svg.cache.clear();
      rootBundle.evict(forestCatalogAsset);
      final semantics = tester.ensureSemantics();
      final controller = WaterController(
        _Store(
          WaterState(
            {},
            [],
            stations: {
              'lookout': const StationState('lookout', Cell(6, 6), 2, true),
            },
            showStationCards: false,
          ),
        ),
      );
      await controller.refresh();
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Center(
            child: SizedBox(
              width: 350,
              child: WaterBoardView(
                controller: controller,
                onOpenCinema: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 400 && find.byKey(const Key('water-board')).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      final rect = tester.getRect(find.byKey(const Key('water-board')));
      final camera = BoardFrame.capture(controller, 350).camera;
      for (final p in [
        const Offset(6.5, 6.5),
        const Offset(7.5, 6.5),
        const Offset(6.5, 7.5),
        const Offset(7.5, 7.5),
      ]) {
        await tester.tapAt(rect.topLeft + camera.project(p));
        await tester.pump();
        expect(controller.placedSelection?.station?.key, 'lookout');
      }
      expect(
        find.byKey(const ValueKey(('station-card', 'lookout'))),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey(('station-card-semantics', 'lookout'))),
        findsNothing,
      );
      semantics.dispose();
      controller.dispose();
    },
  );

  test(
    'catalog stations share the terrain pipeline and have one separate panda',
    () {
      final catalog = ForestCatalog.fromJson(
        jsonDecode(
              File(
                'assets/artwork/milestones/forest/catalog.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>,
      );
      for (final size in [1, 2]) {
        final geometry = ForestGeometry(catalog, [
          ForestPiece(const Cell(0, 0), 'lookout_${size}x$size'),
          ForestPiece(const Cell(10, 10), 'fenyszovo_${size}x$size'),
        ]);
        expect(
          geometry.marks.where(
            (mark) => mark.sprite.asset.endsWith('/panda.svg'),
          ),
          hasLength(1),
        );
        expect(
          geometry.marks.where((mark) => mark.sprite.asset.contains('loom')),
          isNotEmpty,
        );
        expect(geometry.land.getBounds().width, greaterThan(10 * 128));
      }
    },
  );

  test(
    'rectangular card placement avoids HUD and keeps hit geometry inside viewport',
    () {
      const viewport = Rect.fromLTWH(0, 0, 412, 892);
      const hud = Rect.fromLTWH(280, 100, 132, 600);
      final cards = placeStationCards(
        side: 380,
        viewport: viewport,
        radius: BorderRadius.zero,
        obstacles: [hud],
        roads: [],
        specs: [
          const StationCardSpec(
            'lookout',
            Offset(380, 400),
            'test.png',
            true,
            'Kilátó',
          ),
        ],
      );
      expect(cards, hasLength(1));
      expect(cards.single.hit.overlaps(hud), isFalse);
      expect(viewport.contains(cards.single.hit.topLeft), isTrue);
      expect(viewport.contains(cards.single.hit.bottomRight), isTrue);
    },
  );

  test(
    'frame semantics excludes HUD rectangles and entirely covered cells',
    () async {
      final controller = WaterController(_Store(WaterState({}, [])));
      await controller.refresh();
      final frame = BoardFrame.capture(
        controller,
        380,
        camera: BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 412, 892),
          calibrationSide: 380,
          worldFocus: const Offset(7, 7),
          viewportFocus: const Offset(206, 379.1),
          projection: BoardProjection.flat(),
          occlusions: const [Rect.fromLTWH(100, 100, 100, 100)],
        ),
      );
      expect(
        frame.accessibleBounds(const Rect.fromLTWH(120, 120, 40, 40)),
        Rect.zero,
      );
      final partial = frame.accessibleBounds(
        const Rect.fromLTWH(80, 120, 40, 40),
      );
      expect(partial, const Rect.fromLTWH(80, 120, 20, 40));
      controller.dispose();
    },
  );

  test('minimap world union cannot include the other horizon branch', () async {
    final controller = WaterController(_Store(WaterState({}, [])));
    await controller.refresh();
    final frame = BoardFrame.capture(
      controller,
      380,
      camera: BoardCamera(
        viewport: const Rect.fromLTWH(-100000, -100000, 200000, 200000),
        calibrationSide: 380,
        worldFocus: const Offset(7, -20),
        viewportFocus: Offset.zero,
        projection: BoardProjection.perspective(),
      ),
    );
    expect(frame.visibleCells, isNotEmpty);
    expect(frame.visibleWorldPath.contains(const Offset(7.5, 13.5)), isFalse);
    expect(frame.visibleWorldPath.contains(const Offset(7.5, .5)), isTrue);
    controller.dispose();
  });

  test('frame includes fullscreen cells beyond old seven rows', () async {
    final controller = WaterController(_Store(WaterState({}, [])));
    await controller.refresh();
    final frame = BoardFrame.capture(
      controller,
      380,
      camera: BoardCamera(
        viewport: const Rect.fromLTWH(0, 0, 412, 892),
        calibrationSide: 380,
        worldFocus: const Offset(7, 7),
        viewportFocus: const Offset(206, 379.1),
        projection: BoardProjection.flat(),
      ),
    );
    expect(frame.visibleCells.map((c) => c.row).toSet().length, 16);
    expect(
      frame.visibleWorldPath.getBounds().left,
      closeTo(3.205263157894737, 1e-5),
    );
    final before = frame.visibleWorldPath.getBounds();
    frame.visibleWorldPath.reset();
    expect(frame.visibleWorldPath.getBounds(), before);

    controller.dispose();
  });
}
