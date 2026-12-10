import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

void main() {
  final label = Platform.environment['OSVENY_LABEL'] ?? 'ci-control';
  final samples = <Map<String, Object?>>[];
  testWidgets('same vs changed coverage: Classic/Alkony shared resource zone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      await Directory('evidence/osveny-trace-v2').create(recursive: true);
      await File('evidence/osveny-trace-v2/$label-coverage.json').writeAsString(
        jsonEncode({
          'environment':
              'Ubuntu proot ARM64 debug software widget; scripted camera-only preparation control, not pointer latency or paired UI/raster',
          'samples': samples,
        }),
      );
    });
    final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
    final pictures = ForestPictureCatalog(maximumPictures: 128);
    addTearDown(pictures.dispose);
    await finishBoardWork(tester, () async {
      await catalog.prepareTemplates(catalog.artworks.keys.toSet());
      await pictures.prepareDuskMaterials();
      await pictures.prepare({
        for (final theme in MapArtworkTheme.values)
          for (final art in catalog.artworks.values)
            theme.groundAsset(art.ground),
      });
    }());
    final palette = ForestCatalog.fromJson(
      jsonDecode(
            File(
              'assets/artwork/milestones/dusk/catalog.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>,
    ).palette;
    for (final roads in [8, 50]) {
      for (final zoom in [1.0, 2.0]) {
        for (final theme in MapArtworkTheme.values) {
          final c = WaterController(OsvenyMemoryStore(osvenyFixture(roads)));
          await c.refresh();
          final trace = BoardDiagnostics();
          c.diagnostics = trace;
          final projection = BoardProjection.perspective();
          BoardCamera camera(double dx) => BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 412, 892),
            calibrationSide: 412,
            worldFocus: Offset(8.5 + dx, 7.5),
            viewportFocus: const Offset(206, 379.1),
            projection: projection,
            zoom: zoom,
          );
          final baseline = BoardFrame.capture(c, 412, camera: camera(0));
          Future<BoardFrame> paint(double dx) async {
            final frame = BoardFrame.capture(c, 412, camera: camera(dx));
            final op = trace.activeMeasurement;
            await tester.pumpWidget(
              MaterialApp(
                home: WaterBoardView(
                  controller: c,
                  preparedCatalog: catalog,
                  pictures: pictures,
                  theme: theme,
                  requestedTheme: theme,
                  themePalette: theme == MapArtworkTheme.dusk ? palette : null,
                  onOpenCinema: () {},
                  fullscreen: true,
                  frame: frame,
                  onPaintStats: op == null
                      ? null
                      : (_, stats) {
                          trace.event(
                            'renderer',
                            stats['phase'] == 'retained'
                                ? 'retained_counts'
                                : 'paint_counts',
                            op: op,
                            data: stats,
                          );
                        },
                  onDrawn: op == null
                      ? null
                      : (_, draws) {
                          if (trace.activeMeasurement != op) return;
                          trace.submittedFrame(
                            worldRevision: c.state!.revision,
                            cameraRevision: c.cameraChanges.value,
                            editRevision:
                                c.diagnosticState()['editRevision'] as int,
                            roads: roads,
                            stations: 4,
                            draws: [
                              for (final d in draws)
                                {
                                  'cell': [d.cell.column, d.cell.row],
                                  'kind': d.kind,
                                  'asset': d.asset,
                                  'preview': d.preview,
                                },
                            ],
                          );
                        },
                ),
              ),
            );
            await waitForWaterBoard(tester);
            await tester.pump();
            return frame;
          }

          await paint(0);
          for (final dx in [.000001, 1.0]) {
            for (var i = 0; i < 10; i++) {
              await paint(0);
              trace.startLagCapture({'appSha': label});
              final op = trace.accept('pan');
              trace.event(
                'fixture',
                'applied',
                op: op,
                data: c.diagnosticState(),
              );
              final frame = await paint(dx);
              trace.stop();
              final same = setEquals(
                baseline.visibleCells.toSet(),
                frame.visibleCells.toSet(),
              );
              expect(same, dx < .001);
              expect(
                trace.capture.any((r) => r['stage'] == 'draw_submitted'),
                isTrue,
              );
              samples.add({
                'theme': theme.name,
                'roads': roads,
                'stations': 4,
                'zoom': zoom,
                'dx': dx,
                'sameCoverage': same,
                'visibleCells': frame.visibleCells
                    .map((c) => [c.column, c.row])
                    .toList(),
                'repetition': i,
                'report': jsonDecode(trace.report),
              });
            }
          }
          await tester.pumpWidget(const SizedBox());
          trace.dispose();
          await c.close();
          c.dispose();
        }
      }
    }
  });
}
