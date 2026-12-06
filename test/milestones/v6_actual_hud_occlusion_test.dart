import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _RootBoard implements WaterBoardStore {
  _RootBoard(this.perspective);
  final bool perspective;
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 1},
    [],
    stations: const {'lookout': StationState('lookout', Cell(4, 6), 1, true)},
    perspective: perspective,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final screen in [const Size(320, 740), const Size(412, 892)]) {
    testWidgets(
      'all station controls are visible without scrolling at $screen',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = screen;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = WaterController(_RootBoard(false));
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: WaterPage(controller: controller),
          ),
        );
        await waitForWaterBoard(tester);
        await tester.tap(find.byTooltip('Teljes képernyős térkép'));
        await tester.pumpAndSettle();
        await waitForWaterBoard(tester);
        await tester.runAsync(() async {
          final catalogs = tester.widgetList<FutureBuilder<ForestCatalog>>(
            find.byType(FutureBuilder<ForestCatalog>),
          );
          await Future.wait(catalogs.map((catalog) => catalog.future!));
        });
        await tester.pumpAndSettle();
        for (final name in [
          'Kilátó',
          'Kertmozi',
          'Holdstég',
          'Fényszövő',
          'Vámpírkastély',
        ]) {
          expect(
            find.byTooltip(name).hitTestable(),
            findsOneWidget,
            reason: name,
          );
          expect(
            find.byTooltip(name).hitTestable(at: const Alignment(0, .9)),
            findsOneWidget,
            reason: '$name bottom edge',
          );
        }
        await tester.tap(find.byTooltip('Vámpírkastély'));
        await tester.pumpAndSettle();
        expect(find.text('1×1'), findsOneWidget);
        expect(find.text('2×2'), findsOneWidget);
        expect(find.text('3×3'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );
  }

  for (final screen in [const Size(320, 740), const Size(360, 800)]) {
    for (final perspective in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'actual fullscreen action buttons are occluded at $screen text scale $scale 3D=$perspective',
          (tester) async {
            rootBundle.evict(forestCatalogAsset);
            tester.view.physicalSize = screen;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final controller = WaterController(_RootBoard(perspective));
            await tester.pumpWidget(
              MaterialApp(
                theme: hajnalTheme(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: WaterPage(controller: controller),
              ),
            );
            await waitForWaterBoard(tester);
            await tester.tap(find.byTooltip('Teljes képernyős térkép'));
            await tester.pump();
            await waitForWaterBoard(tester);
            await tester.tap(find.byTooltip('Nagyítás'));
            await tester.pump();
            await tester.tap(find.byTooltip('Nagyítás'));
            await tester.pump();
            controller.selectPlaced(const Cell(4, 6));
            await tester.pumpAndSettle();
            final boardFinder = find.byType(WaterBoardView);
            final camera = tester
                .widget<WaterBoardView>(boardFinder)
                .frame!
                .camera;
            final boardTopLeft = tester.getTopLeft(boardFinder);
            void checkButtons(List<String> labels) {
              final currentCamera = tester
                  .widget<WaterBoardView>(boardFinder)
                  .frame!
                  .camera;
              final buttonRects = <Rect>[];
              for (final (index, label) in labels.indexed) {
                final button = find.widgetWithText(
                  index == 0 ? OutlinedButton : FilledButton,
                  label,
                );
                expect(button, findsOneWidget);
                final globalRect = tester.getRect(button);
                final rect = globalRect.shift(-boardTopLeft);
                buttonRects.add(rect);
                final rich = find.descendant(
                  of: find.text(label),
                  matching: find.byType(RichText),
                );
                final paragraph = tester.renderObject<RenderParagraph>(rich);
                final boxes = paragraph.getBoxesForSelection(
                  TextSelection(baseOffset: 0, extentOffset: label.length),
                );
                expect(boxes, isNotEmpty);
                for (final box in boxes) {
                  final visible = MatrixUtils.transformRect(
                    paragraph.getTransformTo(null),
                    box.toRect(),
                  );
                  expect(
                    globalRect.inflate(.1).contains(visible.topLeft),
                    isTrue,
                    reason: '$label text starts inside button',
                  );
                  expect(
                    globalRect.inflate(.1).contains(visible.bottomRight),
                    isTrue,
                    reason: '$label text ends inside button',
                  );
                }
                expect(rect.width, greaterThanOrEqualTo(48));
                expect(rect.height, greaterThanOrEqualTo(48));
                expect(rect.left, greaterThanOrEqualTo(0));
                expect(rect.right, lessThanOrEqualTo(screen.width));
                for (final arrow in [
                  'Nézet balra',
                  'Nézet jobbra',
                  'Nézet felfelé',
                  'Nézet lefelé',
                  'Kicsinyítés',
                  'Nagyítás',
                ]) {
                  expect(
                    tester
                        .getRect(button)
                        .overlaps(tester.getRect(find.byTooltip(arrow))),
                    isFalse,
                    reason: '$label must not cover $arrow',
                  );
                }
                final exposed = <Offset>[];
                for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
                  for (var x = rect.left.ceil(); x < rect.right.floor(); x++) {
                    final point = Offset(x + .5, y + .5);
                    if (!currentCamera.occlusions.any(
                          (hud) => hud.contains(point),
                        ) &&
                        currentCamera.tryUnproject(point) != null) {
                      exposed.add(point);
                    }
                  }
                }
                expect(
                  exposed,
                  isEmpty,
                  reason:
                      '$label actual rect=$rect, hud=${currentCamera.occlusions}, first exposed=${exposed.isEmpty ? null : exposed.first}, count=${exposed.length}',
                );
              }
              final block = buttonRects.first.expandToInclude(buttonRects.last);
              expect(
                currentCamera.occlusions,
                contains(block),
                reason: 'action HUD matches the rendered block',
              );
              for (final arrow in [
                'Nézet balra',
                'Nézet jobbra',
                'Nézet felfelé',
                'Nézet lefelé',
                'Kicsinyítés',
              ]) {
                expect(
                  find.byTooltip(arrow).hitTestable(),
                  findsOneWidget,
                  reason: '$arrow remains reachable',
                );
              }
            }

            checkButtons(['Bezárás', 'Törlés']);
            controller.closeSelection();
            await tester.pump();
            final target =
                boardTopLeft + camera.project(const Offset(5.5, 6.5));
            await tester.tapAt(target);
            await tester.pumpAndSettle();
            expect(controller.target, const Cell(5, 6));
            checkButtons(['Forgatás', 'Lerakás']);
            await tester.pumpWidget(const SizedBox());
            await controller.close();
            controller.dispose();
          },
        );
      }
    }
  }
}
