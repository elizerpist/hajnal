import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart'
    show ForestDraw;

import 'support/board_test_helpers.dart';

class _AlignmentStore implements WaterBoardStore {
  _AlignmentStore(this.perspective, this.extended);
  final bool perspective, extended;

  @override
  Future<WaterState> load() async => WaterState(
    {for (final type in TileType.values) type: 4},
    const [
      WaterTile(6, 7, TileType.straight, 1, variantId: 'straight_meadow'),
      WaterTile(6, 8, TileType.curve, 1, variantId: 'curve_meadow'),
      WaterTile(7, 8, TileType.straight, 0, variantId: 'straight_meadow'),
      WaterTile(8, 8, TileType.straight, 0, variantId: 'straight_meadow'),
    ],
    stations: const {
      'leghajokikoto': StationState('leghajokikoto', Cell(4, 4), 3, true),
    },
    perspective: perspective,
    extended: extended,
    showStationCards: false,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// These are the inner walkable-road colours in the committed Basic and
// Extended SVGs. A small allowance includes raster antialiasing at their edges.
bool _isRoadPixel(
  Uint8List bytes,
  int width,
  Offset point, {
  bool edge = false,
}) {
  final x = point.dx.floor(), y = point.dy.floor();
  if (x < 0 || x >= width || y < 0) return false;
  final i = (y * width + x) * 4;
  if (i + 3 >= bytes.length) return false;
  return [
    const Color(0xfff3dfb2),
    const Color(0xfff9e8bf),
    if (edge) const Color(0xffe4cda2),
    if (edge) const Color(0xffdfc295),
  ].any(
    (color) =>
        (bytes[i] - color.r * 255).abs() <= 13 &&
        (bytes[i + 1] - color.g * 255).abs() <= 13 &&
        (bytes[i + 2] - color.b * 255).abs() <= 13 &&
        bytes[i + 3] == 255,
  );
}

/// Measures the visible road on both sides, relative to their projected
/// centreline. The section exactly on the edge must also contain road pixels.
({bool accepted, double? separation, String detail}) _roadAtEdge(
  Uint8List bytes,
  int width,
  BoardCamera camera,
  Offset edge,
  Offset tangent,
) {
  final across = Offset(-tangent.dy, tangent.dx);
  final centers = <double>[];
  for (final along in [-.06, .06]) {
    final world = edge + tangent * along;
    final projected = camera.project(world);
    final vector =
        camera.project(world + across * .1) -
        camera.project(world - across * .1);
    if (vector.distance == 0) {
      return (
        accepted: false,
        separation: null,
        detail: 'zero-width projection',
      );
    }
    final normal = vector / vector.distance;
    // Locate the nearest continuous run of inner-colour road pixels.
    final runs = <(double, double)>[];
    double? first;
    for (var sample = -96; sample <= 97; sample++) {
      final offset = sample / 4;
      final hit =
          sample <= 96 &&
          _isRoadPixel(bytes, width, projected + normal * offset);
      if (hit) {
        first ??= offset;
      } else if (first != null) {
        final last = (sample - 1) / 4;
        if (last - first >= 1) runs.add((first, last));
        first = null;
      }
    }
    if (runs.isEmpty) {
      return (
        accepted: false,
        separation: null,
        detail: 'no road on side $along',
      );
    }
    runs.sort(
      (a, b) => ((a.$1 + a.$2) / 2).abs().compareTo(((b.$1 + b.$2) / 2).abs()),
    );
    centers.add((runs.first.$1 + runs.first.$2) / 2);
  }
  final separation = (centers[0] - centers[1]).abs();
  final middle = camera.project(edge);
  final vector =
      camera.project(edge + across * .1) - camera.project(edge - across * .1);
  if (vector.distance == 0) {
    return (accepted: false, separation: separation, detail: 'zero-width edge');
  }
  final crossing =
      middle + vector / vector.distance * ((centers[0] + centers[1]) / 2);
  final continuous = _isRoadPixel(bytes, width, crossing, edge: true);
  return (
    accepted:
        continuous &&
        separation <= 1 &&
        centers.every((center) => center.abs() <= 1),
    separation: separation,
    detail:
        'centreline difference: $separation raster px; '
        'road pixel on edge: $continuous; offsets: $centers',
  );
}

void main() {
  for (final perspective in [false, true]) {
    for (final extended in [false, true]) {
      testWidgets('actual road pixels meet across edges, pan and return '
          '3D=$perspective Extended=$extended', (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = WaterController(
          _AlignmentStore(perspective, extended),
        );
        await controller.refresh();
        final boundary = GlobalKey();
        final fullscreen = extended;
        final boardSize = fullscreen
            ? const Size(412, 892)
            : const Size(380, 380);
        const side = 380.0;
        final reports = <List<ForestDraw>>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: RepaintBoundary(
                key: boundary,
                child: SizedBox.fromSize(
                  size: boardSize,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([
                      controller,
                      controller.cameraChanges,
                    ]),
                    builder: (context, _) => WaterBoardView(
                      controller: controller,
                      onOpenCinema: () {},
                      fullscreen: fullscreen,
                      calibrationSide: side,
                      onDrawn: (_, draws) => reports.add(draws),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await waitForWaterBoard(tester, complete: true);
        await tester.pump();
        expect(
          reports
              .expand((draws) => draws)
              .any((draw) => draw.kind == 'station'),
          isTrue,
        );
        expect(
          reports
              .expand((draws) => draws)
              .any((draw) => draw.kind == 'road' && !draw.preview),
          isTrue,
        );

        Future<void> check() async {
          final projection = perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat();
          final camera = BoardCamera(
            viewport: Offset.zero & boardSize,
            calibrationSide: side,
            worldFocus: Offset(
              controller.origin.column + 3.5,
              controller.origin.row + 3.5,
            ),
            viewportFocus: fullscreen
                ? Offset(boardSize.width * .5, boardSize.height * .425)
                : projection.project(const Offset(.5, .5)) * side,
            projection: projection,
          );
          final image = (await tester.runAsync(
            () =>
                (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage(),
          ))!;
          final bytes = (await tester.runAsync(
            () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
          ))!.buffer.asUint8List();
          for (final edge in [
            // Station south gate meets the road at (6, 7).
            (const Offset(6.5, 7), const Offset(0, 1)),
            // A curve and straight meet within a block.
            (const Offset(7, 8.5), const Offset(1, 0)),
            // Straight roads cross the four-cell block boundary x=8.
            (const Offset(8, 8.5), const Offset(1, 0)),
          ]) {
            final result = _roadAtEdge(
              bytes,
              image.width,
              camera,
              edge.$1,
              edge.$2,
            );
            if (!result.accepted) {
              final png = (await tester.runAsync(
                () => image.toByteData(format: ui.ImageByteFormat.png),
              ))!;
              await tester.runAsync(
                () => File(
                  'evidence/r03-edge-$perspective-$extended.png',
                ).writeAsBytes(png.buffer.asUint8List()),
              );
              final projected = camera.project(edge.$1);
              final index =
                  (projected.dy.floor() * image.width + projected.dx.floor()) *
                  4;
              if (index >= 0 && index + 3 < bytes.length) {
                debugPrint(
                  'edge ${edge.$1} at $projected: '
                  '${bytes.sublist(index, index + 4)}',
                );
              }
            }
            expect(
              result.accepted,
              isTrue,
              reason: 'world edge ${edge.$1}: ${result.detail}',
            );
            expect(result.separation, isNotNull);
            expect(result.separation!, lessThanOrEqualTo(1));

            // The identical measurement must reject a deliberately cut road.
            final broken = Uint8List.fromList(bytes);
            final center = camera.project(edge.$1);
            for (
              var y = center.dy.floor() - 3;
              y <= center.dy.floor() + 3;
              y++
            ) {
              for (
                var x = center.dx.floor() - 3;
                x <= center.dx.floor() + 3;
                x++
              ) {
                final index = (y * image.width + x) * 4;
                if (index >= 0 && index + 3 < broken.length) {
                  broken[index] = broken[index + 1] = broken[index + 2] = 0;
                }
              }
            }
            final control = _roadAtEdge(
              broken,
              image.width,
              camera,
              edge.$1,
              edge.$2,
            );
            expect(
              control.accepted,
              isFalse,
              reason: 'a deliberately cut road must fail the same check',
            );
          }
          image.dispose();
        }

        await check();
        controller.move(0, 1);
        await tester.pump();
        await check();
        controller.move(0, -1);
        await tester.pump();
        await check();
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      });
    }
  }
}
