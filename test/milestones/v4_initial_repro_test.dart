import 'historical_board_fixture.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

void main() {
  for (final cold in [true, false]) {
    testWidgets('V4 baseline Basic 3D real page ${cold ? 'cold' : 'warm'}', (
      tester,
    ) async {
      if (!Platform.environment.containsKey('V4_REPRO')) return;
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
      final fixture =
          jsonDecode(
                File(
                  'docs/implementation/merfoldkovek/erdo-v4/probak.json',
                ).readAsStringSync(),
              )
              as Map;
      final scenario = fixture['mixedTurns'] as Map;
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db);
      await store.setPerspective(true);
      for (final entry in (fixture['stockSetup'] as Map).entries) {
        final type = TileType.values.byName(entry.key as String);
        for (var n = 0; n < (entry.value as int); n++) {
          await store.add(type);
        }
      }
      for (final raw in scenario['placementsInOrder'] as List) {
        final p = raw as List;
        expect(
          await store.place(
            p[0] as int,
            p[1] as int,
            TileType.values.byName(p[2] as String),
            p[3] as int,
          ),
          PlaceResult.placed,
        );
      }
      final controller = WaterController(store);
      final key = GlobalKey();
      if (cold) {
        svg.cache.clear();
        PaintingBinding.instance.imageCache.clear();
      }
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
      expect(controller.state!.perspective, isTrue);
      expect(
        controller.targets.keys,
        containsAll([const Cell(7, 6), const Cell(7, 9)]),
      );
      final trace = <Map<String, dynamic>>[];
      Future<void> capture(String label) async {
        final board = tester.getRect(find.byKey(const Key('water-board')));
        final projection = controller.state!.perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        final origin = controller.origin;
        final target = const Cell(7, 9);
        final targetPoly = projection
            .cellPolygon(target.column - origin.column, target.row - origin.row)
            .map((p) => p * board.width + board.topLeft)
            .toList();
        final center =
            projection.project(
                  Offset(
                    (target.column - origin.column + .5) / 7,
                    (target.row - origin.row + .5) / 7,
                  ),
                ) *
                board.width +
            board.topLeft;
        final data = await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final png = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List();
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          await File(
            'evidence/v4-baseline-${cold ? 'cold' : 'warm'}-$label.png',
          ).writeAsBytes(png);
          final ix =
              ((center.dy.floor() * image.width) + center.dx.floor()) * 4;
          final result = bytes.sublist(ix, ix + 4).toList();
          final roadSamples = <Map<String, dynamic>>[];
          for (final t in controller.state!.tiles) {
            if (!controller.visible(Cell(t.column, t.row))) continue;
            const points = [
              Offset(.5, .08),
              Offset(.92, .5),
              Offset(.5, .92),
              Offset(.08, .5),
            ];
            for (var side = 0; side < 4; side++) {
              final local = points[side];
              final at =
                  projection.project(
                        Offset(
                          (t.column - origin.column + local.dx) / 7,
                          (t.row - origin.row + local.dy) / 7,
                        ),
                      ) *
                      board.width +
                  board.topLeft;
              final i = (at.dy.floor() * image.width + at.dx.floor()) * 4;
              roadSamples.add({
                'cell': [t.column, t.row],
                'side': side,
                'expectedOpen':
                    (PathRules.mask(t.type, t.turns) & (1 << side)) != 0,
                'xy': [at.dx, at.dy],
                'rgba': bytes.sublist(i, i + 4).toList(),
              });
            }
          }
          var borderHits = 0;
          final visible = BoardFrame.capture(
            controller,
            board.width,
          ).visibleTargets.where((t) => t.cell == target);
          if (visible.isNotEmpty) {
            for (final metric in visible.single.outline.computeMetrics()) {
              for (double d = 2; d < metric.length; d += 8) {
                final point =
                    metric.getTangentForOffset(d)!.position + board.topLeft;
                var hit = false;
                for (var dy = -1; dy <= 1; dy++) {
                  for (var dx = -1; dx <= 1; dx++) {
                    final x = point.dx.round() + dx, y = point.dy.round() + dy;
                    if (x < 0 ||
                        y < 0 ||
                        x >= image.width ||
                        y >= image.height) {
                      continue;
                    }
                    final i = (y * image.width + x) * 4;
                    if (bytes[i] < 145 &&
                        bytes[i + 1] < 125 &&
                        bytes[i + 2] > 145) {
                      hit = true;
                    }
                  }
                }
                if (hit) borderHits++;
              }
            }
          }
          image.dispose();
          return {
            'center': result,
            'roadSamples': roadSamples,
            'borderHits': borderHits,
          };
        });
        if (controller.visible(target) &&
            controller.targets.containsKey(target)) {
          final pixel = data!['center'] as List<int>;
          if (controller.target != target) {
            expect(pixel[0], lessThan(145), reason: 'Visible plus in $label');
            expect(
              pixel[2],
              greaterThan(145),
              reason: 'Visible plus in $label',
            );
          }
          expect(
            data['borderHits'] as int,
            greaterThan(2),
            reason: 'Visible dashed outline in $label',
          );
        }
        trace.add({
          'frame': label,
          'revision': controller.state!.revision,
          'origin': [origin.column, origin.row],
          'perspective': controller.state!.perspective,
          'tiles': [
            for (final t in controller.state!.tiles)
              {
                'worldCell': [t.column, t.row],
                'type': t.type.name,
                'turns': t.turns,
                'mask': PathRules.mask(t.type, t.turns),
                'variant': 'Basic',
              },
          ],
          'targets': [
            for (final c in controller.targets.keys) [c.column, c.row],
          ],
          'visibleTargets': [
            for (final c in controller.targets.keys.where(controller.visible))
              [c.column, c.row],
          ],
          'selected': controller.selected.name,
          'ghost': controller.target == null
              ? null
              : [
                  controller.target!.column,
                  controller.target!.row,
                  controller.turns,
                ],
          'target79Corners': [
            for (final p in targetPoly) [p.dx, p.dy],
          ],
          'target79Center': [center.dx, center.dy],
          'centerPixelRgba': data!['center'],
          'roadEdgeSamples': data['roadSamples'],
          'borderPixelHits': data['borderHits'],
        });
      }

      Future<void> step(String tooltip, String label) async {
        await tester.ensureVisible(find.byTooltip(tooltip));
        await tester.tap(find.byTooltip(tooltip));
        await tester.pump();
        await capture('$label-first');
        await tester.pump(const Duration(milliseconds: 16));
        await capture('$label-vsync1');
        await tester.pump(const Duration(milliseconds: 16));
        await capture('$label-vsync2');
      }

      await capture('initial');
      await step('Nézet jobbra', 'right');
      await step('Nézet balra', 'left');
      await step('Nézet felfelé', 'exit');
      expect(controller.origin, const Cell(3, 2));
      expect(controller.visible(const Cell(7, 9)), isFalse);
      await step('Nézet lefelé', 'reenter');
      expect(controller.origin, const Cell(3, 3));
      expect(controller.visible(const Cell(7, 9)), isTrue);
      await tester.pumpAndSettle();
      await capture('reenter-settled');
      // Move until the two rightmost road cells leave the viewport. Clearing
      // the SVG cache immediately before entry exercises newly mounted SVGs.
      for (var n = 0; n < 3; n++) {
        await tester.tap(find.byTooltip('Nézet balra'));
        await tester.pump();
      }
      if (cold) svg.cache.clear();
      await step('Nézet jobbra', 'cold-entry');
      await step('Nézet jobbra', 'rapid-right');
      await step('Nézet balra', 'rapid-left');
      for (var n = 0; n < 2; n++) {
        await tester.tap(find.byTooltip('Nézet jobbra'));
        await tester.pump();
      }
      expect(controller.origin, const Cell(3, 3));
      await tester.tap(find.textContaining('Kanyar ×'));
      await tester.pump();
      final board = tester.getRect(find.byKey(const Key('water-board')));
      Offset cellCenter(Cell c) =>
          board.topLeft +
          BoardProjection.perspective().project(
                Offset(
                  (c.column - controller.origin.column + .5) / 7,
                  (c.row - controller.origin.row + .5) / 7,
                ),
              ) *
              board.width;
      await tester.tapAt(cellCenter(const Cell(7, 9)));
      await tester.pump();
      expect(controller.target, const Cell(7, 9));
      expect(controller.canRotate, isTrue);
      await capture('ghost-first');
      await tester.tap(find.text('Forgatás'));
      await tester.pump();
      await capture('ghost-rotated-first');
      await step('Nézet jobbra', 'ghost-moved');
      await step('Nézet balra', 'ghost-returned');
      await tester.tap(find.text('Lerakom a lapkát'));
      for (var n = 0; n < 50 && controller.state!.revision == 5; n++) {
        await tester.pump();
      }
      expect(controller.state!.revision, 6);
      await capture('placed-first');
      await tester.tap(find.text('Nézet · 3D'));
      for (var n = 0; n < 50 && controller.state!.perspective; n++) {
        await tester.pump();
      }
      expect(controller.state!.perspective, isFalse);
      await capture('control-2d-first');
      await tester.tap(find.text('Nézet · 2D'));
      for (var n = 0; n < 50 && !controller.state!.perspective; n++) {
        await tester.pump();
      }
      expect(controller.state!.perspective, isTrue);
      await capture('control-3d-first');
      File(
        'evidence/v4-baseline-${cold ? 'cold' : 'warm'}.json',
      ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(trace));
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    });
  }
}
