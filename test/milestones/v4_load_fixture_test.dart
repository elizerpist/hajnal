import 'historical_board_fixture.dart';
import 'support/road_pixel_assertions.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';

Map<String, dynamic> _fixture() =>
    jsonDecode(
          File(
            'android/app/src/androidTest/assets/v4_load_fixture.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

class _LoadStore implements WaterBoardStore {
  _LoadStore(this.extended);
  final bool extended;
  @override
  Future<WaterState> load() async {
    final fixture = _fixture();
    return WaterState(
      {},
      [
        for (final entry in (fixture['tiles'] as List).asMap().entries)
          WaterTile(
            entry.value['column'] as int,
            entry.value['row'] as int,
            TileType.values.byName(entry.value['type'] as String),
            entry.value['turns'] as int,
            variantId: switch (entry.value['type']) {
              'straight' => 'straight_meadow',
              'curve' => 'curve_meadow',
              'tee' => 'tee_glade',
              _ => throw StateError('Unsupported native load tile'),
            },
            visualSeed: entry.key,
          ),
      ],
      stations: {
        for (final s in fixture['stations'] as List)
          s['key'] as String: StationState(
            s['key'] as String,
            Cell(s['column'] as int, s['row'] as int),
            s['size'] as int,
            s['key'] == 'lookout',
          ),
      },
      perspective: true,
      extended: extended,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'Android performance fixture is one legal network of 50 saved tiles',
    () {
      final fixture =
          jsonDecode(
                File(
                  'android/app/src/androidTest/assets/v4_load_fixture.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final entries = (fixture['tiles'] as List).cast<Map<String, dynamic>>();
      final tiles = [
        for (final entry in entries)
          WaterTile(
            entry['column'] as int,
            entry['row'] as int,
            TileType.values.byName(entry['type'] as String),
            entry['turns'] as int,
          ),
      ];
      expect(tiles, hasLength(50));
      expect(
        tiles.map((tile) => (tile.column, tile.row)).toSet(),
        hasLength(50),
      );
      for (var index = 0; index < tiles.length; index++) {
        expect(
          PathRules.mask(tiles[index].type, tiles[index].turns),
          entries[index]['mask'],
        );
      }
      expect(PathRules.compatible(tiles, stations: [historicalRoot]), isTrue);
      expect(
        PathRules.targets(tiles, TileType.straight, stations: [historicalRoot]),
        contains(const Cell(0, 9)),
      );
    },
  );
  for (final extended in [false, true]) {
    testWidgets(
      'V5 load stations remain visible without overlap, extended=$extended',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        svg.cache.clear();
        rootBundle.evict(forestCatalogAsset);
        await tester.runAsync(() async {
          await (FontLoader(
            'Roboto',
          )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
        });
        final controller = WaterController(_LoadStore(extended));
        await controller.refresh();
        final state = controller.state!;
        final stations = [
          for (final s in state.stations.values)
            StationFootprint(s.anchor, s.size, key: s.key),
        ];
        expect(state.tiles, hasLength(50));
        expect(PathRules.compatible(state.tiles, stations: stations), isTrue);
        expect(
          PathRules.network(state.tiles, stations: stations).reachableRoads,
          hasLength(50),
        );
        final origin = _fixture()['profileOrigin'] as List;
        controller.move(
          (origin[0] as int) - controller.origin.column,
          (origin[1] as int) - controller.origin.row,
        );
        final boundary = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: Center(
              child: RepaintBoundary(
                key: boundary,
                child: SizedBox(
                  width: 380,
                  height: 380,
                  child: WaterBoardView(
                    controller: controller,
                    onOpenCinema: () {},
                  ),
                ),
              ),
            ),
          ),
        );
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
        expect(find.byKey(const Key('water-board')), findsOneWidget);
        final roadCenter = BoardFrame.capture(
          controller,
          380,
        ).camera.project(const Offset(5.5, 6.5));
        expect(await hasRoadPixel(tester, boundary, roadCenter), isTrue);
        final catalog = (await tester.runAsync(ForestCatalog.load))!;
        await tester.runAsync(() async {
          for (final station in stations) {
            await precacheImage(
              AssetImage(
                (catalog.stationCards[station.key] as Map)['card'] as String,
              ),
              boundary.currentContext!,
            );
          }
        });
        await tester.pump();
        for (final delta in [
          const Cell(0, 0),
          const Cell(1, 0),
          const Cell(0, 1),
        ]) {
          controller.move(
            (origin[0] as int) + delta.column - controller.origin.column,
            (origin[1] as int) + delta.row - controller.origin.row,
          );
          final frame = BoardFrame.capture(controller, 380);
          final bounds = <Rect>[];
          for (final station in stations) {
            final points = [
              for (final cell in station.cells)
                ...frame.camera.cellPolygon(cell),
            ];
            var rect = (Path()..addPolygon(points, true)).getBounds();
            final art = catalog
                .artworks['${station.key}_${station.size}x${station.size}']!;
            final anchor = Offset(
              station.anchor.column.toDouble(),
              station.anchor.row.toDouble(),
            );
            final ornaments = [
              for (final prop in art.props)
                (catalog.sprites[prop.sprite]!, prop.point, prop.scale),
              if (art.actor case final actor?)
                (actor.sprite, actor.worldPin, actor.scale),
            ];
            for (final (sprite, point, factor) in ornaments) {
              final pin = anchor + point / 128;
              final scale = frame.camera.uprightScale(pin) * factor;
              rect = rect.expandToInclude(
                (frame.camera.project(pin) - sprite.pin * scale) &
                    Size(sprite.size.width * scale, sprite.size.height * scale),
              );
            }
            expect(frame.camera.viewport.contains(rect.topLeft), isTrue);
            expect(frame.camera.viewport.contains(rect.bottomRight), isTrue);
            bounds.add(rect);
          }
          expect(bounds[0].overlaps(bounds[1]), isFalse);
        }
        controller.move(
          (origin[0] as int) - controller.origin.column,
          (origin[1] as int) - controller.origin.row,
        );
        await tester.pump();
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final png = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List();
          await Directory('evidence/v5-load').create(recursive: true);
          await File(
            'evidence/v5-load/${extended ? 'extended' : 'basic'}-50-roads-stations.png',
          ).writeAsBytes(png);
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox());
        await controller.close();
      },
    );
  }
}
