import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';
import 'package:hajnal/features/walkable_path/data/bundle_walk_assets.dart';
import 'package:hajnal/features/walkable_path/presentation/walk_page.dart';
import 'package:hajnal/features/walkable_path/presentation/walk_painters.dart';

void main() {
  testWidgets('opt-in real artwork app walkthrough capture', (tester) async {
    if (!Platform.environment.containsKey('CAPTURE_WALK')) return;
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await (FontLoader(
        'Roboto',
      )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    final controller = WalkController(BundleWalkAssets());
    await tester.runAsync(controller.open);
    expect(controller.error, isNull);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          theme: hajnalTheme(),
          home: WalkPage(controller: controller),
        ),
      ),
    );
    final camera = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    Future<void> ready() async {
      final rect = visibleWorld(camera, const Size(412, 892));
      await tester.runAsync(
        () => controller.viewport((
          x: rect.left,
          y: rect.top,
          width: rect.width,
          height: rect.height,
        )),
      );
      await tester.pump();
      expect(controller.error, isNull);
      expect(controller.usable, isTrue);
    }

    Future<void> capture(String name) async {
      await ready();
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'evidence/walkable-path/app-$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    void focus(double x, double y, double scale) {
      camera.value = Matrix4.identity()
        ..translateByDouble(206 - x * scale + .37, 500 - y * scale + .29, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1);
    }

    await capture('01-initial');
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('+1 lépés'));
      await tester.pump();
    }
    await capture('02-plus5');
    final region5 = controller.scene!.regions.singleWhere(
      (r) => r.route == 'kilato--kertmozi' && r.index == 5,
    );
    final targetPoint = Offset(
      region5.polygon.fold(0.0, (v, p) => v + p.x) / region5.polygon.length,
      region5.polygon.fold(0.0, (v, p) => v + p.y) / region5.polygon.length,
    );
    await tester.tapAt(MatrixUtils.transformPoint(camera.value, targetPoint));
    await tester.pump();
    expect(controller.moving, isTrue);
    expect(controller.lastPrice, 5);
    final snapshot = controller.counters();
    await tester.pump(const Duration(milliseconds: 450));
    expect(controller.moving, isTrue);
    expect(controller.counters()['decode'], snapshot['decode']);
    expect(
      controller.counters()['overlay_compute'],
      snapshot['overlay_compute'],
    );
    expect(controller.counters()['page_build'], snapshot['page_build']);
    expect(controller.counters()['static_paint'], snapshot['static_paint']);
    await capture('03-midwalk');
    await tester.pump(const Duration(milliseconds: 550));
    expect(controller.moving, isFalse);
    expect(controller.balance, 0);
    await capture('04-exact-end');
    controller.addStep();
    expect(
      controller.select(
        controller.scene!.regions
            .singleWhere((r) => r.route == 'kilato--kertmozi' && r.index == 6)
            .id,
      ),
      isTrue,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    controller.addStep();
    controller.addStep();
    focus(controller.pose.value.point.x, controller.pose.value.point.y, 1.8);
    await capture('05-kertmozi-fork');
    for (var i = 0; i < 14; i++) {
      controller.addStep();
    }
    expect(
      controller.select(
        controller.scene!.regions
            .singleWhere(
              (r) => r.route == 'holdsteg--viharkertesz' && r.index == 2,
            )
            .id,
      ),
      isTrue,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    focus(controller.pose.value.point.x, controller.pose.value.point.y, 2.4);
    await capture('06-bridge12');
    for (var i = 0; i < 100; i++) {
      controller.addStep();
    }
    expect(
      controller.select(
        controller.scene!.regions
            .singleWhere(
              (r) => r.route == 'kockavolgy--vampirkastely' && r.index == 13,
            )
            .id,
      ),
      isTrue,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 40));
    focus(controller.pose.value.point.x, controller.pose.value.point.y, 2.1);
    await capture('07-castle');
    focus(650, 700, .73);
    await capture('08-wide-fractional');
    focus(650, 700, 1.37);
    await capture('09-close-fractional');
    expect(tester.takeException(), isNull);
    await tester.runAsync(
      () => File('evidence/walkable-path/app-counters.json').writeAsString(
        '${controller.counters()}\nfirstUsableMs=${controller.diagnostics.firstUsableMs}\nSoftware widget harness; not physical Android timing.\n',
      ),
    );
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
