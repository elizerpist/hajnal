import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_diagnostic_probe.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _Board implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 2},
    [],
    stations: const {'lookout': StationState('lookout', Cell(7, 7), 1, true)},
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

RenderObject _commonAncestor(RenderObject a, RenderObject b) {
  final ancestors = <RenderObject>{};
  for (RenderObject? node = a; node != null; node = node.parent) {
    ancestors.add(node);
  }
  for (RenderObject? node = b; node != null; node = node.parent) {
    if (ancestors.contains(node)) return node;
  }
  throw StateError('World and HUD have no shared ancestor');
}

void main() {
  for (final fullscreen in [false, true]) {
    for (final recording in [false, true]) {
      testWidgets(
        'world isolates external HUD paints, fullscreen=$fullscreen recording=$recording',
        (tester) async {
          rootBundle.evict(forestCatalogAsset);
          tester.view.physicalSize = const Size(412, 1200);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final controller = WaterController(_Board());
          addTearDown(controller.dispose);
          await tester.pumpWidget(
            MaterialApp(home: WaterPage(controller: controller)),
          );
          await waitForWaterBoard(tester);
          if (fullscreen) {
            await tester.tap(find.byTooltip('Teljes képernyős térkép'));
            await tester.pumpAndSettle();
          }
          if (recording) {
            controller.diagnostics!.start({'test': 'r01'});
            await tester.pumpAndSettle();
          }
          final worldFinder = find.byWidgetPredicate(
            (w) => w is BoardDiagnosticProbe && w.kind == 'world_boundary',
          );
          final hudFinder = find
              .byWidgetPredicate(
                (w) =>
                    w is BoardDiagnosticProbe &&
                    w.kind == 'hud_boundary' &&
                    w.details()['action'] == 'pan',
              )
              .first;
          expect(worldFinder, findsOneWidget);
          expect(hudFinder, findsOneWidget);
          final boundary = find.byKey(
            const ValueKey('water-world-repaint-boundary'),
          );
          expect(boundary, findsOneWidget);
          expect(
            tester.widget<RepaintBoundary>(boundary).child,
            same(tester.widget<BoardDiagnosticProbe>(worldFinder)),
          );
          expect(
            tester.widget<BoardDiagnosticProbe>(worldFinder).child,
            isA<WaterBoardView>(),
          );
          expect(
            find.descendant(of: boundary, matching: hudFinder),
            findsNothing,
          );
          final world = tester.renderObject(worldFinder);
          final hud = tester.renderObject(hudFinder);
          final shared = _commonAncestor(world, hud);
          var worldPaints = 0;
          var hudPaints = 0;
          final paintedRevisions = <int>[];
          final previous = debugOnProfilePaint;
          debugOnProfilePaint = (object) {
            previous?.call(object);
            if (identical(object, world)) {
              worldPaints++;
              paintedRevisions.add(
                tester
                        .widget<BoardDiagnosticProbe>(worldFinder)
                        .details()['cameraRevision']!
                    as int,
              );
            }
            if (identical(object, hud)) hudPaints++;
          };
          addTearDown(() => debugOnProfilePaint = previous);
          final initialRevision = controller.cameraChanges.value;
          shared.markNeedsPaint();
          await tester.pump();
          expect(controller.cameraChanges.value, initialRevision);
          expect(
            hudPaints,
            greaterThan(0),
            reason: 'positive control: HUD must actually paint',
          );
          expect(
            worldPaints,
            0,
            reason: 'external HUD repaint must not repaint the world',
          );

          final board = find.byType(WaterBoardView);
          var frame = tester.widget<WaterBoardView>(board).frame!;
          final target = frame.visibleTargets
              .firstWhere((t) => t.markerVisible)
              .cell;
          var position = frame.visibleTargets
              .firstWhere((t) => t.cell == target)
              .center;
          final origin = controller.origin;
          worldPaints = 0;
          paintedRevisions.clear();
          await tester.tap(find.byTooltip('Nézet jobbra'));
          await tester.pumpAndSettle();
          expect(controller.origin.column, origin.column + 1);
          expect(worldPaints, greaterThan(0));
          expect(paintedRevisions, contains(controller.cameraChanges.value));
          frame = tester.widget<WaterBoardView>(board).frame!;
          var moved = frame.visibleTargets
              .firstWhere((t) => t.cell == target && t.markerVisible)
              .center;
          expect(moved, isNot(position));
          position = moved;
          worldPaints = 0;
          paintedRevisions.clear();
          await tester.tap(find.byTooltip('Nagyítás'));
          await tester.pumpAndSettle();
          expect(controller.zoom, 1.5);
          expect(worldPaints, greaterThan(0));
          expect(paintedRevisions, contains(controller.cameraChanges.value));
          frame = tester.widget<WaterBoardView>(board).frame!;
          moved = frame.visibleTargets
              .firstWhere((t) => t.cell == target && t.markerVisible)
              .center;
          expect(moved, isNot(position));
          debugOnProfilePaint = previous;
          await tester.pumpWidget(const SizedBox());
          await controller.close();
        },
      );
    }
  }
}
