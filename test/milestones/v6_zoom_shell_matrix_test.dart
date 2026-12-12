import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart'
    show WaterBoard;
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

Future<void> _tap(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

BoardCamera _camera(WidgetTester tester) =>
    tester.widget<WaterBoardView>(find.byType(WaterBoardView)).frame!.camera;

void _verifyInverse(BoardCamera camera, String state) {
  var checked = 0;
  for (var y = 0.25; y < WaterBoard.size; y += 0.5) {
    for (var x = 0.25; x < WaterBoard.size; x += 0.5) {
      final screen = camera.project(Offset(x, y));
      final world = camera.tryUnproject(screen);
      if (world == null) continue;
      expect(
        (camera.project(world) - screen).distance,
        lessThanOrEqualTo(.01),
        reason: state,
      );
      checked++;
    }
  }
  expect(
    checked,
    greaterThan(5),
    reason: 'insufficient visible world points: $state',
  );
}

void _verifyCommonCamera(BoardCamera compact, BoardCamera full, String state) {
  expect(full.worldFocus, compact.worldFocus, reason: state);
  expect(full.zoom, compact.zoom, reason: state);
  final focus = compact.worldFocus;
  final translation = full.project(focus) - compact.project(focus);
  for (final delta in [
    const Offset(.25, 0),
    const Offset(0, .25),
    const Offset(.25, .25),
  ]) {
    final point = focus + delta;
    final difference = full.project(point) - compact.project(point);
    expect(
      (difference - translation).distance,
      lessThan(.01),
      reason: 'same world-cell scale $state',
    );
  }
}

void main() {
  for (final (screen, textScale) in [
    (const Size(360, 740), 1.0),
    (const Size(412, 892), 1.0),
    (const Size(320, 740), 2.0),
  ]) {
    testWidgets('camera shell/mode/zoom matrix $screen text=$textScale', (
      tester,
    ) async {
      rootBundle.evict(forestCatalogAsset);
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = HajnalDatabase(NativeDatabase.memory());
      final controller = WaterController(WaterBoardRepository(db));
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: WaterPage(controller: controller),
        ),
      );
      await waitForWaterBoard(tester);

      for (final extended in [false, true]) {
        if (controller.state!.extended != extended) {
          await _tap(tester, find.text(extended ? 'Extended' : 'Basic'));
        }
        expect(controller.state!.extended, extended);
        for (final perspective in [false, true]) {
          if (controller.state!.perspective != perspective) {
            await _tap(
              tester,
              find.text('Nézet · ${perspective ? '2D' : '3D'}'),
            );
          }
          expect(controller.state!.perspective, perspective);
          for (final zoom in [1.0, 1.5, 2.0, .75, .5]) {
            while (controller.zoom > zoom) {
              final before = controller.zoom;
              await _tap(tester, find.byTooltip('Kicsinyítés'));
              expect(
                controller.zoom,
                lessThan(before),
                reason: 'zoom control must remain reachable',
              );
            }
            while (controller.zoom < zoom) {
              final before = controller.zoom;
              await _tap(tester, find.byTooltip('Nagyítás'));
              expect(
                controller.zoom,
                greaterThan(before),
                reason: 'zoom control must remain reachable',
              );
            }
            final state =
                'extended=$extended 3D=$perspective zoom=$zoom screen=$screen';
            final origin = controller.origin;
            final compact = _camera(tester);
            expect(compact.zoom, zoom, reason: state);
            if (zoom >= 1) {
              expect(
                compact.worldFocus,
                Offset(origin.column + 3.5, origin.row + 3.5),
                reason: state,
              );
            }
            _verifyInverse(compact, '$state compact');
            await _tap(tester, find.byTooltip('Teljes képernyős térkép'));
            final full = _camera(tester);
            expect(controller.origin, origin, reason: state);
            expect(controller.zoom, zoom, reason: state);
            expect(controller.state!.extended, extended, reason: state);
            expect(controller.state!.perspective, perspective, reason: state);
            if (zoom >= 1) _verifyCommonCamera(compact, full, state);
            _verifyInverse(full, '$state full');
            if (zoom == 2) {
              for (var i = 0; i < 2; i++) {
                final current = controller.state!.extended;
                await _tap(
                  tester,
                  find.byTooltip(
                    current
                        ? 'Extended, váltás Basic módra'
                        : 'Basic, váltás Extended módra',
                  ),
                );
                expect(controller.state!.extended, !current, reason: state);
                expect(controller.zoom, zoom, reason: state);
                expect(controller.origin, origin, reason: state);
              }
              for (var i = 0; i < 2; i++) {
                final current = controller.state!.perspective;
                await _tap(
                  tester,
                  find.byTooltip(
                    current ? '3D, váltás 2D-re' : '2D, váltás 3D-re',
                  ),
                );
                expect(controller.state!.perspective, !current, reason: state);
                expect(controller.zoom, zoom, reason: state);
                expect(controller.origin, origin, reason: state);
              }
              expect(controller.state!.extended, extended, reason: state);
              expect(controller.state!.perspective, perspective, reason: state);
              _verifyCommonCamera(
                compact,
                _camera(tester),
                '$state full toggled',
              );
              _verifyInverse(_camera(tester), '$state full toggled');
            }
            await _tap(tester, find.byTooltip('Kompakt térkép'));
            expect(controller.origin, origin, reason: state);
            expect(controller.zoom, zoom, reason: state);
            if (zoom >= 1) {
              _verifyCommonCamera(compact, _camera(tester), '$state returned');
            }
          }
        }
      }
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await db.close();
    });
  }
}
