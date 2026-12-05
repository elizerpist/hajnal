import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';

class _DirectoryBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

void main() {
  for (final (perspective, dockSize) in [
    (false, 1),
    (false, 2),
    (true, 1),
    (true, 2),
  ]) {
    testWidgets(
      'forest renders $dockSize×$dockSize dock and upright props in ${perspective ? '3D' : '2D'}',
      (tester) async {
        final catalog = ForestCatalog.fromJson(
          jsonDecode(
                File(
                  'assets/artwork/milestones/forest/catalog.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>,
        );
        final geometry = ForestGeometry(catalog, [
          ForestPiece(const Cell(4, 4), 'straight_pines', seed: 42),
          ForestPiece(const Cell(5, 4), 'straight_gorge', seed: 24),
          ForestPiece(const Cell(6, 4), 'curve_reeds', turns: 2, seed: 12),
          ForestPiece(const Cell(6, 5), 'tee_waypost', turns: 1, seed: 8),
          ForestPiece(const Cell(7, 5), 'holdsteg_${dockSize}x$dockSize'),
        ]);
        final projection = perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        const origin = Cell(3, 3);
        final boundary = GlobalKey();
        tester.view.physicalSize = const Size(400, 400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: DefaultAssetBundle(
              bundle: _DirectoryBundle(),
              child: Center(
                child: RepaintBoundary(
                  key: boundary,
                  child: SizedBox.square(
                    dimension: 350,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ForestGround(
                            geometry: geometry,
                            origin: origin,
                            projection: projection,
                            perspective: perspective,
                          ),
                        ),
                        for (final prop in forestProjectedProps(
                          geometry,
                          origin,
                          projection,
                          350,
                        ))
                          prop.widget(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final raw = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          var distinctFromLake = 0;
          for (var i = 0; i < raw.length; i += 4) {
            if ((raw[i] - 0x86).abs() +
                    (raw[i + 1] - 0xa6).abs() +
                    (raw[i + 2] - 0xb0).abs() >
                30) {
              distinctFromLake++;
            }
          }
          expect(distinctFromLake, greaterThan(2000));
          if (Platform.environment.containsKey('FOREST_CAPTURE')) {
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!.buffer.asUint8List();
            await File(
              'evidence/forest-${perspective ? '3d' : '2d'}-${dockSize}x$dockSize.png',
            ).writeAsBytes(png);
          }
          image.dispose();
        });
      },
    );
  }
}
