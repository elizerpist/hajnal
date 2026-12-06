import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

class _EmptyStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState({}, []);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'camera changes do not notify unrelated board state listeners',
    () async {
      final controller = WaterController(_EmptyStore());
      await controller.refresh();
      var boardUpdates = 0;
      var cameraUpdates = 0;
      controller.addListener(() => boardUpdates++);
      controller.cameraChanges.addListener(() => cameraUpdates++);
      controller.move(1, 0);
      controller.zoomIn();
      expect(boardUpdates, 0);
      expect(cameraUpdates, 2);
      controller.dispose();
    },
  );
  testWidgets(
    'focusing a three-cell station at 2x keeps its entrance visible',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = WaterController(_EmptyStore());
      await controller.refresh();
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: WaterPage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      controller.zoomIn();
      controller.zoomIn();
      await tester.pump();
      controller.showFootprint(const Cell(8, 8), 3, key: 'lookout');
      await tester.pump();
      final camera = tester
          .widget<WaterBoardView>(find.byType(WaterBoardView))
          .frame!
          .camera;
      final entrance = camera.project(const Offset(11.5, 8.5));
      expect(camera.tryUnproject(entrance), isNotNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
  testWidgets('empty board does not announce routine game instructions', (
    tester,
  ) async {
    final controller = WaterController(_EmptyStore());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Elsőként a Kilátót rakd le.'), findsNothing);
    expect(find.text('Kérj egy lapkát a kezdéshez.'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('camera taps commit once, cancellation does not move', (
    tester,
  ) async {
    final controller = WaterController(_EmptyStore());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pumpAndSettle();
    final start = controller.origin;
    final left = find.byTooltip('Nézet balra');
    final right = find.byTooltip('Nézet jobbra');
    final gesture = await tester.startGesture(tester.getCenter(left));
    await tester.pump();
    expect(controller.origin, start);
    await gesture.moveBy(const Offset(0, -100));
    await gesture.up();
    await tester.pump();
    expect(controller.origin, start);
    for (var i = 0; i < 16; i++) {
      await tester.tap(i.isEven ? left : right);
      await tester.pump();
      expect(controller.origin.column, start.column - (i.isEven ? 1 : 0));
    }
    for (var i = 0; i < 16; i++) {
      await tester.tap(i.isEven ? left : right);
      expect(
        controller.origin.column,
        start.column - (i.isEven ? 1 : 0),
        reason: 'each rapid tap changes the origin before another frame',
      );
    }
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('zoom follows the same focus in compact and fullscreen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = WaterController(_EmptyStore());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    double pitch() {
      final camera = tester
          .widget<WaterBoardView>(find.byType(WaterBoardView))
          .frame!
          .camera;
      final focus = camera.worldFocus;
      return (camera.project(focus + const Offset(1, 0)) -
              camera.project(focus))
          .distance;
    }

    VoidCallback? zoomAction(String label) => tester
        .widget<IconButton>(
          find.ancestor(
            of: find.byTooltip(label),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed;

    expect(pitch(), closeTo(380 / 7, .01));
    expect(find.byTooltip('Kicsinyítés'), findsOneWidget);
    expect(find.byTooltip('Nagyítás'), findsOneWidget);
    expect(zoomAction('Kicsinyítés'), isNotNull);
    expect(zoomAction('Nagyítás'), isNotNull);
    await tester.tap(find.byTooltip('Nagyítás'));
    await tester.pumpAndSettle();
    expect(pitch(), closeTo(380 / 7 * 1.5, .01));
    expect(zoomAction('Kicsinyítés'), isNotNull);
    expect(zoomAction('Nagyítás'), isNotNull);
    await tester.tap(find.byTooltip('Nagyítás'));
    await tester.pumpAndSettle();
    expect(pitch(), closeTo(380 / 7 * 2, .01));
    expect(zoomAction('Nagyítás'), isNull);
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pumpAndSettle();
    expect(pitch(), closeTo(380 / 7 * 2, .01));
    expect(zoomAction('Nagyítás'), isNull);
    await tester.tap(find.byTooltip('Kicsinyítés'));
    await tester.pumpAndSettle();
    expect(pitch(), closeTo(380 / 7 * 1.5, .01));
    await tester.tap(find.byTooltip('Kicsinyítés'));
    await tester.pumpAndSettle();
    expect(pitch(), closeTo(380 / 7, .01));
    expect(zoomAction('Kicsinyítés'), isNotNull);
    await tester.tap(find.byTooltip('Kicsinyítés'));
    await tester.pumpAndSettle();
    expect(pitch(), closeTo(380 / 7 * .75, .01));
    await tester.tap(find.byTooltip('Kicsinyítés'));
    await tester.pumpAndSettle();
    expect(pitch(), closeTo(380 / 7 * .5, .01));
    expect(zoomAction('Kicsinyítés'), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
