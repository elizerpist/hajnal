import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'support/board_test_helpers.dart';
import 'support/osveny_fixture.dart';

void main() {
  testWidgets('camera movement does not rebuild a prepared world', (
    tester,
  ) async {
    final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
    final pictures = ForestPictureCatalog(maximumPictures: 128);
    await finishBoardWork(tester, () async {
      await catalog.prepareTemplates(catalog.artworks.keys.toSet());
      await pictures.prepare({
        for (final art in catalog.artworks.values) art.ground,
      });
    }());
    final controller = WaterController(OsvenyMemoryStore(osvenyFixture(50)));
    await controller.refresh();
    Future<void> render(double offset) async {
      final frame = BoardFrame.capture(
        controller,
        412,
        camera: BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 412, 892),
          calibrationSide: 412,
          worldFocus: Offset(8.5 + offset, 7.5),
          viewportFocus: const Offset(206, 379),
          projection: BoardProjection.perspective(),
          zoom: 1,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: WaterBoardView(
            controller: controller,
            onOpenCinema: () {},
            preparedCatalog: catalog,
            pictures: pictures,
            frame: frame,
            fullscreen: true,
          ),
        ),
      );
      await waitForWaterBoard(tester);
      await tester.pump();
    }

    BoardMetrics.enabled = true;
    await render(0);
    BoardMetrics.reset();
    final trace = BoardDiagnostics()..startLagCapture({'appSha': 'test'});
    controller.diagnostics = trace;
    trace.accept('pan');
    await render(1);
    expect(BoardMetrics.worldBuilds, 0);
    expect(BoardMetrics.localBuilds, 0);
    final sceneEvents = trace.capture
        .where((event) => event['stage'] == 'scene_prepare')
        .toList();
    expect(sceneEvents, isNotEmpty);
    expect(sceneEvents.every((event) => event['hit'] == true), isTrue);
    BoardMetrics.enabled = false;
    trace.dispose();
    await tester.pumpWidget(const SizedBox());
    pictures.dispose();
    await controller.close();
    controller.dispose();
  });
}
