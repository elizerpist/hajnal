import 'support/board_test_helpers.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
Map<String, dynamic> _station(Map<String, dynamic> data) =>
    (data['stations'] as List).cast<Map<String, dynamic>>().singleWhere(
      (s) => s['id'] == 'holdsteg_3x3',
    );

class _DockBoard implements WaterBoardStore {
  _DockBoard(this.perspective);
  final bool perspective;
  @override
  Future<WaterState> load() async => WaterState(
    {},
    const [WaterTile(7, 4, TileType.straight, 0, variantId: 'straight_meadow')],
    extended: true,
    perspective: perspective,
    showStationCards: false,
    stations: const {
      'holdsteg': StationState('holdsteg', Cell(4, 4), 3, false),
    },
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('3×3 east gate is timber and retains water on joining the east road', () {
    final runtime = _json('assets/artwork/milestones/forest/catalog.json');
    final source = _json(
      'docs/implementation/merfoldkovek/erdo-v6/allomasok.json',
    );
    Map<String, dynamic> east(Map<String, dynamic> data) =>
        (_station(data)['gates'] as List)
            .cast<Map<String, dynamic>>()
            .singleWhere((g) => g['side'] == 'E');
    expect(east(runtime), {
      'cell': [2, 0],
      'side': 'E',
      'point': [384, 64],
      'surface': 'timber',
    });
    expect(east(runtime), east(source));
    final footprint = StationFootprint(const Cell(4, 4), 3, key: 'holdsteg');
    final gate = footprint.gates.singleWhere((g) => g.side == 1);
    expect(gate.cell, const Cell(6, 4));
    expect(gate.neighbor, const Cell(7, 4));
    final pieces = [
      ForestPiece(const Cell(4, 4), 'holdsteg_3x3'),
      ForestPiece(const Cell(7, 4), 'straight_meadow'),
    ];
    final scene = ForestGeometry(ForestCatalog.fromJson(runtime), pieces);
    const underPlank = Offset(4 * 128 + 376, 4 * 128 + 64);
    expect(scene.land.contains(underPlank), isFalse);
    // Negative control: the same artwork under a non-dock id receives the generic
    // land connector and covers the point that must remain water.
    final copy = Map<String, dynamic>.from(_station(runtime));
    copy['id'] = 'ordinary_3x3';
    (runtime['stations'] as List).add(copy);
    final ordinary = ForestGeometry(ForestCatalog.fromJson(runtime), [
      ForestPiece(const Cell(4, 4), 'ordinary_3x3'),
      pieces.last,
    ]);
    expect(
      ordinary.land.contains(underPlank),
      isTrue,
      reason: 'control proves this point catches incorrect shore joining',
    );
  });

  for (final perspective in [false, true]) {
    for (final zoom in [1.0, 1.5, 2.0]) {
      testWidgets(
        'joined east plank and adjacent water render in ${perspective ? '3D' : '2D'} at $zoom×',
        (tester) async {
          await tester.pumpWidget(const MaterialApp(home: SizedBox()));
          final catalog = (await tester.runAsync(() async {
            final loaded = await ForestCatalog.load();
            await prepareForestAssets(
              tester.element(find.byType(SizedBox)),
              loaded,
              artworkIds: ['holdsteg_3x3', 'straight_meadow'],
            );
            return loaded;
          }))!;
          final projection = perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat();
          final camera = BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 350, 350),
            calibrationSide: 350,
            zoom: zoom,
            worldFocus: const Offset(6.7, 4.5),
            viewportFocus: projection.project(const Offset(.5, .5)) * 350,
            projection: projection,
          );
          final controller = WaterController(_DockBoard(perspective));
          await controller.refresh();
          final key = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: Center(
                child: RepaintBoundary(
                  key: key,
                  child: SizedBox.square(
                    dimension: 350,
                    child: WaterBoardView(
                      controller: controller,
                      onOpenCinema: () {},
                      preparedCatalog: catalog,
                      frame: BoardFrame.capture(
                        controller,
                        350,
                        camera: camera,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await waitForWaterBoard(tester);
          final raw = (await tester.runAsync(() async {
            final render =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await render.toImage();
            final result = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            image.dispose();
            return result;
          }))!;
          List<int> pixel(Offset local) {
            final p = camera.project(const Offset(4, 4) + local / 128);
            expect(camera.viewport.contains(p), isTrue);
            final i = (p.dy.floor() * 350 + p.dx.floor()) * 4;
            return raw.sublist(i, i + 4);
          }

          final wood = pixel(const Offset(370, 64));
          final water = pixel(const Offset(370, 82));
          expect(
            wood[0],
            greaterThan(wood[2] + 15),
            reason: 'wood pixel $wood',
          );
          expect(
            water[1],
            greaterThan(water[0] + 5),
            reason: 'water pixel $water',
          );
          expect(
            water[2],
            greaterThan(water[0] + 5),
            reason: 'water pixel $water',
          );
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
        },
      );
    }
  }
}
