import 'support/board_test_helpers.dart';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

class _CastleStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {},
    [],
    extended: true,
    perspective: true,
    showStationCards: false,
    stations: const {
      'vampirkastely': StationState('vampirkastely', Cell(4, 4), 3, false),
    },
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Uint8List> _capture(WidgetTester tester, GlobalKey key) async =>
    (await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      image.dispose();
      return bytes;
    }))!;

void main() {
  testWidgets(
    '3D castle tower paints its visible roof when its foot is below the viewport',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      final catalog = (await tester.runAsync(() async {
        final loaded = await ForestCatalog.load();
        await prepareForestAssets(
          tester.element(find.byType(SizedBox)),
          loaded,
        );
        return loaded;
      }))!;
      final geometry = ForestGeometry(catalog, [
        ForestPiece(const Cell(4, 4), 'vampirkastely_3x3'),
      ]);
      final projection = BoardProjection.perspective();
      final viewport = const Rect.fromLTWH(0, 0, 350, 350);
      BoardCamera? chosen;
      ForestProjectedProp? tower;
      for (final zoom in [1.0, 1.5, 2.0]) {
        if (chosen != null) break;
        for (double y = .5; y <= 13.5 && chosen == null; y++) {
          for (double x = .5; x <= 13.5; x++) {
            final candidate = BoardCamera(
              viewport: viewport,
              calibrationSide: 350,
              zoom: zoom,
              worldFocus: Offset(x, y),
              viewportFocus: projection.project(const Offset(.5, .5)) * 350,
              projection: projection,
            );
            final props =
                forestProjectedProps(
                  geometry,
                  const Cell(3, 3),
                  projection,
                  350,
                  camera: candidate,
                ).where(
                  (p) => p.mark.sprite.asset.endsWith('/vampir_belltower.svg'),
                );
            if (props.isEmpty) continue;
            final prop = props.single;
            final foot = candidate.project(prop.mark.worldPin / 128);
            if (foot.dy > 350 &&
                prop.bounds.top < 340 &&
                prop.bounds.left > 20 &&
                prop.bounds.right < 330 &&
                prop.bounds.bottom > 350) {
              chosen = candidate;
              tower = prop;
              break;
            }
          }
        }
      }
      expect(
        chosen,
        isNotNull,
        reason: 'fixture must contain a roof with its foot offscreen',
      );
      final camera = chosen!;
      final prop = tower!;
      expect(camera.project(prop.mark.worldPin / 128).dy, greaterThan(350));
      expect(prop.bounds.top, lessThan(340));
      final controller = WaterController(_CastleStore());
      await controller.refresh();
      controller.move(
        (camera.worldFocus.dx - 3.5).round() - controller.origin.column,
        (camera.worldFocus.dy - 3.5).round() - controller.origin.row,
      );
      while (controller.zoom < camera.zoom) {
        controller.zoomIn();
      }
      expect(
        camera.worldFocus,
        Offset(controller.origin.column + 3.5, controller.origin.row + 3.5),
      );
      expect(camera.zoom, controller.zoom);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: boundary,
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
      final propKey = ValueKey(
        'forest-prop-${prop.mark.sprite.asset}-${prop.mark.worldPin.dx}-${prop.mark.worldPin.dy}',
      );
      expect(find.byKey(propKey), findsOneWidget);
      final actualBytes = await _capture(tester, boundary);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: boundary,
              child: SizedBox.square(
                dimension: 350,
                child: Stack(
                  children: [
                    Positioned.fromRect(
                      rect: prop.bounds,
                      child: SvgPicture.asset(
                        prop.mark.sprite.asset,
                        fit: BoxFit.fill,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final referenceBytes = await _capture(tester, boundary);
      var opaqueReference = 0;
      var matching = 0;
      final region = prop.bounds.intersect(viewport.deflate(5));
      for (var y = region.top.ceil(); y < region.bottom.floor(); y++) {
        for (var x = region.left.ceil(); x < region.right.floor(); x++) {
          final i = (y * 350 + x) * 4;
          if (referenceBytes[i + 3] < 250) continue;
          opaqueReference++;
          if ((actualBytes[i] - referenceBytes[i]).abs() <= 5 &&
              (actualBytes[i + 1] - referenceBytes[i + 1]).abs() <= 5 &&
              (actualBytes[i + 2] - referenceBytes[i + 2]).abs() <= 5) {
            matching++;
          }
        }
      }
      expect(
        opaqueReference,
        greaterThan(20),
        reason: 'reference SVG must paint enough visible opaque pixels',
      );
      expect(
        matching,
        greaterThan(20),
        reason: 'the actual board contains the visible roof pixels',
      );
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );
}
