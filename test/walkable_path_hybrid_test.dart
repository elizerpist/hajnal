import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/walkable_path/application/walk_catalog.dart';
import 'package:hajnal/features/walkable_path/application/walk_controller.dart';
import 'package:hajnal/features/walkable_path/application/walk_view_data.dart';
import 'package:hajnal/features/walkable_path/domain/walk_network.dart';
import 'package:hajnal/features/walkable_path/domain/walk_projection.dart';

import 'helpers/walk_hybrid_test_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('catalog rejects missing cells instead of treating them as empty', () {
    final json = fakeCatalog();
    final levels = json['maps'][0]['layers'][0]['levels'] as List;
    levels.first['tiles'] = [];
    expect(() => WalkCatalog.fromJson(json), throwsFormatException);
  });

  test(
    'catalog keeps two named maps and explicit empty cells at all five LODs',
    () {
      final json = fakeCatalog();
      final tile = json['maps'][0]['layers'][1]['levels'][0]['tiles'][0] as Map;
      tile['empty'] = true;
      tile.remove('asset');
      tile.remove('sha256');
      final catalog = WalkCatalog.fromJson(json);
      expect(catalog.maps.map((map) => map.id), ['alkony36', 'alkony37']);
      expect(catalog.maps.map((map) => map.name), ['Klasszikus', 'Hegyvidék']);
      expect(
        catalog.maps.first.layers.first.levels.map((level) => level.density),
        [1, 2, 4, 8, 16],
      );
      final empty = catalog.maps.first.layers[1].levels.first.tiles.single;
      expect(empty.empty, isTrue);
      expect(empty.asset, isNull);
    },
  );

  testWidgets(
    'same map preserves the moving session and every prepared resource',
    (tester) async {
      final (assets, controller) = await _ready(tester);
      _fund(controller, 3);
      expect(controller.select('step-kilato--kertmozi-03'), isTrue);
      controller.advance(const Duration(milliseconds: 100));
      final scene = controller.scene, point = controller.pose.value.point;
      final images = List.of(assets.imageLoads),
          vectors = List.of(assets.vectorLoads);
      final overlay = controller.overlayComputations;
      await tester.runAsync(() => controller.switchMap('alkony36'));
      await tester.runAsync(() => controller.preparation);
      await tester.pump();
      controller.confirmFrame();
      expect(identical(controller.scene, scene), isTrue);
      expect(controller.pose.value.point, point);
      expect(controller.movementElapsed, const Duration(milliseconds: 100));
      expect(controller.balance, 0);
      expect(controller.lastPrice, 3);
      expect(controller.canAdvance, isTrue);
      expect(controller.overlayComputations, overlay);
      expect(assets.imageLoads, images);
      expect(assets.vectorLoads, vectors);
      expect(assets.catalogLoads, 1);
    },
  );

  testWidgets(
    'fifth boundary keeps one point and switches an entire scene only at a frame',
    (tester) async {
      final (assets, controller) = await _ready(tester);
      _fund(controller, 6);
      expect(controller.select('step-kilato--kertmozi-05'), isTrue);
      controller.advance(const Duration(milliseconds: 1000));
      expect(controller.balance, 1);
      expect(controller.moving, isFalse);
      final oldPoint = controller.pose.value.point, oldScene = controller.scene;
      final oldCamera = controller.currentView, oldPrices = controller.prices;
      final computations = controller.overlayComputations;
      late WalkAssetGate gate;
      late Future<void> switching;
      await tester.runAsync(() async {
        gate = assets.gateNext('alkony37-geometry.json');
        switching = controller.switchMap('alkony37');
        await gate.requested;
      });
      expect(controller.switching, isTrue);
      expect(controller.pendingMap, 'alkony37');
      expect(controller.select('step-kilato--kertmozi-06'), isFalse);
      controller.addStep();
      expect(controller.balance, 1);
      gate.complete();
      await tester.runAsync(() => switching);
      expect(controller.mapKey, 'alkony36');
      expect(identical(controller.scene, oldScene), isTrue);
      expect(identical(controller.currentView, oldCamera), isTrue);
      expect(controller.pose.value.point, oldPoint);
      await tester.pump();
      expect(controller.mapKey, 'alkony37');
      expect(controller.scene!.id, 'alkony37');
      expect(controller.tiles.complete, isTrue);
      expect(controller.tiles.keys, isNotEmpty);
      expect(
        controller.tiles.keys.every((key) => key.contains('/alkony37/')),
        isTrue,
      );
      _expectShift(controller.pose.value.point, oldPoint);
      expect(controller.switching, isTrue);
      controller.confirmFrame();
      expect(controller.switching, isFalse);
      expect(controller.balance, 1);
      expect(controller.lastPrice, 5);
      expect(identical(controller.prices, oldPrices), isTrue);
      expect(controller.overlayComputations, computations);
      await commitWalkMap(tester, controller, 'alkony36');
      _expectPoint(controller.pose.value.point, oldPoint);
      expect(controller.prices['step-kilato--kertmozi-06'], 1);
      expect(controller.select('step-kilato--kertmozi-06'), isTrue);
      controller.advance(const Duration(milliseconds: 200));
      expect(controller.balance, 0);
      _expectNode(controller.pose.value.point, assets, 'kertmozi');
      expect(assets.catalogLoads, 1);
      expect(assets.jsonLoads.where((name) => name == 'graph.json').length, 1);
      expect(assets.vectorLoads.length, 4);
    },
  );

  testWidgets('late A to B completion cannot overwrite a newer A request', (
    tester,
  ) async {
    final (assets, controller) = await _ready(tester);
    _fund(controller, 3);
    controller.select('step-kilato--kertmozi-03');
    controller.advance(const Duration(milliseconds: 100));
    final point = controller.pose.value.point, scene = controller.scene;
    final prices = controller.prices,
        computations = controller.overlayComputations;
    late WalkAssetGate lateB;
    late Future<void> first;
    await tester.runAsync(() async {
      lateB = assets.gateNext('alkony37-geometry.json');
      first = controller.switchMap('alkony37');
      await lateB.requested;
    });
    await tester.runAsync(() => controller.switchMap('alkony36'));
    await tester.runAsync(() => controller.preparation);
    await tester.pump();
    controller.confirmFrame();
    expect(controller.switching, isFalse);
    lateB.complete();
    await tester.runAsync(() => first);
    await tester.pump();
    controller.confirmFrame();
    expect(controller.mapKey, 'alkony36');
    expect(identical(controller.scene, scene), isTrue);
    expect(controller.pose.value.point, point);
    expect(controller.movementElapsed, const Duration(milliseconds: 100));
    expect(controller.balance, 0);
    expect(controller.canAdvance, isTrue);
    expect(identical(controller.prices, prices), isTrue);
    expect(controller.overlayComputations, computations);
    expect(
      assets.imageLoads.where(
        (name) =>
            name.startsWith('alkony37-') && !name.endsWith('-preview.png'),
      ),
      isEmpty,
    );
  });

  testWidgets(
    'failed target decode keeps the old scene playable and retry reuses metadata',
    (tester) async {
      final (assets, controller) = await _ready(tester);
      _fund(controller, 5);
      controller.select('step-kilato--kertmozi-05');
      controller.advance(const Duration(milliseconds: 100));
      final scene = controller.scene, point = controller.pose.value.point;
      late WalkAssetGate gate;
      late Future<void> switching;
      await tester.runAsync(() async {
        gate = assets.gateNext('alkony37-base-1.png');
        switching = controller.switchMap('alkony37');
        await gate.requested;
      });
      controller.advance(const Duration(milliseconds: 900));
      expect(controller.movementElapsed, const Duration(milliseconds: 100));
      gate.fail(StateError('decode failed'));
      await tester.runAsync(() => switching);
      await tester.runAsync(() => controller.preparation);
      await tester.pump();
      expect(controller.switchError, isA<StateError>());
      expect(controller.error, isNull);
      expect(controller.mapKey, 'alkony36');
      expect(identical(controller.scene, scene), isTrue);
      expect(controller.pose.value.point, point);
      expect(controller.usable, isTrue);
      expect(controller.canAdvance, isTrue);
      controller.advance(const Duration(milliseconds: 150));
      final resumedPoint = controller.pose.value.point;
      final vectors = assets.vectorLoads.length;
      await tester.runAsync(controller.retryMap);
      await tester.pump();
      expect(controller.switching, isTrue);
      _expectShift(controller.pose.value.point, resumedPoint);
      controller.confirmFrame();
      expect(controller.mapKey, 'alkony37');
      expect(controller.switchError, isNull);
      expect(controller.canAdvance, isTrue);
      expect(controller.movementElapsed, const Duration(milliseconds: 150));
      expect(controller.lastPrice, 5);
      expect(controller.balance, 0);
      expect(assets.vectorLoads.length, vectors);
      expect(
        assets.jsonLoads
            .where((name) => name == 'alkony37-geometry.json')
            .length,
        1,
      );
      expect(
        assets.imageLoads.where((name) => name == 'alkony37-base-1.png').length,
        2,
      );
    },
  );

  testWidgets('background and map preparation are independent pause reasons', (
    tester,
  ) async {
    final (assets, controller) = await _ready(tester);
    _fund(controller, 5);
    controller.select('step-kilato--kertmozi-05');
    controller.advance(const Duration(milliseconds: 100));
    late WalkAssetGate gate;
    late Future<void> switching;
    await tester.runAsync(() async {
      gate = assets.gateNext('alkony37-geometry.json');
      switching = controller.switchMap('alkony37');
      await gate.requested;
    });
    controller.setBackground(true);
    controller.setBackground(false);
    expect(controller.canAdvance, isFalse);
    controller.advance(const Duration(milliseconds: 900));
    expect(controller.movementElapsed, const Duration(milliseconds: 100));
    controller.setBackground(true);
    gate.complete();
    await tester.runAsync(() => switching);
    await tester.pump();
    controller.confirmFrame();
    expect(controller.mapKey, 'alkony37');
    expect(controller.switching, isFalse);
    expect(controller.moving, isTrue);
    expect(controller.canAdvance, isFalse);
    controller.advance(const Duration(milliseconds: 900));
    expect(controller.movementElapsed, const Duration(milliseconds: 100));
    controller.setBackground(false);
    expect(controller.canAdvance, isTrue);
    controller.advance(const Duration(milliseconds: 200));
    expect(controller.movementElapsed, const Duration(milliseconds: 200));
    expect(controller.balance, 0);
  });

  testWidgets(
    'leaving during a target decode releases late resources once without publication',
    (tester) async {
      final (assets, controller) = await _ready(tester);
      _fund(controller, 1);
      controller.select('step-kilato--kertmozi-01');
      controller.advance(const Duration(milliseconds: 100));
      final point = controller.pose.value.point;
      late WalkAssetGate gate;
      var notifications = 0;
      controller.addListener(() => notifications++);
      late Future<void> switching;
      await tester.runAsync(() async {
        gate = assets.gateNext('alkony37-base-1.png');
        switching = controller.switchMap('alkony37');
        await gate.requested;
      });
      controller.dispose();
      final before = notifications;
      gate.complete();
      await tester.runAsync(() => switching);
      await tester.pump();
      expect(controller.mapKey, 'alkony36');
      expect(controller.pose.value.point, point);
      expect(notifications, before);
      expect(controller.cache.bytes, 0);
      expect(
        assets.images
            .where((image) => image.asset == 'alkony37-base-1.png')
            .length,
        1,
      );
      assets.expectDisposedOnce();
    },
  );

  testWidgets(
    'bridge 12 half-step resumes from the same phase after a delayed switch',
    (tester) async {
      final (assets, controller) = await _ready(tester);
      _moveTo(assets, controller, 'holdsteg');
      _fund(controller, 1);
      const segment = 'step-holdsteg--viharkertesz-01';
      expect(controller.select(segment), isTrue);
      controller.advance(const Duration(milliseconds: 100));
      final point = controller.pose.value.point;
      final expected = _projection(assets).segments[segment]!;
      _expectPathPoint(point, expected.pointAt(.5));
      late WalkAssetGate gate;
      late Future<void> switching;
      await tester.runAsync(() async {
        gate = assets.gateNext('alkony37-base-1.png');
        switching = controller.switchMap('alkony37');
        await gate.requested;
      });
      expect(controller.moving, isTrue);
      expect(controller.canAdvance, isFalse);
      controller.advance(const Duration(milliseconds: 200));
      expect(controller.movementElapsed, const Duration(milliseconds: 100));
      gate.complete();
      await tester.runAsync(() => switching);
      await tester.pump();
      expect(controller.canAdvance, isFalse);
      _expectShift(controller.pose.value.point, point);
      controller.confirmFrame();
      controller.advance(const Duration(milliseconds: 200));
      expect(controller.moving, isFalse);
      expect(controller.balance, 0);
      expect(controller.lastPrice, 1);
      await commitWalkMap(tester, controller, 'alkony36');
      _expectPathPoint(controller.pose.value.point, expected.samples.last);
    },
  );

  testWidgets(
    'alternate 16 reverse phases survive both switches without spending again',
    (tester) async {
      final (assets, controller) = await _ready(tester);
      _moveTo(assets, controller, 'obszervatorium');
      _fund(controller, 1);
      const segment = 'step-csillagvonat--obszervatorium--alt-16';
      expect(controller.select(segment), isTrue);
      controller.advance(const Duration(milliseconds: 50));
      final expected = _projection(assets).segments[segment]!;
      _expectPathPoint(controller.pose.value.point, expected.pointAt(.75));
      final point = controller.pose.value.point;
      await commitWalkMap(tester, controller, 'alkony37');
      expect(controller.movementElapsed, const Duration(milliseconds: 50));
      _expectShift(controller.pose.value.point, point);
      controller.advance(const Duration(milliseconds: 150));
      final later = controller.pose.value.point;
      await commitWalkMap(tester, controller, 'alkony36');
      _expectPathPoint(controller.pose.value.point, expected.pointAt(.25));
      expect(later.x, closeTo(controller.pose.value.point.x + 10, 1e-8));
      expect(controller.movementElapsed, const Duration(milliseconds: 150));
      controller.advance(const Duration(milliseconds: 50));
      expect(controller.movementElapsed, const Duration(milliseconds: 150));
      controller.advance(const Duration(milliseconds: 200));
      _expectPathPoint(controller.pose.value.point, expected.samples.first);
      expect(controller.moving, isFalse);
      expect(controller.balance, 0);
      expect(controller.lastPrice, 1);
    },
  );
}

Future<(HybridTestAssets, WalkController)> _ready(WidgetTester tester) async {
  final assets = HybridTestAssets(), controller = WalkController(assets);
  addTearDown(() {
    controller.dispose();
    assets.expectDisposedOnce();
  });
  await prepareWalk(tester, controller);
  return (assets, controller);
}

void _fund(WalkController controller, int count) {
  for (var index = 0; index < count; index++) {
    controller.addStep();
  }
}

void _moveTo(
  HybridTestAssets assets,
  WalkController controller,
  String target,
) {
  final graph = WalkNetwork.fromJson(assets.graph);
  final plans =
      graph
          .reachablePlans('kilato', 170)
          .values
          .where((plan) => plan.destination == target)
          .toList()
        ..sort((a, b) => a.cost.compareTo(b.cost));
  final plan = plans.first;
  _fund(controller, plan.cost);
  expect(controller.select(plan.legs.last.segment.id), isTrue);
  expect(controller.lastPrice, plan.cost);
  controller.advance(plan.duration);
  expect(controller.moving, isFalse);
  _expectNode(controller.pose.value.point, assets, target);
}

WalkProjection _projection(HybridTestAssets assets) => WalkProjection.fromJson(
  assets.original,
  network: WalkNetwork.fromJson(assets.graph),
);
void _expectNode(WalkPoint point, HybridTestAssets assets, String id) =>
    _expectPathPoint(point, _projection(assets).nodes[id]!);
void _expectPathPoint(WalkPoint point, PathPoint expected) =>
    _expectPoint(point, (x: expected.x, y: expected.y));
void _expectPoint(WalkPoint actual, WalkPoint expected) {
  expect(actual.x, closeTo(expected.x, 1e-8));
  expect(actual.y, closeTo(expected.y, 1e-8));
}

void _expectShift(WalkPoint actual, WalkPoint before) =>
    _expectPoint(actual, (x: before.x + 10, y: before.y));
