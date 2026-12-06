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

class _DockBoard implements WaterBoardStore {
  _DockBoard(this.perspective);
  final bool perspective;
  @override
  Future<WaterState> load() async => WaterState(
    {},
    const [WaterTile(6, 7, TileType.straight, 1, variantId: 'straight_meadow')],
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
  test(
    '3x3 dock has approved shore and the south gate has a neighboring road',
    () {
      Map<String, dynamic> read(String p) =>
          jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;
      final runtime = read('assets/artwork/milestones/forest/catalog.json');
      final source = read(
        'docs/implementation/merfoldkovek/erdo-v6/allomasok.json',
      );
      Map<String, dynamic> dock(Map<String, dynamic> d) =>
          (d['stations'] as List).cast<Map<String, dynamic>>().singleWhere(
            (s) => s['id'] == 'holdsteg_3x3',
          );
      expect(dock(runtime), dock(source));
      final gate = StationFootprint(
        const Cell(4, 4),
        3,
        key: 'holdsteg',
      ).gates.singleWhere((g) => g.side == 2);
      expect(gate.neighbor, const Cell(6, 7));
      final scene = ForestGeometry(ForestCatalog.fromJson(runtime), [
        ForestPiece(const Cell(4, 4), 'holdsteg_3x3'),
        ForestPiece(const Cell(6, 7), 'straight_meadow', turns: 1),
      ]);
      expect(
        scene.land.contains(const Offset(4 * 128 + 320, 4 * 128 + 345)),
        isTrue,
      );
      expect(
        scene.land.contains(const Offset(4 * 128 + 320, 4 * 128 + 383)),
        isTrue,
      );
      expect(
        scene.land.contains(const Offset(6 * 128 + 64, 7 * 128 + 5)),
        isTrue,
      );
    },
  );
  for (final perspective in [false, true]) {
    testWidgets(
      'south bend and connected tile render in ${perspective ? '3D' : '2D'}',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));
        final catalog = (await tester.runAsync(() async {
          final c = await ForestCatalog.load();
          await prepareForestAssets(
            tester.element(find.byType(SizedBox)),
            c,
            artworkIds: ['holdsteg_3x3', 'straight_meadow'],
          );
          return c;
        }))!;
        final projection = perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        final camera = BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 350, 350),
          calibrationSide: 350,
          worldFocus: const Offset(6.5, 6.7),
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
                    frame: BoardFrame.capture(controller, 350, camera: camera),
                  ),
                ),
              ),
            ),
          ),
        );
        await waitForWaterBoard(tester);
        final rgba = (await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final raw = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final png = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List();
          await File(
            'evidence/v8-holdsteg-${perspective ? '3d' : '2d'}.png',
          ).writeAsBytes(png);
          image.dispose();
          return raw;
        }))!;
        for (final p in [
          const Offset(320, 345),
          const Offset(320, 382),
          const Offset(320, 390),
        ]) {
          final screen = camera.project(const Offset(4, 4) + p / 128);
          expect(camera.viewport.contains(screen), isTrue);
          final at = (screen.dy.floor() * 350 + screen.dx.floor()) * 4;
          final pixel = rgba.sublist(at, at + 4);
          expect(
            pixel[0],
            greaterThan(pixel[2] + 20),
            reason: 'south road $p: $pixel',
          );
        }
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
