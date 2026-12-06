import 'support/board_test_helpers.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

const _source = 'docs/implementation/merfoldkovek/erdo-v6/allomasok.json';
const _catalog = 'assets/artwork/milestones/forest/catalog.json';

Map<String, dynamic> _read(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

Offset _offset(List<dynamic> pair) =>
    Offset((pair[0] as num).toDouble(), (pair[1] as num).toDouble());

class _Store implements WaterBoardStore {
  _Store(this.state);
  final WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final spec = _read(_source);
  final v7 = _read('docs/implementation/merfoldkovek/erdo-v7/allomasok.json');
  final expectedStations = [
    ...spec['stations'] as List,
    ...v7['stations'] as List,
  ].cast<Map<String, dynamic>>();
  final expectedSprites = {
    ...spec['sprites'] as Map<String, dynamic>,
    ...v7['sprites'] as Map<String, dynamic>,
  };

  for (final expected in expectedStations) {
    final id = expected['id'] as String;
    test('$id uses the complete approved ground, props, gates and pins', () {
      final raw = _read(_catalog);
      final matches = (raw['stations'] as List).where(
        (entry) => entry['id'] == id,
      );
      expect(
        matches,
        hasLength(1),
        reason: 'One runtime definition per station',
      );
      final actual = matches.single as Map<String, dynamic>;
      for (final field in [
        'size',
        'ground',
        'preview',
        'isolatedLand',
        'waterCuts',
        'gates',
        'cardPin',
        'props',
        'shoreSlots',
        if (expected.containsKey('actor')) 'actor',
        if (expected.containsKey('screenSurface')) 'screenSurface',
      ]) {
        expect(actual[field], expected[field], reason: '$id $field');
      }
      final catalog = ForestCatalog.fromJson(raw);
      final art = catalog.artworks[id]!;
      expect(art.extent, expected['size']);
      expect(art.ground, '${catalog.root}${expected['ground']}');
      expect(art.preview, '${catalog.root}${expected['preview']}');
      expect(art.cardPin, _offset(expected['cardPin'] as List));
      expect(art.props, hasLength((expected['props'] as List).length));
      for (var i = 0; i < art.props.length; i++) {
        final src = expected['props'][i] as Map<String, dynamic>;
        expect(art.props[i].sprite, src['sprite']);
        expect(
          art.props[i].point,
          Offset((src['x'] as num).toDouble(), (src['y'] as num).toDouble()),
        );
        expect(art.props[i].scale, (src['scale'] as num).toDouble());
      }
      if (expected['actor'] case final Map<String, dynamic> actor) {
        expect(art.actor, isNotNull);
        expect(art.actor!.sprite.asset, actor['asset']);
        expect(art.actor!.sprite.pin, _offset(actor['pin'] as List));
        expect(art.actor!.worldPin, _offset(actor['worldPin'] as List));
        expect(art.actor!.scale, (actor['scale'] as num).toDouble());
      }
    });
  }

  for (final entry in expectedSprites.entries) {
    test('${entry.key} uses the approved sprite viewbox and pin', () async {
      final catalog = ForestCatalog.fromJson(_read(_catalog));
      final value = entry.value as Map<String, dynamic>;
      final sprite = catalog.sprites[entry.key];
      expect(
        sprite,
        isNotNull,
        reason: 'Sprite must be in the runtime catalog',
      );
      expect(sprite!.asset, '${catalog.root}${value['file']}');
      expect(
        sprite.size,
        Size(
          (value['viewBox'][2] as num).toDouble(),
          (value['viewBox'][3] as num).toDouble(),
        ),
      );
      expect(sprite.pin, _offset(value['pin'] as List));
      expect(
        (await rootBundle.load(sprite.asset)).lengthInBytes,
        greaterThan(0),
      );
    });
  }

  test('3×3 lookout geometry contains exactly one separately pinned panda', () {
    final catalog = ForestCatalog.fromJson(_read(_catalog));
    expect(catalog.artworks, contains('lookout_3x3'));
    final geometry = ForestGeometry(catalog, [
      ForestPiece(const Cell(4, 4), 'lookout_3x3'),
    ]);
    final pandas = geometry.marks.where(
      (mark) => mark.sprite.asset.endsWith('/panda.svg'),
    );
    expect(pandas, hasLength(1));
    expect(pandas.single.worldPin, const Offset(4 * 128 + 183, 4 * 128 + 267));
  });

  for (final perspective in [false, true]) {
    for (final extended in [false, true]) {
      testWidgets(
        'all approved station drawings use the real ${perspective ? '3D' : '2D'} ${extended ? 'Extended' : 'Basic'} terrain',
        (tester) async {
          final catalog = ForestCatalog.fromJson(_read(_catalog));
          for (final expected in expectedStations) {
            expect(catalog.artworks, contains(expected['id']));
          }
          await tester.pumpWidget(const MaterialApp(home: SizedBox()));
          await tester.runAsync(
            () => prepareForestAssets(
              tester.element(find.byType(SizedBox).first),
              catalog,
            ),
          );
          for (final expected in expectedStations) {
            final id = expected['id'] as String;
            final stationKey = id.substring(0, id.lastIndexOf('_'));
            final size = expected['size'] as int;
            final controller = WaterController(
              _Store(
                WaterState(
                  {},
                  [],
                  stations: {
                    stationKey: StationState(
                      stationKey,
                      const Cell(6, 6),
                      size,
                      false,
                    ),
                  },
                  perspective: perspective,
                  extended: extended,
                  showStationCards: false,
                ),
              ),
            );
            await controller.refresh();
            await tester.pumpWidget(
              MaterialApp(
                home: Center(
                  child: SizedBox(
                    width: 350,
                    height: 350,
                    child: WaterBoardView(
                      controller: controller,
                      onOpenCinema: () {},
                      preparedCatalog: catalog,
                    ),
                  ),
                ),
              ),
            );
            await waitForWaterBoard(tester);
            final ground = tester.widget<ForestGround>(
              find.byType(ForestGround),
            );
            expect(
              ground.geometry.pieces.map((piece) => piece.artworkId),
              contains(id),
            );
            final art = catalog.artworks[id]!;
            final prop = art.props.first;
            final sprite = catalog.sprites[prop.sprite]!;
            final worldPin = prop.point + const Offset(6 * 128, 6 * 128);
            final key = ValueKey(
              'forest-prop-${sprite.asset}-${worldPin.dx}-${worldPin.dy}',
            );
            expect(find.byKey(key), findsOneWidget, reason: '$id visible prop');
            await tester.pumpWidget(const SizedBox());
            controller.dispose();
          }
        },
      );
    }
  }

  for (final perspective in [false, true]) {
    testWidgets(
      '3×3 cinema screen is tappable with cards hidden in ${perspective ? '3D' : '2D'}',
      (tester) async {
        final catalog = ForestCatalog.fromJson(_read(_catalog));
        expect(catalog.artworks, contains('garden_cinema_3x3'));
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));
        await tester.runAsync(
          () => prepareForestAssets(
            tester.element(find.byType(SizedBox).first),
            catalog,
          ),
        );
        final controller = WaterController(
          _Store(
            WaterState(
              {},
              const [
                WaterTile(3, 8, TileType.straight, 0),
                WaterTile(4, 8, TileType.straight, 0),
                WaterTile(5, 8, TileType.straight, 0),
              ],
              stations: const {
                'lookout': StationState('lookout', Cell(2, 8), 1, true),
                'garden_cinema': StationState(
                  'garden_cinema',
                  Cell(6, 6),
                  3,
                  true,
                ),
              },
              earnedRewards: {'rambo_panda'},
              perspective: perspective,
              extended: true,
              showStationCards: false,
            ),
          ),
        );
        await controller.refresh();
        var opened = 0;
        final projection = perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        final camera = BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 350, 350),
          calibrationSide: 350,
          worldFocus: const Offset(7.5, 7.5),
          viewportFocus: projection.project(const Offset(.5, .5)) * 350,
          projection: projection,
        );
        final frame = BoardFrame.capture(controller, 350, camera: camera);
        expect(frame.stationAccess['garden_cinema'], isTrue);
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 350,
                height: 350,
                child: WaterBoardView(
                  controller: controller,
                  onOpenCinema: () => opened++,
                  preparedCatalog: catalog,
                  frame: frame,
                ),
              ),
            ),
          ),
        );
        await waitForWaterBoard(tester);
        expect(
          find.byKey(const ValueKey(('station-card', 'garden_cinema'))),
          findsNothing,
        );
        expect(
          find.bySemanticsLabel('Kertmozi, Rambópanda megnyitása'),
          findsOneWidget,
        );
        const anchor = Offset(6, 6);
        final worldPin = anchor + const Offset(189, 144) / 128;
        final localDelta = const Offset(0, -39) * 1.3;
        final center = perspective
            ? camera.project(worldPin) +
                  localDelta * camera.uprightScale(worldPin)
            : camera.project(worldPin + localDelta / 128);
        final board = tester.getRect(find.byKey(const Key('water-board')));
        await tester.tapAt(board.topLeft + center);
        await tester.pump();
        expect(
          opened,
          1,
          reason: 'the approved 3×3 local screen surface owns its tap',
        );
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );

    test(
      'visible castle tower survives an offscreen station anchor in ${perspective ? '3D' : '2D'}',
      () {
        final catalog = ForestCatalog.fromJson(_read(_catalog));
        expect(catalog.artworks, contains('vampirkastely_3x3'));
        final geometry = ForestGeometry(catalog, [
          ForestPiece(const Cell(4, 4), 'vampirkastely_3x3'),
        ]);
        final projection = perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        final camera = BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 350, 350),
          calibrationSide: 350,
          worldFocus: const Offset(9, 6.5),
          viewportFocus: projection.project(const Offset(.5, .5)) * 350,
          projection: projection,
        );
        expect(
          camera.viewport.contains(camera.project(const Offset(4, 4))),
          isFalse,
        );
        final tower =
            forestProjectedProps(
              geometry,
              const Cell(5, 3),
              projection,
              350,
              camera: camera,
            ).where(
              (prop) =>
                  prop.mark.sprite.asset.endsWith('/vampir_belltower.svg'),
            );
        expect(tower, hasLength(1));
        expect(tower.single.bounds.overlaps(camera.viewport), isTrue);
      },
    );
  }
}
