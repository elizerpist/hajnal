import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

void main() {
  testWidgets(
    'same camera route: cards on/off, Classic/Dusk, 8/50 roads',
    (tester) async {
      final phase = Platform.environment['CARD_LAYOUT_PHASE'];
      if (phase == null) return;
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final samples = <Map<String, Object?>>[];
      final output = Directory('evidence/osveny-hotpaths-holdsteg')
        ..createSync(recursive: true);
      addTearDown(
        () => File('${output.path}/card-camera-$phase.json').writeAsString(
          jsonEncode({
            'base': '89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8',
            'environment':
                'Ubuntu proot ARM64, debug JIT software WidgetTest; scripted frames, not pointer latency; UI/raster/frame ids unavailable',
            'fixture':
                'osveny-v1, seed466, same four stations, 412x892 DPR1, Extended/3D/fullscreen; 10 identical pan/zoom route repetitions per control',
            'samples': samples,
          }),
        ),
      );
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
        for (final theme in MapArtworkTheme.values) {
          for (final enabled in [false, true]) {
            final controller = WaterController(
              OsvenyMemoryStore(
                osvenyFixture(roads).copyWith(showStationCards: enabled),
              ),
            );
            await controller.refresh();
            final trace = BoardDiagnostics();
            controller.diagnostics = trace;
            final boundary = GlobalKey();
            Future<BoardFrame> paint(double dx, double zoom) async {
              final frame = BoardFrame.capture(
                controller,
                412,
                camera: BoardCamera(
                  viewport: const Rect.fromLTWH(0, 0, 412, 892),
                  calibrationSide: 412,
                  worldFocus: Offset(8.5 + dx, 7.5),
                  viewportFocus: const Offset(206, 379.1),
                  projection: BoardProjection.perspective(),
                  zoom: zoom,
                ),
              );
              await tester.pumpWidget(
                MaterialApp(
                  home: RepaintBoundary(
                    key: boundary,
                    child: WaterBoardView(
                      key: ValueKey((roads, theme, enabled)),
                      controller: controller,
                      preparedCatalog: catalog,
                      pictures: pictures,
                      theme: theme,
                      requestedTheme: theme,
                      themePalette: theme == MapArtworkTheme.dusk
                          ? palette
                          : null,
                      onOpenCinema: () {},
                      fullscreen: true,
                      frame: frame,
                    ),
                  ),
                ),
              );
              await waitForWaterBoard(tester);
              await tester.pump();
              return frame;
            }

            await paint(0, 1);
            if (enabled) {
              expect(find.byType(StationCardArt), findsWidgets);
            } else {
              expect(find.byType(StationCardArt), findsNothing);
            }
            for (var repetition = 0; repetition < 10; repetition++) {
              await paint(0, 1);
              for (final route in [
                (action: 'pan', dx: .5, zoom: 1.0),
                (action: 'zoom', dx: .5, zoom: 2.0),
              ]) {
                trace.startLagCapture({'appSha': phase});
                final operation = trace.accept(route.action);
                if (phase == 'timeline') {
                  final marker = <String, Object?>{
                    'op': operation,
                    'roads': roads,
                    'theme': theme.name,
                    'cardsEnabled': enabled,
                    'repetition': repetition,
                    'action': route.action,
                    'frameAssociation': 'unknown',
                  };
                  developer.Timeline.instantSync(
                    'card_control.input',
                    arguments: marker,
                  );
                  SchedulerBinding.instance.scheduleFrameCallback((_) {
                    developer.Timeline.instantSync(
                      'card_control.next_scheduler_callback',
                      arguments: {
                        ...marker,
                        'schedulerPhase':
                            SchedulerBinding.instance.schedulerPhase.name,
                      },
                    );
                  });
                }
                final clock = Stopwatch()..start();
                final frame = await paint(route.dx, route.zoom);
                clock.stop();
                if (phase == 'timeline') {
                  developer.Timeline.instantSync(
                    'card_control.scripted_pump_return',
                    arguments: {
                      'op': operation,
                      'scripted_pump_us': clock.elapsedMicroseconds,
                      'frameAssociation': 'unknown',
                    },
                  );
                }
                trace.stop();
                final events = trace.capture;
                final layouts = events
                    .where((event) => event['stage'] == 'card_layout')
                    .toList();
                expect(layouts, isNotEmpty);
                expect(layouts.every((event) => event['cards'] == 0), !enabled);
                samples.add({
                  'roads': roads,
                  'theme': theme.name,
                  'cardsEnabled': enabled,
                  'repetition': repetition,
                  'action': route.action,
                  'dx': route.dx,
                  'zoom': route.zoom,
                  'visibleCells': frame.visibleCells.length,
                  'scripted_pump_us': clock.elapsedMicroseconds,
                  'frameAssociation': 'unknown',
                  'previous_ui_us': null,
                  'previous_raster_us': null,
                  'events': events,
                });
              }
            }
            if (roads == 50 && enabled) {
              await paint(0, 1);
              await tester.runAsync(() async {
                final image =
                    await (boundary.currentContext!.findRenderObject()!
                            as RenderRepaintBoundary)
                        .toImage(pixelRatio: 1);
                final data = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                File(
                  '${output.path}/card-$phase-${theme.name}.png',
                ).writeAsBytesSync(data!.buffer.asUint8List());
                image.dispose();
              });
            }
            await tester.pumpWidget(const SizedBox());
            trace.dispose();
            await controller.close();
            controller.dispose();
          }
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
