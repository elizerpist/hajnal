import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _FixtureStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 4, TileType.curve: 4, TileType.tee: 4},
    const [
      WaterTile(5, 6, TileType.straight, 0),
      WaterTile(6, 6, TileType.tee, 0),
      WaterTile(6, 7, TileType.curve, 1),
      WaterTile(7, 7, TileType.curve, 3),
      WaterTile(7, 8, TileType.straight, 1),
    ],
    stations: const {'lookout': StationState('lookout', Cell(4, 6), 1, true)},
    perspective: true,
    revision: 5,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('returning target has both pixels on first rendered frame', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final font = FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await font.load();
      await icons.load();
    });
    tester.view.physicalSize = const Size(412, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = WaterController(_FixtureStore());
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: hajnalTheme(),
          home: WaterPage(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await waitForWaterBoard(tester);
    final target = const Cell(7, 9);
    expect(controller.targets.keys, contains(target));
    expect(
      controller.state!.tiles.map((t) => PathRules.mask(t.type, t.turns)),
      [10, 14, 3, 12, 5],
    );
    expect(controller.origin, const Cell(3, 3));
    await tester.tap(find.byTooltip('Nézet felfelé'));
    await tester.pump();
    expect(controller.origin, const Cell(3, 2));
    expect(controller.visible(target), isFalse);
    await tester.tap(find.byTooltip('Nézet lefelé'));
    await tester.pump();
    expect(controller.origin, const Cell(3, 3));
    final board = tester.getRect(find.byKey(const Key('water-board')));
    final geometry = BoardFrame.capture(
      controller,
      board.width,
    ).visibleTargets.singleWhere((t) => t.cell == target);
    final pixels = await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      final center = geometry.center + board.topLeft;
      final i = (center.dy.floor() * image.width + center.dx.floor()) * 4;
      final centerPixel = data.sublist(i, i + 4);
      var hits = 0;
      for (final metric in geometry.outline.computeMetrics()) {
        for (double d = 2; d < metric.length; d += 8) {
          final p = metric.getTangentForOffset(d)!.position + board.topLeft;
          var hit = false;
          for (var y = -1; y <= 1; y++) {
            for (var x = -1; x <= 1; x++) {
              final ix = p.dx.round() + x, iy = p.dy.round() + y;
              if (ix < 0 || iy < 0 || ix >= image.width || iy >= image.height) {
                continue;
              }
              final j = (iy * image.width + ix) * 4;
              if (data[j] < 145 && data[j + 1] < 125 && data[j + 2] > 145) {
                hit = true;
              }
            }
          }
          if (hit) hits++;
        }
      }
      image.dispose();
      return (centerPixel, hits);
    });
    expect(pixels!.$1[0], lessThan(145), reason: 'The plus must be painted');
    expect(pixels.$1[2], greaterThan(145), reason: 'The plus must be painted');
    expect(
      pixels.$2,
      greaterThan(2),
      reason: 'The projected dashed outline must be painted',
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
