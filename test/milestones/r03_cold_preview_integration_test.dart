import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

void main() {
  testWidgets(
    'cold 4x4-edge preview is rendered without stable rebuilds or contour work',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = HajnalDatabase(NativeDatabase.memory());
      final repo = WaterBoardRepository(db, choose: (_) => 0);
      await repo.load();
      await db.customStatement(
        'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
        ['lookout', 2, 7, 1, 1],
      );
      await repo.add(TileType.straight);
      expect(await repo.place(3, 7, TileType.straight, 0), PlaceResult.placed);
      await repo.add(TileType.tee);
      await repo.setTileEngine(true);
      final saved = await repo.load();
      expect(saved.extended, isTrue);
      expect(saved.tiles, hasLength(1));
      expect(saved.tiles.single.column, 3);

      final controller = WaterController(repo);
      await tester.pumpWidget(
        MaterialApp(home: WaterPage(controller: controller)),
      );
      await waitForWaterBoard(tester, complete: true);
      await tester.tap(find.byTooltip('Teljes képernyős térkép'));
      await tester.pump();
      await waitForWaterBoard(tester, complete: true);
      expect(find.byType(WaterBoardView), findsOneWidget);
      expect(find.byType(ForestGround), findsOneWidget);
      final trace = controller.diagnostics!;
      trace.start({'appSha': 'r03-cold-preview-test'});
      BoardMetrics.enabled = true;
      BoardMetrics.reset();
      addTearDown(() => BoardMetrics.enabled = false);

      final board = find.byType(WaterBoardView);
      const target = Cell(4, 7); // East of a stored tile across a 4x4 edge.
      Future<void> waitForPaint(int after, bool Function() displayed) async {
        final timeout = Stopwatch()..start();
        while (timeout.elapsed < const Duration(seconds: 15)) {
          await tester.pump();
          final painted = trace.capture
              .skip(after)
              .any(
                (event) =>
                    event['stage'] == 'world_boundary' &&
                    event['worldRevision'] == controller.state!.revision &&
                    event['cameraRevision'] == controller.cameraChanges.value &&
                    event['editRevision'] ==
                        controller.diagnosticState()['editRevision'],
              );
          if (painted && displayed()) {
            await waitForWaterBoard(tester, complete: true);
            return;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
        }
        fail('The requested revision never reached a visible world paint.');
      }

      await tester.tap(find.byTooltip('Elágazás ×1'));
      await tester.pump();
      expect(controller.selected, TileType.tee);
      expect(controller.targets[target], isNotNull);
      expect(controller.targets[target]!.length, greaterThan(1));
      expect(BoardMetrics.localBuilds, 0);
      expect(BoardMetrics.contourBuilds, 0);

      final targetFrame = tester.widget<WaterBoardView>(board).frame!;
      final projected = targetFrame.visibleTargets.singleWhere(
        (entry) => entry.cell == target && entry.markerVisible,
      );
      final boardBox = tester.renderObject<RenderBox>(board);
      final beforeSelect = trace.capture.length;
      await tester.tapAt(boardBox.localToGlobal(projected.center));
      await waitForPaint(beforeSelect, () {
        final frame = tester.widget<WaterBoardView>(board).frame!;
        final ground = tester.widget<ForestGround>(find.byType(ForestGround));
        return frame.selection == target &&
            frame.previewVariantId != null &&
            ground.geometry.pieces.any(
              (piece) =>
                  piece.cell == target &&
                  piece.artworkId == frame.previewVariantId &&
                  piece.turns == frame.turns,
            );
      });
      expect(controller.target, target);
      expect(controller.canRotate, isTrue);
      expect(BoardMetrics.localBuilds, 0);
      expect(BoardMetrics.contourBuilds, 0);

      final initialTurns = controller.turns;
      final beforeRotate = trace.capture.length;
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Forgatás'),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.text('Forgatás'));
      await waitForPaint(beforeRotate, () {
        final frame = tester.widget<WaterBoardView>(board).frame!;
        final ground = tester.widget<ForestGround>(find.byType(ForestGround));
        return frame.selection == target &&
            frame.turns == controller.turns &&
            ground.geometry.pieces.any(
              (piece) => piece.cell == target && piece.turns == frame.turns,
            );
      });
      expect(controller.turns, isNot(initialTurns));
      final preview = controller.previewChoice!;
      final committedTurns = controller.turns;
      final previewGeometry = tester
          .widget<ForestGround>(find.byType(ForestGround))
          .geometry;
      final previewScene = previewGeometry.fragmentSceneIdentity;
      final previewFragments = previewGeometry.fragments.toList();
      final changedFragments = previewGeometry.addedFragments.toList();
      expect(previewFragments, isNotEmpty);
      expect(changedFragments, isNotEmpty);
      expect(BoardMetrics.localBuilds, 0);
      expect(BoardMetrics.contourBuilds, 0);
      expect(
        trace.capture.where((event) => event['stage'] == 'full_board_read'),
        isEmpty,
      );

      final beforePlace = trace.capture.length;
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Lerakás'))
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.text('Lerakás'));
      await waitForPaint(beforePlace, () {
        final frame = tester.widget<WaterBoardView>(board).frame!;
        return frame.state.tiles.any(
          (tile) => tile.column == target.column && tile.row == target.row,
        );
      });
      expect(controller.target, isNull);
      final placed = controller.state!.tiles.singleWhere(
        (tile) => tile.column == target.column && tile.row == target.row,
      );
      expect(placed.turns, committedTurns);
      expect(placed.variantId, preview.variantId);
      expect(placed.visualSeed, preview.seed);
      expect(controller.state!.counts[TileType.tee], 0);
      final committedGeometry = tester
          .widget<ForestGround>(find.byType(ForestGround))
          .geometry;
      final committedFragments = committedGeometry.fragments.toList();
      expect(
        identical(committedGeometry.fragmentSceneIdentity, previewScene),
        isTrue,
      );
      expect(committedFragments.length, previewFragments.length);
      for (final fragment in previewFragments) {
        expect(
          committedFragments.any((item) => identical(item, fragment)),
          isTrue,
        );
      }
      for (final fragment in changedFragments) {
        expect(
          committedFragments.any((item) => identical(item, fragment)),
          isTrue,
        );
      }
      expect(
        trace.capture.where((event) => event['stage'] == 'full_board_read'),
        isEmpty,
      );
      expect(BoardMetrics.localBuilds, 0);
      expect(BoardMetrics.contourBuilds, 0);

      final initialFrame = tester.widget<WaterBoardView>(board).frame!;
      final initialPoint = initialFrame.camera.project(const Offset(4.5, 7.5));
      final initialOrigin = controller.origin;
      final beforePan = trace.capture.length;
      await tester.tap(find.byTooltip('Nézet jobbra'));
      await waitForPaint(beforePan, () => controller.origin != initialOrigin);
      final movedFrame = tester.widget<WaterBoardView>(board).frame!;
      expect(
        movedFrame.camera.project(const Offset(4.5, 7.5)),
        isNot(initialPoint),
      );
      expect(BoardMetrics.localBuilds, 0);
      expect(BoardMetrics.contourBuilds, 0);
      expect(
        trace.capture.where((event) => event['stage'] == 'full_board_read'),
        isEmpty,
      );
      final reloaded = await repo.load();
      expect(reloaded.extended, isTrue);
      expect(reloaded.tiles, hasLength(2));
      final persisted = reloaded.tiles.singleWhere(
        (tile) => tile.column == 4 && tile.row == 7,
      );
      expect(persisted.variantId, preview.variantId);
      expect(persisted.visualSeed, preview.seed);
      expect(persisted.turns, committedTurns);

      trace.stop();
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );
}
