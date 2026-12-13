import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';
import 'package:hajnal/features/walkable_path/application/walk_view_data.dart';
import 'package:hajnal/features/walkable_path/domain/walk_network.dart';
import 'package:hajnal/features/walkable_path/domain/walk_projection.dart';
import 'package:hajnal/features/walkable_path/presentation/walk_page.dart';
import 'helpers/walk_hybrid_test_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Roboto',
    )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final (size, textScale) in [
    (const Size(412, 892), 1.0),
    (const Size(320, 640), 1.5),
  ]) {
    testWidgets('map menu is accessible at $size / $textScale text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        final assets = HybridTestAssets();
        final controller = await _open(
          tester,
          size: size,
          textScale: textScale,
          assets: assets,
        );
        final selector = find.byKey(const Key('walk-map-selector'));
        expect(
          find.bySemanticsLabel(RegExp('Térkép kiválasztása, Klasszikus')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: selector,
            matching: find.byIcon(Icons.expand_more),
          ),
          findsOneWidget,
        );
        final camera = _camera(tester).value.clone();
        final loads = assets.imageLoads.length;
        final jsonLoads = List.of(assets.jsonLoads);
        await tester.tap(selector);
        await _settle(tester);
        expect(_camera(tester).value.storage, orderedEquals(camera.storage));
        expect(assets.imageLoads.length, loads);
        expect(assets.jsonLoads, jsonLoads);
        expect(
          find.descendant(
            of: selector,
            matching: find.byIcon(Icons.expand_less),
          ),
          findsOneWidget,
        );
        for (final (id, name) in [
          ('alkony36', 'Klasszikus'),
          ('alkony37', 'Hegyvidék'),
        ]) {
          final choice = find.byKey(Key('walk-map-choice-$id'));
          expect(
            find.descendant(of: choice, matching: find.text(name)),
            findsOneWidget,
          );
          final preview = find.descendant(
            of: choice,
            matching: find.byType(RawImage),
          );
          expect(tester.widget<RawImage>(preview).image, isNotNull);
          expect(tester.getSize(preview), const Size(40, 40));
        }
        expect(
          tester
              .getTopLeft(find.byKey(const Key('walk-map-choice-alkony36')))
              .dy,
          lessThan(
            tester
                .getTopLeft(find.byKey(const Key('walk-map-choice-alkony37')))
                .dy,
          ),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('walk-map-choice-alkony36')),
            matching: find.byIcon(Icons.check),
          ),
          findsOneWidget,
        );
        final selected = find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.selected == true,
        );
        expect(
          find.ancestor(
            of: find.byKey(const Key('walk-map-choice-alkony36')),
            matching: selected,
          ),
          findsOneWidget,
        );
        expect(
          find.ancestor(
            of: find.byKey(const Key('walk-map-choice-alkony37')),
            matching: selected,
          ),
          findsNothing,
        );
        await tester.tap(find.byKey(const Key('walk-map-choice-alkony36')));
        await _settle(tester);
        expect(find.byKey(const Key('walk-map-choice-alkony37')), findsNothing);
        expect(controller.balance, 0);
        expect(_camera(tester).value.storage, orderedEquals(camera.storage));

        await tester.tap(selector);
        await _settle(tester);
        await tester.tap(find.byKey(const Key('walk-map-choice-alkony37')));
        await _ready(tester, controller);
        await _settle(tester);
        expect(controller.mapKey, 'alkony37');
        expect(controller.balance, 0);
        expect(
          find.bySemanticsLabel(RegExp('Térkép kiválasztása, Hegyvidék')),
          findsOneWidget,
        );
        await tester.tap(selector);
        await _settle(tester);
        expect(
          find.ancestor(
            of: find.byKey(const Key('walk-map-choice-alkony37')),
            matching: selected,
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('walk-map-choice-alkony37')));
        await _settle(tester);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('metrics before target commit invalidate its prepared viewport', (
    tester,
  ) async {
    final controller = await _open(tester);
    expect(
      await tester.runAsync(() async {
        await controller.switchMap('alkony37');
        return true;
      }),
      isTrue,
    );
    expect(controller.mapKey, 'alkony36');
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(640, 1280);
    await tester.pump();
    expect(controller.mapKey, 'alkony36');
    expect(controller.tiles.complete, isTrue);
    await _ready(tester, controller);
    expect(controller.mapKey, 'alkony37');
    expect(controller.currentView!.width, 320);
    expect(controller.currentView!.height, 640);
    expect(controller.currentView!.dpr, 2);
    expect(
      controller.tiles.density,
      greaterThanOrEqualTo(controller.currentView!.scale * 2),
    );
    expect(
      controller.pose.value.point.x,
      closeTo(_projection.nodes['kilato']!.x + 10, 1e-6),
    );
    expect(
      controller.pose.value.point.y,
      closeTo(_projection.nodes['kilato']!.y, 1e-6),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '412px HUD keeps selector, credit and both zoom controls in its second row',
    (tester) async {
      await _open(tester);
      final controls = [
        find.byKey(const Key('walk-map-selector')),
        find.widgetWithText(FilledButton, '+1 lépés'),
        find.byTooltip('Kicsinyítés'),
        find.byTooltip('Nagyítás'),
      ];
      final centers = controls.map(tester.getCenter).toList();
      for (var index = 0; index < controls.length; index++) {
        expect(centers[index].dy, closeTo(centers.first.dy, 1));
        expect(
          tester.getSize(controls[index]).height,
          greaterThanOrEqualTo(48),
        );
        expect(tester.getSize(controls[index]).width, greaterThanOrEqualTo(48));
        expect(tester.getRect(controls[index]).left, greaterThanOrEqualTo(8));
        expect(tester.getRect(controls[index]).right, lessThanOrEqualTo(404));
        if (index > 0) {
          expect(centers[index].dx, greaterThan(centers[index - 1].dx));
        }
      }
      expect(
        tester.getCenter(find.byType(BackButton)).dy,
        lessThan(centers.first.dy - 24),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'outside active-road tap and Back close menu without spending or leaving page',
    (tester) async {
      final controller = await _open(tester);
      await _credit(tester, 5);
      final first = _region(controller, 1);
      await _focus(tester, first);
      final selector = find.byKey(const Key('walk-map-selector'));
      final before = _camera(tester).value.clone();
      await tester.tap(selector);
      await _settle(tester);
      await tester.tapAt(_screen(tester, _center(first)));
      await _settle(tester);
      expect(find.byKey(const Key('walk-map-choice-alkony36')), findsNothing);
      expect(controller.balance, 5);
      expect(controller.moving, isFalse);
      expect(_camera(tester).value.storage, orderedEquals(before.storage));
      await tester.tap(selector);
      await _settle(tester);
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(find.byKey(const Key('walk-map-choice-alkony37')), findsNothing);
      expect(find.byType(WalkPage), findsOneWidget);
      expect(controller.balance, 5);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'selector supports keyboard focus, activation and Escape dismissal',
    (tester) async {
      final controller = await _open(tester);
      final selector = find.byKey(const Key('walk-map-selector'));
      final label = find.descendant(
        of: selector,
        matching: find.text('Klasszikus'),
      );
      final focus = Focus.of(tester.element(label));
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _settle(tester);
      expect(find.byKey(const Key('walk-map-choice-alkony37')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _settle(tester);
      expect(find.byKey(const Key('walk-map-choice-alkony37')), findsNothing);
      expect(focus.hasFocus, isTrue);
      expect(controller.balance, 0);
      expect(tester.takeException(), isNull);
    },
  );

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
      final segment = _projection.segments[first.id]!;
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
    await _settle(tester);
    final dropdown = find.byWidgetPredicate((w) => w is DropdownButton<String>);
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await _settle(tester);
    final longest = find.text('meleg húzás+séta').last;
    await tester.ensureVisible(longest);
    await tester.tap(longest);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Mérés indítása'));
    await tester.tap(find.text('Mérés indítása'));
    await _settle(tester);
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
      final segment = _projection.segments[second.id]!;
      final inside = segment.pointAt(.06);
      await _focus(tester, second);
      expect(controller.tap(inside.x, inside.y, .34), isFalse);
      expect(controller.balance, 1);
      expect(controller.moving, isFalse);
      final first = _projection.segments[_region(controller, 1).id]!;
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
    testWidgets('warm $operation reuses hybrid resources and graph preparation', (
      tester,
    ) async {
      final controller = await _open(tester);
      await _focus(tester, _region(controller, 1));
      await _ready(tester, controller);
      // Prepare the same pinch range before measuring the already-cached path.
      final point = _center(_region(controller, 1));
      final size = tester.getSize(find.byKey(const Key('walk-map')));
      _camera(tester).value = Matrix4.identity()
        ..translateByDouble(
          size.width / 2 - point.dx * 1.6,
          size.height * .6 - point.dy * 1.6,
          0,
          1,
        )
        ..scaleByDouble(1.6, 1.6, 1, 1);
      await _ready(tester, controller);
      await _focus(tester, _region(controller, 1));
      await _ready(tester, controller);
      await _credit(tester, 5);
      if (operation.contains('walk')) {
        expect(controller.select(_region(controller, 5).id), isTrue);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }
      final before = controller.counters();
      final pose = controller.pose.value.point;
      final camera = _camera(tester).value.clone();
      if (operation.contains('drag')) {
        await tester.dragFrom(const Offset(206, 535), const Offset(22, 0));
      } else if (operation == 'pinch') {
        final a = await tester.startGesture(const Offset(186, 535), pointer: 6);
        final b = await tester.startGesture(const Offset(226, 535), pointer: 7);
        await a.moveBy(const Offset(-10, 0));
        await b.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 20));
        await a.up();
        await b.up();
      }
      await tester.pump(const Duration(milliseconds: 50));
      final after = controller.counters();
      for (final key in [
        'vector_load_request',
        'vector_prepare',
        'decode',
        'cache_miss',
        'static_creation',
        'overlay_compute',
        'page_build',
      ]) {
        expect(after[key], before[key], reason: '$operation/$key');
      }
      if (operation.contains('walk')) {
        expect(controller.pose.value.point, isNot(pose));
        expect(after['movement_tick'], greaterThan(before['movement_tick']!));
      }
      if (operation == 'drag+walk') {
        expect(
          after['camera_during_movement'],
          greaterThan(before['camera_during_movement']!),
        );
      }
      if (operation == 'walk') {
        expect(_camera(tester).value.storage, orderedEquals(camera.storage));
        for (final key in [
          'base_paint',
          'decoration_paint',
          'road_paint',
          'overlay_paint',
          'foreground_paint',
        ]) {
          expect(before, contains(key));
          expect(after[key], before[key], reason: 'stationary walk/$key');
        }
        expect(
          after['static_paint'],
          after['base_paint']! +
              after['decoration_paint']! +
              after['foreground_paint']!,
        );
      } else {
        expect(_camera(tester).value, isNot(camera));
        expect(after['camera_event'], greaterThan(before['camera_event']!));
      }
      debugPrint(
        'WARM $operation: ${{for (final key in before.keys) key: after[key]! - before[key]!}}',
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'subunit camera keeps XYZ, viewport, pinch and switch consistent',
    (tester) async {
      final controller = await _open(tester);
      final camera = _camera(tester);
      Future<void> check(double expected) async {
        await settleWalkPage(tester, controller);
        final matrix = camera.value;
        expect(matrix.storage[0], closeTo(expected, 1e-8));
        expect(matrix.storage[5], closeTo(expected, 1e-8));
        expect(matrix.storage[10], closeTo(expected, 1e-8));
        expect(controller.currentView!.scale, closeTo(expected, 1e-8));
        final viewport = tester.getSize(find.byKey(const Key('walk-map')));
        final actual = Rect.fromPoints(
          camera.toScene(Offset.zero),
          camera.toScene(viewport.bottomRight(Offset.zero)),
        );
        final visible = controller.currentView!.visible;
        for (final (given, expected) in [
          (visible.left, actual.left),
          (visible.top, actual.top),
          (visible.width, actual.width),
          (visible.height, actual.height),
        ]) {
          expect(given, closeTo(expected, 1e-8));
        }
        expect(controller.tiles.complete, isTrue);
        expect(tester.takeException(), isNull);
      }

      var zoom = camera.value.storage[0];
      final minimum = controller.currentView!.minimum(
        controller.scene!.width,
        controller.scene!.height,
      );
      for (var i = 0; i < 8; i++) {
        await tester.tap(find.byIcon(Icons.remove));
        await tester.pumpAndSettle();
        zoom = (zoom / 1.3).clamp(minimum, 4.0);
        await check(zoom);
      }
      expect(zoom, lessThan(1));
      await tester.tap(find.byIcon(Icons.add).last);
      await tester.pumpAndSettle();
      zoom *= 1.3;
      await check(zoom);
      final a = await tester.startGesture(const Offset(140, 540), pointer: 1);
      final b = await tester.startGesture(const Offset(260, 540), pointer: 2);
      await tester.pump();
      await a.moveBy(const Offset(-24, 0));
      await b.moveBy(const Offset(24, 0));
      await tester.pump();
      expect(camera.value.storage[0], greaterThan(zoom));
      await check(camera.value.storage[0]);
      await b.up();
      await a.up();
      await tester.pumpAndSettle();
      zoom = camera.value.storage[0];
      await tester.runAsync(() => controller.switchMap('alkony37'));
      await tester.pump();
      await check(zoom);
      await tester.runAsync(() => controller.switchMap('alkony36'));
      await tester.pump();
      await check(zoom);
      expect(controller.balance, 0);
      expect(controller.moving, isFalse);
    },
  );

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
      final preparations = controller.vectorPreparations;
      final actors = controller.actorPaints;
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.pageBuilds, builds);
      expect(controller.overlayComputations, overlays);
      expect(controller.vectorPreparations, preparations);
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
        _projection.segments[target.id]!.samples.last,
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
      _projection.segments[first.id]!.pointAt(.25),
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(controller.moving, isFalse);
    _expectPoint(
      controller.pose.value.point,
      _projection.segments[first.id]!.samples.last,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('pop mid-walk disposes once and re-entry starts a fresh session', (
    tester,
  ) async {
    _size(tester);
    final controllers = <_TrackedController>[];
    final routes = <MaterialPageRoute<void>>[];
    late Zone ioZone;
    await tester.runAsync(() async {
      ioZone = Zone.current;
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  final controller = ioZone.run(
                    () => _TrackedController(ioZone: ioZone),
                  );
                  controllers.add(controller);
                  final route = MaterialPageRoute<void>(
                    builder: (_) => WalkPage(controller: controller),
                  );
                  routes.add(route);
                  await Navigator.of(context).push(route);
                  debugPrint('WALK ROUTE popped');
                  await route.completed;
                  debugPrint('WALK ROUTE completed');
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
    final reverseDuration = routes.single.reverseTransitionDuration;
    debugPrint('WALK ROUTE reverse transition: $reverseDuration');
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    expect(old.disposals, 0);
    expect(
      (old.assets as HybridTestAssets).images.every(
        (image) => image.disposals == 0,
      ),
      isTrue,
    );
    await tester.pump(reverseDuration);
    await tester.pump();
    debugPrint(
      'WALK ROUTE after reverse: ${routes.single.animation?.status}/${routes.single.animation?.value}, active=${routes.single.isActive}',
    );
    expect(old.pose.value.point, abandonedPose);
    await _settle(tester);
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
    _expectPoint(fresh.pose.value.point, _projection.nodes['kilato']!);
    expect(tester.takeException(), isNull);
    final freshReverseDuration = routes.last.reverseTransitionDuration;
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(freshReverseDuration);
    await tester.pump();
    await _settle(tester);
    expect(fresh.disposals, 1);
    await tester.pumpWidget(const SizedBox());
  });
}

final _json =
    jsonDecode(File('assets/walkable_path/network.json').readAsStringSync())
        as Map<String, dynamic>;
final _network = WalkNetwork.fromJson(
  jsonDecode(File('assets/walkable_hybrid/graph.json').readAsStringSync())
      as Map<String, dynamic>,
);
final _projection = WalkProjection.fromJson(_json, network: _network);

class _TrackedController extends AsyncWalkTestController {
  _TrackedController({HybridTestAssets? assets, required Zone ioZone})
    : super(assets ?? HybridTestAssets(), ioZone);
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

Future<_TrackedController> _open(
  WidgetTester tester, {
  double textScale = 1,
  bool reducedMotion = false,
  Size size = const Size(412, 892),
  HybridTestAssets? assets,
}) async {
  _size(tester, size);
  late _TrackedController controller;
  await tester.runAsync(() async {
    controller = _TrackedController(assets: assets, ioZone: Zone.current);
  });
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
  // Flush binding work before the first scene-preparation turn.
  await tester.pump();
  await prepareWalk(tester, controller);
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

Future<void> _ready(WidgetTester tester, WalkController controller) =>
    settleWalkPage(tester, controller);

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

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 3),
  );
}
