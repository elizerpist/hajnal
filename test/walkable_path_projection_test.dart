import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/walkable_path/domain/walk_network.dart';
import 'package:hajnal/features/walkable_path/domain/walk_projection.dart';
import 'package:hajnal/features/walkable_path/domain/walk_session.dart';

void main() {
  late Map<String, dynamic> source;
  late WalkNetwork graph;
  late WalkProjection classic, alternate;
  setUpAll(() {
    source = _source();
    graph = WalkNetwork.fromJson(_read('assets/walkable_hybrid/graph.json'));
    classic = WalkProjection.fromJson(_geometry('alkony36'), network: graph);
    alternate = WalkProjection.fromJson(_geometry('alkony37'), network: graph);
  });

  test('topology loads without projected geometry', () {
    final json = _source();
    json.remove('width');
    json.remove('height');
    json['nodes'] = (json['nodes'] as Map).keys.toList();
    for (final row in json['segments'] as List) {
      (row as Map).remove('samples');
      row.remove('polygon');
    }
    final network = WalkNetwork.fromJson(json);
    expect(network.vertices.length, 165);
    expect(network.segments.length, 170);
  });

  test('both projections use the same graph for all 165 stop positions', () {
    expect(identical(classic.network, graph), isTrue);
    expect(identical(alternate.network, graph), isTrue);
    final otherGeometryGraph = WalkNetwork.fromJson(_geometry('alkony37'));
    expect(graph.vertices.length, 165);
    for (final vertex in graph.vertices) {
      expect(
        otherGeometryGraph.distancesFrom(vertex),
        graph.distancesFrom(vertex),
      );
      for (final budget in [0, 1, 5, 6, 170]) {
        final plans = graph.reachablePlans(vertex, budget);
        final other = otherGeometryGraph.reachablePlans(vertex, budget);
        expect(other.keys, orderedEquals(plans.keys));
        for (final entry in plans.entries) {
          final expected = entry.value, actual = other[entry.key]!;
          expect(actual.cost, expected.cost);
          expect(actual.destination, expected.destination);
          expect(
            actual.legs.map((leg) => '${leg.segment.id}/${leg.forward}'),
            expected.legs.map((leg) => '${leg.segment.id}/${leg.forward}'),
          );
        }
      }
      final progress = WalkProgress.atVertex(vertex);
      expect(classic.poseAt(progress), classic.vertices[vertex]);
      expect(alternate.poseAt(progress), alternate.vertices[vertex]);
    }
  });

  test(
    'six points reach fifth boundary leaving one, independent of projection',
    () {
      final session = WalkSession(graph);
      for (var i = 0; i < 6; i++) {
        session.addStep();
      }
      final fifth = graph.segments.values
          .where((s) => s.route == 'kilato--kertmozi' && s.index == 5)
          .single;
      expect(session.begin(fifth.id), isTrue);
      expect(session.balance, 1);
      session.advance(const Duration(milliseconds: 1000));
      expect(session.vertex, 'kilato--kertmozi:5');
      final progress = session.progress, reachable = session.reachable;
      expect(classic.poseAt(progress), classic.vertices[session.vertex]);
      expect(alternate.poseAt(progress), alternate.vertices[session.vertex]);
      expect(identical(progress, session.progress), isTrue);
      expect(identical(reachable, session.reachable), isTrue);
      final next = graph.segments.values
          .where((s) => s.route == fifth.route && s.index == 6)
          .single;
      expect(session.reachable[next.id]!.cost, 1);
      expect(session.reachable[next.id]!.destination, 'kertmozi');
      expect(session.balance, 1);
    },
  );

  test(
    'bridge 12 half-step preserves exact logical phase across projections',
    () {
      final session = WalkSession(graph, startVertex: 'holdsteg');
      session.addStep();
      final bridge = graph.segments.values
          .where((s) => s.route == 'holdsteg--viharkertesz' && s.index == 1)
          .single;
      session.begin(bridge.id);
      session.advance(const Duration(milliseconds: 100));
      final progress = session.progress;
      expect(progress.segmentId, bridge.id);
      expect(progress.forward, isTrue);
      expect(progress.fraction, .5);
      expect(
        classic.poseAt(progress),
        classic.segments[bridge.id]!.pointAt(.5),
      );
      expect(
        alternate.poseAt(progress),
        alternate.segments[bridge.id]!.pointAt(.5),
      );
      expect(session.movementElapsed, const Duration(milliseconds: 100));
      expect(session.balance, 0);
      expect(identical(progress, session.progress), isTrue);
    },
  );

  test(
    'alternate 16 reverse phases use the same reversed arc on each projection',
    () {
      const route = 'csillagvonat--obszervatorium--alt';
      final last = graph.segments.values
          .where((s) => s.route == route && s.index == 16)
          .single;
      final session = WalkSession(graph, startVertex: 'obszervatorium');
      session.addStep();
      expect(session.begin(last.id), isTrue);
      for (final milliseconds in [0, 50, 100, 150, 199]) {
        session.advance(Duration(milliseconds: milliseconds));
        final progress = session.progress;
        expect(progress.forward, isFalse);
        expect(progress.fraction, milliseconds / 200);
        for (final projection in [classic, alternate]) {
          expect(
            projection.poseAt(progress),
            projection.segments[last.id]!.pointAt(1 - milliseconds / 200),
          );
        }
      }
      final progress = session.progress;
      session.advance(const Duration(milliseconds: 50));
      expect(identical(session.progress, progress), isTrue);
      expect(session.advance(const Duration(milliseconds: 200)), isTrue);
      expect(session.vertex, last.from);
      expect(session.progress.segmentId, isNull);
    },
  );

  test('projected boundaries stay continuous and every plan ends exactly', () {
    for (final projection in [classic, alternate]) {
      for (final segment in projection.segments.values) {
        expect(segment.samples.first, projection.vertices[segment.from]);
        expect(segment.samples.last, projection.vertices[segment.to]);
      }
      for (final plan in graph.reachablePlans('kilato', 170).values) {
        for (var index = 1; index < plan.legs.length; index++) {
          final boundary = WalkPlan.stepDuration * index;
          expect(
            projection.poseAt(plan.progressAt(boundary)),
            projection.vertices[plan.legs[index].from],
          );
          expect(
            projection
                .poseAt(
                  plan.progressAt(boundary - const Duration(microseconds: 1)),
                )
                .distanceTo(projection.poseAt(plan.progressAt(boundary))),
            lessThan(.01),
          );
        }
        expect(
          projection.poseAt(plan.progressAt(plan.duration)),
          projection.vertices[plan.destination],
        );
      }
    }
  });

  test('invalid logical projection locations fail closed', () {
    for (final progress in [
      const WalkProgress.atVertex('missing'),
      const WalkProgress.onSegment(
        segmentId: 'missing',
        forward: true,
        fraction: .5,
      ),
      WalkProgress.onSegment(
        segmentId: graph.segments.keys.first,
        forward: true,
        fraction: double.nan,
      ),
      WalkProgress.onSegment(
        segmentId: graph.segments.keys.first,
        forward: true,
        fraction: -0.1,
      ),
      WalkProgress.onSegment(
        segmentId: graph.segments.keys.first,
        forward: true,
        fraction: 1.1,
      ),
    ]) {
      expect(() => classic.poseAt(progress), throwsArgumentError);
    }
  });

  test(
    'projection owns immutable geometry and preserves classic numbers exactly',
    () {
      expect(classic.width, source['width']);
      expect(classic.height, source['height']);
      for (final entry in (source['nodes'] as Map).entries) {
        expect(
          classic.nodes[entry.key],
          PathPoint(
            (entry.value[0] as num).toDouble(),
            (entry.value[1] as num).toDouble(),
          ),
        );
      }
      expect(() => classic.nodes.clear(), throwsUnsupportedError);
      expect(() => classic.vertices.clear(), throwsUnsupportedError);
      expect(() => classic.segments.clear(), throwsUnsupportedError);
      for (final row in source['segments'] as List) {
        final segment = classic.segments[row['id']]!;
        expect(() => segment.samples.clear(), throwsUnsupportedError);
        expect(() => segment.polygon.clear(), throwsUnsupportedError);
        expect(segment.samples.map((p) => [p.x, p.y]), row['samples']);
        expect(segment.polygon.map((p) => [p.x, p.y]), row['polygon']);
      }
    },
  );

  test(
    'missing swapped duplicate and discontinuous projection data fail closed',
    () {
      for (final corrupt in <void Function(Map<String, dynamic>)>[
        (json) => json['width'] = 0,
        (json) => (json['nodes'] as Map).remove('kilato'),
        (json) => (json['nodes'] as Map)['extra'] = [0, 0],
        (json) => (json['segments'] as List).removeLast(),
        (json) =>
            (json['segments'] as List).add((json['segments'] as List).first),
        (json) => ((json['segments'] as List).first as Map)['route'] = 'absent',
        (json) => ((json['segments'] as List).first as Map)['index'] = 2,
        (json) => ((json['segments'] as List).first as Map)['index'] = 1.0,
        (json) => ((json['routes'] as List).first as Map)['steps'] = 6.0,
        (json) =>
            ((json['segments'] as List).first as Map)['from'] = 'kertmozi',
        (json) => ((json['segments'] as List).first as Map)['samples'] = [
          [0, 0],
          [double.nan, 0],
        ],
        (json) => ((json['segments'] as List).first as Map)['samples'] = [
          [0, 0],
          [0, 0],
        ],
        (json) => ((json['segments'] as List).first as Map)['polygon'] = [],
        (json) =>
            (((json['segments'] as List).first as Map)['samples'] as List)[0] =
                [0, 0],
        (json) => ((json['routes'] as List).first as Map)['steps'] = 99,
        (json) => (json['routes'] as List).removeLast(),
      ]) {
        final json = _source();
        corrupt(json);
        expect(
          () => WalkProjection.fromJson(json, network: graph),
          throwsFormatException,
        );
      }
    },
  );
}

Map<String, dynamic> _source() =>
    jsonDecode(File('assets/walkable_path/network.json').readAsStringSync())
        as Map<String, dynamic>;

Map<String, dynamic> _geometry(String key) =>
    _read('assets/walkable_hybrid/$key/geometry.json');

Map<String, dynamic> _read(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
