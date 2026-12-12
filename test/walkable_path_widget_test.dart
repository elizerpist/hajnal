import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/raster_image.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/walkable_path/application/walk_assets.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';
import 'package:hajnal/features/walkable_path/application/walk_view_data.dart';
import 'package:hajnal/features/walkable_path/domain/walk_network.dart';
import 'package:hajnal/features/walkable_path/presentation/walk_page.dart';

void main() {
  testWidgets(
    '320px/150% HUD, invalid taps, intermediate curve and exact arrival',
    (tester) async {
      final controller = await _open(
        tester,
        textScale: 1.5,
        size: const Size(320, 640),
      );
      expect(find.text('Ösvény · 0 lépés'), findsOneWidget);
      expect(find.text('+1 lépés'), findsOneWidget);
      expect(find.byTooltip('Nagyítás'), findsOneWidget);
      expect(find.byTooltip('Kicsinyítés'), findsOneWidget);
      final first = _region(controller, 1);
      await _focus(tester, first);
      await tester.tapAt(_screen(tester, _center(first)));
      await tester.pump();
      expect(controller.moving, isFalse);
      await _credit(tester, 1);
      final water = _center(first) + const Offset(0, 100);
      await tester.tapAt(_screen(tester, water));
      await tester.pump();
      expect(controller.balance, 1);
      expect(controller.moving, isFalse);
      final forbidden = _region(controller, 6);
      await _focus(tester, forbidden);
      await tester.tapAt(_screen(tester, _center(forbidden)));
      await tester.pump();
      expect(controller.balance, 1);
      expect(controller.moving, isFalse);

      await _focus(tester, first);
      await tester.tapAt(_screen(tester, _center(first)));
      await tester.pump();
      expect(controller.moving, isTrue);
      expect(controller.balance, 0);
      await tester.pump(const Duration(milliseconds: 100));
      final segment = _network.segments[first.id]!;
      final midway = segment.pointAt(.5);
      _expectPoint(controller.pose.value.point, midway);
      expect(controller.moving, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.moving, isFalse);
      _expectPoint(controller.pose.value.point, segment.samples.last);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('diagnostic controls remain scrollable at 320px and 150% text', (
    tester,
  ) async {
    final controller = await _open(
      tester,
      textScale: 1.5,
      size: const Size(320, 640),
    );
    await tester.tap(find.byTooltip('Ösvény diagnosztika'));
    await tester.pumpAndSettle();
    final dropdown = find.byWidgetPredicate((w) => w is DropdownButton<String>);
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    final longest = find.text('új terület / cache-miss').last;
    await tester.ensureVisible(longest);
    await tester.tap(longest);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Mérés indítása'));
    await tester.tap(find.text('Mérés indítása'));
    await tester.pumpAndSettle();
    expect(controller.diagnostics.running, isTrue);
    controller.diagnostics.stop();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'inactive exact road blocks low-zoom reach-through at shared edge',
    (tester) async {
      final controller = await _open(tester);
      await _credit(tester, 1);
      final second = _region(controller, 2);
      final segment = _network.segments[second.id]!;
      final inside = segment.pointAt(.06);
      await _focus(tester, second);
      expect(controller.tap(inside.x, inside.y, .34), isFalse);
      expect(controller.balance, 1);
      expect(controller.moving, isFalse);
      final first = _network.segments[_region(controller, 1).id]!;
      final a = first.samples[7], b = first.samples[9];
      final length = a.distanceTo(b);
      final center = first.pointAt(.5);
      // Road half-width is 5.7 world units: this is outside but within 3 screen px.
      expect(
        controller.tap(
          center.x - (b.y - a.y) / length * 8,
          center.y + (b.x - a.x) / length * 8,
          .34,
        ),
        isTrue,
      );
      expect(controller.balance, 0);
    },
  );

  testWidgets('pan bounds retain the map at maximum zoom without spending', (
    tester,
  ) async {
    final controller = await _open(tester);
    final camera = _camera(tester);
    final before = controller.pose.value.point;
    camera.value = Matrix4.identity()..scaleByDouble(4, 4, 1, 1);
    for (final offset in [
      const Offset(100000, 100000),
      const Offset(-100000, -100000),
    ]) {
      await tester.dragFrom(const Offset(206, 500), offset);
      await tester.pump(const Duration(milliseconds: 20));
      final center = camera.toScene(const Offset(206, 446));
      expect(center.dx, inInclusiveRange(0, controller.scene!.width));
      expect(center.dy, inInclusiveRange(0, controller.scene!.height));
      expect(controller.balance, 0);
      expect(controller.pose.value.point, before);
    }
    expect(tester.takeException(), isNull);
  });

  for (final operation in ['drag', 'pinch', 'walk', 'drag+walk']) {
    testWidgets(
      'warm $operation keeps cached terrain and graph preparation unchanged',
      (tester) async {
        final controller = await _open(tester);
        await _focus(tester, _region(controller, 1));
        await _ready(tester, controller);
        await _credit(tester, 5);
        if (operation.contains('walk')) {
          expect(controller.select(_region(controller, 5).id), isTrue);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
        }
        final before = controller.counters();
        if (operation.contains('drag')) {
          await tester.dragFrom(const Offset(206, 535), const Offset(22, 0));
        } else if (operation == 'pinch') {
          final a = await tester.startGesture(
            const Offset(186, 535),
            pointer: 6,
          );
          final b = await tester.startGesture(
            const Offset(226, 535),
            pointer: 7,
          );
          await a.moveBy(const Offset(-10, 0));
          await b.moveBy(const Offset(10, 0));
          await tester.pump(const Duration(milliseconds: 20));
          await a.up();
          await b.up();
        }
        await tester.pump(const Duration(milliseconds: 50));
        final after = controller.counters();
        for (final key in [
          'svg_parse',
          'static_creation',
          'decode',
          'cache_miss',
          'overlay_compute',
          'page_build',
        ]) {
          expect(after[key], before[key], reason: '$operation/$key');
        }
        debugPrint(
          'WARM $operation: ${{for (final key in before.keys) key: after[key]! - before[key]!}}',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('drag beginning on an active piece pans without spending', (
    tester,
  ) async {
    final controller = await _open(tester);
    await _credit(tester, 5);
    final first = _region(controller, 1);
    await _focus(tester, first);
    final before = _camera(tester).value.clone();
    await tester.dragFrom(
      _screen(tester, _center(first)),
      const Offset(65, 24),
    );
    await tester.pump(const Duration(milliseconds: 30));
    expect(_camera(tester).value, isNot(before));
    expect(controller.balance, 5);
    expect(controller.moving, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pinch, second finger up, remaining finger up never becomes a tap',
    (tester) async {
      final controller = await _open(tester);
      await _credit(tester, 5);
      final first = _region(controller, 1);
      await _focus(tester, first);
      final center = _screen(tester, _center(first));
      final scale = _camera(tester).value.getMaxScaleOnAxis();
      final one = await tester.startGesture(
        center - const Offset(20, 0),
        pointer: 1,
      );
      final two = await tester.startGesture(
        center + const Offset(20, 0),
        pointer: 2,
      );
      await tester.pump();
      await one.moveBy(const Offset(-25, 0));
      await two.moveBy(const Offset(25, 0));
      await tester.pump(const Duration(milliseconds: 20));
      expect(_camera(tester).value.getMaxScaleOnAxis(), greaterThan(scale));
      await two.up();
      await tester.pump();
      await one.moveTo(_screen(tester, _center(first)));
      await one.up();
      await tester.pump();
      expect(controller.balance, 5);
      expect(controller.moving, isFalse);
      await _focus(tester, first);
      final stablePoint = _screen(tester, _center(first));
      final stableOne = await tester.startGesture(stablePoint, pointer: 3);
      final stableTwo = await tester.startGesture(
        stablePoint + const Offset(30, 0),
        pointer: 4,
      );
      await stableTwo.up();
      await stableOne.up();
      await tester.pump();
      expect(controller.balance, 5);
      expect(controller.moving, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stationary ticks spare HUD, camera stays live, second tap ignored, +1 works',
    (tester) async {
      final controller = await _open(tester);
      await _credit(tester, 6);
      final target = _region(controller, 5);
      await _focus(tester, target);
      await tester.tapAt(_screen(tester, _center(target)));
      await tester.pump();
      expect(controller.lastPrice, 5);
      expect(controller.balance, 1);
      await tester.pump(const Duration(milliseconds: 50));
      final builds = controller.pageBuilds;
      final overlays = controller.overlayComputations;
      final decodes = controller.cache.decodes;
      final actors = controller.actorPaints;
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.pageBuilds, builds);
      expect(controller.overlayComputations, overlays);
      expect(controller.cache.decodes, decodes);
      expect(controller.actorPaints, greaterThan(actors));
      await _credit(tester, 1);
      expect(controller.balance, 2);
      expect(controller.overlayComputations, overlays);
      final cameraBefore = _camera(tester).value.clone();
      await tester.dragFrom(const Offset(250, 500), const Offset(-35, 18));
      await tester.pump(const Duration(milliseconds: 30));
      expect(_camera(tester).value, isNot(cameraBefore));
      expect(controller.moving, isTrue);
      await tester.tapAt(_screen(tester, _center(target)));
      await tester.pump();
      expect(controller.balance, 2);
      expect(controller.lastPrice, 5);
      await tester.pump(const Duration(seconds: 2));
      expect(controller.moving, isFalse);
      _expectPoint(
        controller.pose.value.point,
        _network.segments[target.id]!.samples.last,
      );
      expect(controller.balance, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'zoom button and pan share the transformed polygon hit location',
    (tester) async {
      final controller = await _open(tester);
      await _credit(tester, 1);
      final first = _region(controller, 1);
      await _focus(tester, first);
      final scale = _camera(tester).value.getMaxScaleOnAxis();
      await tester.tap(find.byTooltip('Nagyítás'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_camera(tester).value.getMaxScaleOnAxis(), greaterThan(scale));
      await tester.dragFrom(const Offset(260, 530), const Offset(-35, 20));
      await tester.pump();
      final location = _screen(tester, _center(first));
      expect(location.dx, inInclusiveRange(0, 412));
      expect(location.dy, inInclusiveRange(180, 892));
      await tester.tapAt(location);
      await tester.pump();
      expect(controller.moving, isTrue);
      expect(controller.balance, 0);
      expect(controller.lastPrice, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'background pauses movement and resume continues without a jump',
    (tester) async {
      final controller = await _open(tester);
      await _credit(tester, 5);
      final target = _region(controller, 5);
      await _focus(tester, target);
      await tester.tapAt(_screen(tester, _center(target)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final before = controller.pose.value.point;
      final elapsed = controller.movementElapsed;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 5));
      expect(controller.pose.value.point, before);
      expect(controller.movementElapsed, elapsed);
      expect(controller.moving, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(controller.pose.value.point, before);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        controller.movementElapsed,
        elapsed + const Duration(milliseconds: 100),
      );
      expect(controller.moving, isTrue);
      expect(controller.pose.value.point, isNot(before));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reduced motion keeps the curved route and arrival without bob', (
    tester,
  ) async {
    final controller = await _open(tester, reducedMotion: true);
    await _credit(tester, 1);
    final first = _region(controller, 1);
    await _focus(tester, first);
    await tester.tapAt(_screen(tester, _center(first)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(controller.pose.value.bob, 0);
    _expectPoint(
      controller.pose.value.point,
      _network.segments[first.id]!.pointAt(.25),
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(controller.moving, isFalse);
    _expectPoint(
      controller.pose.value.point,
      _network.segments[first.id]!.samples.last,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pop mid-walk disposes once and re-entry starts a fresh session',
    (tester) async {
      _size(tester);
      final controllers = <_TrackedController>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    final controller = _TrackedController();
                    controllers.add(controller);
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => WalkPage(controller: controller),
                      ),
                    );
                    controller.dispose();
                  },
                  child: const Text('Ösvény teszt'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ösvény teszt'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _ready(tester, controllers.single);
      final old = controllers.single;
      await _credit(tester, 5);
      final target = _region(old, 5);
      await _focus(tester, target);
      await tester.tapAt(_screen(tester, _center(target)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(old.moving, isTrue);
      final abandonedPose = old.pose.value.point;
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(old.disposals, 1);
      await tester.pump(const Duration(seconds: 2));
      expect(old.pose.value.point, abandonedPose);
      expect(old.select(target.id), isFalse);
      await tester.tap(find.text('Ösvény teszt'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final fresh = controllers.last;
      await _ready(tester, fresh);
      expect(controllers.length, 2);
      expect(fresh.balance, 0);
      expect(fresh.moving, isFalse);
      _expectPoint(fresh.pose.value.point, _network.nodes['kilato']!);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(fresh.disposals, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

final _json =
    jsonDecode(File('assets/walkable_path/network.json').readAsStringSync())
        as Map<String, dynamic>;
final _network = WalkNetwork.fromJson(_json);

class _Assets implements WalkAssets {
  @override
  Future<Map<String, dynamic>> loadNetwork() async => _json;

  @override
  Future<RasterImage> loadImage(String asset) async {
    final recorder = ui.PictureRecorder();
    Canvas(
      recorder,
    ).drawRect(const Rect.fromLTWH(0, 0, 2, 2), Paint()..color = Colors.indigo);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(2, 2);
    picture.dispose();
    return RasterImage(image);
  }
}

class _TrackedController extends WalkController {
  _TrackedController() : super(_Assets());
  int disposals = 0;
  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

void _size(WidgetTester tester, [Size size = const Size(412, 892)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<WalkController> _open(
  WidgetTester tester, {
  double textScale = 1,
  bool reducedMotion = false,
  Size size = const Size(412, 892),
}) async {
  _size(tester, size);
  final controller = WalkController(_Assets());
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: hajnalTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reducedMotion,
        ),
        child: child!,
      ),
      home: WalkPage(controller: controller),
    ),
  );
  await _ready(tester, controller);
  return controller;
}

Future<void> _ready(WidgetTester tester, WalkController controller) async {
  await tester.pump();
  await tester.pump();
  expect(controller.error, isNull);
  expect(controller.scene, isNotNull);
  final camera = _camera(tester);
  final a = camera.toScene(Offset.zero);
  final b = camera.toScene(
    tester.getSize(find.byKey(const Key('walk-map'))).bottomRight(Offset.zero),
  );
  await tester.runAsync(
    () => controller.viewport((
      x: a.dx,
      y: a.dy,
      width: b.dx - a.dx,
      height: b.dy - a.dy,
    )),
  );
  await tester.pump();
  expect(controller.error, isNull);
  expect(controller.usable, isTrue);
}

Future<void> _credit(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.tap(find.text('+1 lépés'));
    await tester.pump();
  }
}

TransformationController _camera(WidgetTester tester) => tester
    .widget<InteractiveViewer>(find.byType(InteractiveViewer))
    .transformationController!;

WalkRegion _region(WalkController controller, int index) => controller
    .scene!
    .regions
    .singleWhere((r) => r.route == 'kilato--kertmozi' && r.index == index);

Offset _center(WalkRegion region) => Offset(
  region.polygon.fold(0.0, (v, p) => v + p.x) / region.polygon.length,
  region.polygon.fold(0.0, (v, p) => v + p.y) / region.polygon.length,
);

Offset _screen(WidgetTester tester, Offset world) =>
    tester.getTopLeft(find.byKey(const Key('walk-map'))) +
    MatrixUtils.transformPoint(_camera(tester).value, world);

Future<void> _focus(WidgetTester tester, WalkRegion region) async {
  final point = _center(region);
  final size = tester.getSize(find.byKey(const Key('walk-map')));
  _camera(tester).value = Matrix4.identity()
    ..translateByDouble(
      size.width / 2 - point.dx,
      size.height * .6 - point.dy,
      0,
      1,
    );
  await tester.pump();
}

void _expectPoint(WalkPoint actual, PathPoint expected) {
  expect(actual.x, closeTo(expected.x, 1e-6));
  expect(actual.y, closeTo(expected.y, 1e-6));
}
