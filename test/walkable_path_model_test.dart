import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/walkable_path/domain/walk_network.dart';
import 'package:hajnal/features/walkable_path/domain/walk_session.dart';
import 'package:hajnal/features/walkable_path/domain/walk_projection.dart';

void main() {
  group('unit-cost undirected walking graph', () {
    test('topology loads without projected geometry', () {
      final json = _tinyNetwork();
      json.remove('width');
      json.remove('height');
      json['nodes'] = (json['nodes'] as Map).keys.toList();
      for (final row in json['segments'] as List) {
        (row as Map).remove('samples');
        row.remove('polygon');
      }
      final graph = WalkNetwork.fromJson(json);
      expect(graph.segments.length, 5);
      expect(graph.distancesFrom('kilato')['finish'], 3);
    });
    test('each selection actually crosses its final edge at minimum cost', () {
      final network = WalkNetwork.fromJson(_tinyNetwork());
      final plans = network.reachablePlans('kilato', 3);
      expect(network.distancesFrom('kilato')['finish'], 3);
      expect(plans['end']!.cost, 3);
      expect(plans['end']!.destination, 'finish');
      expect(plans['end']!.legs.map((leg) => leg.segment.id), [
        'curve',
        'straight',
        'end',
      ]);
      expect(network.reachablePlans('kilato', 2), isNot(contains('end')));
    });

    test('ties ignore input order and use stable route and segment order', () {
      final first = WalkNetwork.fromJson(_tinyNetwork());
      final shuffled = _tinyNetwork();
      shuffled['segments'] = (shuffled['segments'] as List).reversed.toList();
      shuffled['routes'] = (shuffled['routes'] as List).reversed.toList();
      final second = WalkNetwork.fromJson(shuffled);
      for (final graph in [first, second]) {
        expect(
          graph
              .reachablePlans('kilato', 3)['end']!
              .legs
              .map((leg) => leg.segment.id),
          ['curve', 'straight', 'end'],
        );
        expect(
          graph.reachablePlans('kilato', 2)['join']!.destination,
          'junction',
        );
      }
    });

    test('reverse movement has equal cost and reversed sample direction', () {
      final network = WalkNetwork.fromJson(_tinyNetwork());
      final plan = network.reachablePlans('junction', 2)['curve']!;
      expect(plan.cost, 2);
      expect(plan.destination, 'kilato');
      expect(plan.legs.map((leg) => leg.forward), [false, false]);
      expect(plan.legs.map((leg) => leg.segment.id), ['straight', 'curve']);
    });

    test('equal-cost approaches cross in a stable direction', () {
      final json = _tinyNetwork();
      ((json['routes'] as List).first as Map)['steps'] = 1;
      (json['segments'] as List).removeAt(0);
      (json['segments'] as List)[0] = {
        'id': 'straight',
        'route': '01',
        'index': 1,
        'from': 'kilato',
        'to': 'junction',
        'samples': [
          [0, 0],
          [40, 10],
        ],
        'polygon': [
          [0, 0],
          [1, 0],
          [1, 1],
        ],
      };
      final graph = WalkNetwork.fromJson(json);
      final plan = graph.reachablePlans('kilato', 2)['join']!;
      expect(plan.cost, 2);
      expect(plan.destination, 'side');
      expect(plan.legs.map((leg) => leg.segment.id), ['straight', 'join']);
      expect(plan.legs.last.forward, isFalse);
    });

    test('unmodifiable published topology and graph maps', () {
      final network = WalkNetwork.fromJson(_tinyNetwork());
      expect(() => network.nodes.clear(), throwsUnsupportedError);
      expect(() => network.vertices.clear(), throwsUnsupportedError);
      expect(() => network.segments.clear(), throwsUnsupportedError);
      expect(() => network.routes.clear(), throwsUnsupportedError);
      expect(
        () => network.reachablePlans('kilato', 1).clear(),
        throwsUnsupportedError,
      );
    });

    test('malformed exported topology fails closed', () {
      for (final corrupt in <void Function(Map<String, dynamic>)>[
        (json) => (json['segments'] as List).add(
          Map<String, dynamic>.from((json['segments'] as List).first as Map),
        ),
        (json) => (json['segments'] as List).removeLast(),
        (json) => ((json['segments'] as List).first as Map)['route'] = 'absent',
        (json) => ((json['segments'] as List).first as Map)['to'] = 'wrong',
      ]) {
        final json = _tinyNetwork();
        corrupt(json);
        expect(() => WalkNetwork.fromJson(json), throwsFormatException);
      }
    });
  });

  group('single memory session', () {
    late WalkSession session;
    late WalkProjection projection;
    setUp(() {
      final json = _tinyNetwork();
      session = WalkSession(WalkNetwork.fromJson(json));
      projection = WalkProjection.fromJson(json, network: session.network);
    });

    test('starts ready at lookout with zero and grows reachability by +1', () {
      expect(session.phase, WalkPhase.ready);
      expect(session.balance, 0);
      expect(session.vertex, 'kilato');
      expect(projection.poseAt(session.progress), const PathPoint(0, 0));
      expect(session.reachable, isEmpty);
      session.addStep();
      expect(session.balance, 1);
      expect(session.reachable.keys, containsAll(['curve', 'branch']));
      expect(session.reachable, isNot(contains('straight')));
      session.addStep();
      expect(session.reachable, contains('straight'));
    });

    test('invalid and unaffordable taps leave every state untouched', () {
      session.addStep();
      final reachable = session.reachable;
      expect(session.begin('water'), isFalse);
      expect(session.begin('straight'), isFalse);
      expect(session.balance, 1);
      expect(session.vertex, 'kilato');
      expect(session.phase, WalkPhase.ready);
      expect(identical(reachable, session.reachable), isTrue);
    });

    test('debits full price once and ignores taps while moving', () {
      for (var step = 0; step < 3; step++) {
        session.addStep();
      }
      expect(session.begin('end'), isTrue);
      expect(session.balance, 0);
      expect(session.activePlan!.cost, 3);
      expect(session.activePlan!.duration, const Duration(milliseconds: 600));
      expect(session.begin('curve'), isFalse);
      expect(session.balance, 0);
      session.advance(const Duration(milliseconds: 100));
      expect(session.begin('end'), isFalse);
      expect(session.balance, 0);
    });

    test('+1 during movement changes balance without graph recomputation', () {
      session.addStep();
      final before = session.reachable;
      session.begin('curve');
      session.addStep();
      expect(session.balance, 1);
      expect(identical(before, session.reachable), isTrue);
      expect(session.advance(const Duration(milliseconds: 200)), isTrue);
      expect(session.phase, WalkPhase.ready);
      expect(session.vertex, '01:1');
      expect(identical(before, session.reachable), isFalse);
      expect(session.reachable.keys, containsAll(['curve', 'straight']));
    });

    test('motion follows arc length, joins continuously and ends exactly', () {
      session.addStep();
      session.addStep();
      session.begin('straight');
      expect(session.advance(const Duration(milliseconds: 100)), isFalse);
      expect(projection.poseAt(session.progress), const PathPoint(10, 10));
      expect(session.vertex, 'kilato');
      session.advance(const Duration(milliseconds: 200));
      expect(projection.poseAt(session.progress), const PathPoint(30, 10));
      session.advance(const Duration(milliseconds: 201));
      expect(projection.poseAt(session.progress).x, closeTo(30.05, 1e-8));
      expect(projection.poseAt(session.progress).y, 10);
      expect(session.advance(const Duration(seconds: 9)), isTrue);
      expect(projection.poseAt(session.progress), const PathPoint(40, 10));
      expect(session.vertex, 'junction');
      expect(session.activePlan, isNull);
      expect(session.advance(const Duration(seconds: 10)), isFalse);
      expect(session.balance, 0);
    });

    test('stale elapsed values cannot rewind a moving panda', () {
      session.addStep();
      session.begin('curve');
      session.advance(const Duration(milliseconds: 150));
      final pose = projection.poseAt(session.progress);
      session.advance(const Duration(milliseconds: 50));
      expect(projection.poseAt(session.progress), pose);
    });

    test('reverse interpolation retraces the same curve', () {
      session.addStep();
      session.begin('curve');
      session.advance(const Duration(milliseconds: 200));
      session.addStep();
      session.begin('curve');
      session.advance(const Duration(milliseconds: 100));
      expect(projection.poseAt(session.progress), const PathPoint(10, 10));
      session.advance(const Duration(milliseconds: 200));
      expect(projection.poseAt(session.progress), const PathPoint(0, 0));
      expect(session.vertex, 'kilato');
    });

    test(
      'dispose cancels without ghost movement or spending; fresh entry resets',
      () {
        session.addStep();
        session.begin('curve');
        session.advance(const Duration(milliseconds: 80));
        final pose = projection.poseAt(session.progress);
        session.dispose();
        session.addStep();
        expect(session.begin('curve'), isFalse);
        expect(session.advance(const Duration(seconds: 1)), isFalse);
        expect(session.phase, WalkPhase.disposed);
        expect(projection.poseAt(session.progress), pose);
        expect(session.balance, 0);
        final fresh = WalkSession(session.network);
        expect(fresh.balance, 0);
        expect(fresh.vertex, 'kilato');
        expect(fresh.phase, WalkPhase.ready);
      },
    );
  });

  group('exported 36 Alkony network', () {
    late WalkNetwork network;
    setUpAll(() {
      network = WalkNetwork.fromJson(
        jsonDecode(File('assets/walkable_path/network.json').readAsStringSync())
            as Map<String, dynamic>,
      );
    });

    List<WalkSegment> parts(String route) => network.segments.values
        .where((segment) => segment.route == route)
        .toList();

    test('12 nodes, 17 routes, 170 segments; every node really reachable', () {
      expect(network.nodes.length, 12);
      expect(network.routes.length, 17);
      expect(network.segments.length, 170);
      final distances = network.distancesFrom('kilato');
      expect(distances.keys, containsAll(network.nodes));
      expect(network.vertices.length, 165);
      expect(distances.length, network.vertices.length);
      expect(network.reachablePlans('kilato', 170).length, 170);
      expect(parts('kilato--kertmozi').length, 6);
    });

    test('main and alternate finish costs remain 98/100, shortest walk 78', () {
      const mainRoutes = [
        'kilato--kertmozi',
        'kertmozi--holdsteg',
        'holdsteg--fenyszovo',
        'fenyszovo--viharkertesz',
        'viharkertesz--leghajokikoto',
        'leghajokikoto--hegykapu',
        'hegykapu--kockavolgy',
        'kockavolgy--vampirkastely',
        'vampirkastely--csillagvonat',
        'csillagvonat--obszervatorium--main',
      ];
      final main = mainRoutes.fold(
        0,
        (sum, id) => sum + network.routes[id]!.steps,
      );
      expect(main, 98);
      expect(
        main -
            network.routes[mainRoutes.last]!.steps +
            network.routes['csillagvonat--obszervatorium--alt']!.steps,
        100,
      );
      expect(network.distancesFrom('kilato')['obszervatorium'], 78);
    });

    test(
      'route 01 budgets 0/1/5/6 light exactly affordable complete pieces',
      () {
        final route = parts('kilato--kertmozi');
        for (final budget in [0, 1, 5, 6]) {
          final plans = network.reachablePlans('kilato', budget);
          expect(
            plans.keys.toSet(),
            route.take(budget).map((part) => part.id).toSet(),
          );
          for (var index = 0; index < budget; index++) {
            expect(plans[route[index].id]!.cost, index + 1);
          }
        }
        final session = WalkSession(network);
        for (var i = 0; i < 5; i++) {
          session.addStep();
        }
        expect(session.begin(route.last.id), isFalse);
        session.addStep();
        expect(session.begin(route.last.id), isTrue);
        expect(session.balance, 0);
        session.advance(const Duration(milliseconds: 1200));
        expect(session.vertex, 'kertmozi');
        expect(session.progress.vertex, 'kertmozi');
        final reverse = network.reachablePlans('kertmozi', 6)[route.first.id]!;
        expect(reverse.cost, 6);
        expect(reverse.destination, 'kilato');
      },
    );

    test('Kertmozi exposes reverse and both forward branches within 2', () {
      final plans = network.reachablePlans('kertmozi', 2);
      expect(plans.length, 6);
      expect(plans.values.every((plan) => plan.cost <= 2), isTrue);
      expect(plans.values.map((plan) => plan.legs.last.segment.route).toSet(), {
        'kilato--kertmozi',
        'kertmozi--holdsteg',
        'kertmozi--fenyszovo',
      });
    });

    test(
      'parallel routes 10/16 remain distinct; cheaper reverse approach wins',
      () {
        const main = 'csillagvonat--obszervatorium--main';
        const alternate = 'csillagvonat--obszervatorium--alt';
        expect(network.routes[main]!.steps, 14);
        expect(network.routes[alternate]!.steps, 16);
        expect(
          parts(main)
              .map((part) => part.id)
              .toSet()
              .intersection(parts(alternate).map((part) => part.id).toSet()),
          isEmpty,
        );
        final nearby = network.reachablePlans('csillagvonat', 1);
        expect(nearby, contains(parts(main).first.id));
        expect(nearby, contains(parts(alternate).first.id));
        final lastAlternate = network.reachablePlans(
          'csillagvonat',
          16,
        )[parts(alternate).last.id]!;
        expect(lastAlternate.cost, 15);
        expect(lastAlternate.legs.last.forward, isFalse);
        expect(lastAlternate.legs.last.segment.route, alternate);
      },
    );

    test('Holdsteg has the 4-step bridge and no added pier edge', () {
      const bridge = 'holdsteg--viharkertesz';
      expect(parts(bridge).length, 4);
      final plan = network.reachablePlans(
        'holdsteg',
        4,
      )[parts(bridge).last.id]!;
      expect(plan.cost, 4);
      expect(plan.destination, 'viharkertesz');
      expect(plan.legs.every((leg) => leg.segment.route == bridge), isTrue);
      final incident = network.segments.values.where(
        (segment) => segment.from == 'holdsteg' || segment.to == 'holdsteg',
      );
      expect(incident.map((segment) => segment.route).toSet(), {
        'kertmozi--holdsteg',
        'holdsteg--fenyszovo',
        bridge,
      });
      expect(incident.length, 3);
    });

    test(
      'all selections end by crossing the target at the BFS minimum price',
      () {
        for (final start in network.vertices) {
          final distances = network.distancesFrom(start);
          final plans = network.reachablePlans(start, 170);
          for (final segment in network.segments.values) {
            final plan = plans[segment.id]!;
            final from = distances[segment.from]!, to = distances[segment.to]!;
            expect(plan.cost, (from < to ? from : to) + 1);
            expect(plan.legs.last.segment.id, segment.id);
            var vertex = start;
            for (final leg in plan.legs) {
              expect(leg.from, vertex);
              vertex = leg.to;
            }
            expect(plan.destination, vertex);
          }
        }
      },
    );
  });
}

Map<String, dynamic> _tinyNetwork() {
  Map<String, dynamic> route(String id, String from, String to, int steps) => {
    'id': id,
    'from': from,
    'to': to,
    'steps': steps,
  };
  Map<String, dynamic> segment(
    String id,
    String route,
    int index,
    String from,
    String to,
    List<List<num>> samples,
  ) => {
    'id': id,
    'route': route,
    'index': index,
    'from': from,
    'to': to,
    'samples': samples,
    'polygon': [
      [0, 0],
      [1, 0],
      [1, 1],
    ],
  };
  return {
    'width': 100,
    'height': 100,
    'nodes': {
      'kilato': [0, 0],
      'junction': [40, 10],
      'side': [-10, 10],
      'finish': [50, 10],
    },
    'routes': [
      route('01', 'kilato', 'junction', 2),
      route('02', 'kilato', 'side', 1),
      route('03', 'side', 'junction', 1),
      route('04', 'junction', 'finish', 1),
    ],
    'segments': [
      segment('curve', '01', 1, 'kilato', '01:1', [
        [0, 0],
        [0, 10],
        [30, 10],
      ]),
      segment('straight', '01', 2, '01:1', 'junction', [
        [30, 10],
        [40, 10],
      ]),
      segment('branch', '02', 1, 'kilato', 'side', [
        [0, 0],
        [-10, 10],
      ]),
      segment('join', '03', 1, 'side', 'junction', [
        [-10, 10],
        [40, 10],
      ]),
      segment('end', '04', 1, 'junction', 'finish', [
        [40, 10],
        [50, 10],
      ]),
    ],
  };
}
