import 'dart:math' as math;

import 'walk_json.dart';

export 'path_point.dart';

class WalkRoute {
  const WalkRoute(this.id, this.from, this.to, this.steps);

  final String id, from, to;
  final int steps;
}

class WalkSegment {
  const WalkSegment._({
    required this.id,
    required this.route,
    required this.index,
    required this.from,
    required this.to,
  });

  final String id, route, from, to;
  final int index;
}

/// A projection-independent location at rest or directed progress along one edge.
class WalkProgress {
  const WalkProgress.atVertex(String this.vertex)
    : segmentId = null,
      forward = true,
      fraction = 0;
  const WalkProgress.onSegment({
    required String this.segmentId,
    required this.forward,
    required this.fraction,
  }) : vertex = null;

  final String? vertex, segmentId;
  final bool forward;
  final double fraction;
}

class WalkLeg {
  const WalkLeg(this.segment, this.from, this.to);

  final WalkSegment segment;
  final String from, to;
  bool get forward => from == segment.from;
}

class WalkPlan {
  WalkPlan._(List<WalkLeg> legs) : legs = List.unmodifiable(legs);

  static const stepDuration = Duration(milliseconds: 200);
  final List<WalkLeg> legs;
  int get cost => legs.length;
  String get destination => legs.last.to;
  Duration get duration => stepDuration * cost;

  WalkProgress progressAt(Duration elapsed) {
    if (elapsed >= duration) return WalkProgress.atVertex(destination);
    final progress = elapsed.inMicroseconds / stepDuration.inMicroseconds;
    final index = progress.floor().clamp(0, legs.length - 1);
    final leg = legs[index];
    final fraction = (progress - index).clamp(0.0, 1.0);
    return WalkProgress.onSegment(
      segmentId: leg.segment.id,
      forward: leg.forward,
      fraction: fraction,
    );
  }
}

class WalkNetwork {
  WalkNetwork._(
    Set<String> nodes,
    Set<String> vertices,
    Map<String, WalkRoute> routes,
    Map<String, WalkSegment> segments,
    Map<String, List<WalkLeg>> adjacency,
  ) : nodes = Set.unmodifiable(nodes),
      vertices = Set.unmodifiable(vertices),
      routes = Map.unmodifiable(routes),
      segments = Map.unmodifiable(segments),
      _adjacency = Map.unmodifiable({
        for (final entry in adjacency.entries)
          entry.key: List<WalkLeg>.unmodifiable(entry.value),
      });

  factory WalkNetwork.fromJson(Map<String, dynamic> json) {
    final nodeData = json['nodes'];
    final nodeIds = nodeData is List
        ? nodeData.map(walkText).toList()
        : walkObject(nodeData).keys.map(walkText).toList();
    final nodes = nodeIds.toSet();
    if (nodes.length != nodeIds.length) {
      throw const FormatException('Duplicate walking node');
    }
    final routes = <String, WalkRoute>{};
    for (final value in walkList(json['routes'])) {
      final row = walkObject(value);
      final route = WalkRoute(
        walkText(row['id']),
        walkText(row['from']),
        walkText(row['to']),
        walkPositiveInt(row['steps']),
      );
      if (routes.containsKey(route.id) ||
          !nodes.contains(route.from) ||
          !nodes.contains(route.to) ||
          route.from == route.to) {
        throw FormatException('Invalid walking route: ${route.id}');
      }
      routes[route.id] = route;
    }
    final segments = <String, WalkSegment>{};
    for (final value in walkList(json['segments'])) {
      final row = walkObject(value);
      final segment = WalkSegment._(
        id: walkText(row['id']),
        route: walkText(row['route']),
        index: walkPositiveInt(row['index']),
        from: walkText(row['from']),
        to: walkText(row['to']),
      );
      if (segments.containsKey(segment.id) ||
          !routes.containsKey(segment.route)) {
        throw FormatException(
          'Duplicate or unknown walking segment: ${segment.id}',
        );
      }
      segments[segment.id] = segment;
    }
    if (nodes.isEmpty || routes.isEmpty || segments.isEmpty) {
      throw const FormatException('Empty walking network');
    }
    final ordered = segments.values.toList()..sort(_compareSegments);
    final vertices = {...nodes};
    final adjacency = <String, List<WalkLeg>>{};
    for (final route in routes.values) {
      final parts = ordered
          .where((segment) => segment.route == route.id)
          .toList();
      if (parts.length != route.steps) {
        throw FormatException('Wrong segment count for ${route.id}');
      }
      for (var i = 0; i < parts.length; i++) {
        final segment = parts[i];
        final from = i == 0 ? route.from : '${route.id}:$i';
        final to = i == parts.length - 1 ? route.to : '${route.id}:${i + 1}';
        if (segment.index != i + 1 ||
            segment.from != from ||
            segment.to != to) {
          throw FormatException('Broken walking route: ${route.id}');
        }
        vertices.addAll([from, to]);
        (adjacency[from] ??= []).add(WalkLeg(segment, from, to));
        (adjacency[to] ??= []).add(WalkLeg(segment, to, from));
      }
    }
    for (final legs in adjacency.values) {
      legs.sort((a, b) => _compareSegments(a.segment, b.segment));
    }
    final network = WalkNetwork._(nodes, vertices, routes, {
      for (final segment in ordered) segment.id: segment,
    }, adjacency);
    if (network.distancesFrom(nodes.first).length != vertices.length) {
      throw const FormatException('Disconnected walking network');
    }
    return network;
  }

  final Set<String> nodes, vertices;
  final Map<String, WalkRoute> routes;
  final Map<String, WalkSegment> segments;
  final Map<String, List<WalkLeg>> _adjacency;

  Map<String, int> distancesFrom(String vertex) =>
      Map.unmodifiable(_search(vertex).distances);

  Map<String, WalkPlan> reachablePlans(String vertex, int budget) {
    if (budget < 0) throw RangeError.value(budget, 'budget');
    final search = _search(vertex);
    final result = <String, WalkPlan>{};
    List<WalkLeg> pathTo(String target) {
      final reversed = <WalkLeg>[];
      while (target != vertex) {
        final leg = search.previous[target]!;
        reversed.add(leg);
        target = leg.from;
      }
      return reversed.reversed.toList();
    }

    for (final segment in segments.values) {
      final fromCost = search.distances[segment.from];
      final toCost = search.distances[segment.to];
      if (fromCost == null ||
          toCost == null ||
          math.min(fromCost, toCost) + 1 > budget) {
        continue;
      }
      List<WalkLeg> via(String from, String to) => [
        ...pathTo(from),
        WalkLeg(segment, from, to),
      ];
      final forward = fromCost <= toCost ? via(segment.from, segment.to) : null;
      final reverse = toCost <= fromCost ? via(segment.to, segment.from) : null;
      final legs = forward == null
          ? reverse!
          : reverse == null
          ? forward
          : _comparePaths(forward, reverse) <= 0
          ? forward
          : reverse;
      result[segment.id] = WalkPlan._(legs);
    }
    return Map.unmodifiable(result);
  }

  ({Map<String, int> distances, Map<String, WalkLeg> previous}) _search(
    String vertex,
  ) {
    if (!vertices.contains(vertex)) {
      throw ArgumentError.value(vertex, 'vertex');
    }
    final distances = <String, int>{vertex: 0};
    final previous = <String, WalkLeg>{};
    final queue = <String>[vertex];
    for (var i = 0; i < queue.length; i++) {
      for (final leg in _adjacency[queue[i]] ?? <WalkLeg>[]) {
        if (distances.containsKey(leg.to)) continue;
        distances[leg.to] = distances[leg.from]! + 1;
        previous[leg.to] = leg;
        queue.add(leg.to);
      }
    }
    return (distances: distances, previous: previous);
  }
}

int _compareSegments(WalkSegment a, WalkSegment b) {
  final route = a.route.compareTo(b.route);
  if (route != 0) return route;
  final index = a.index.compareTo(b.index);
  return index != 0 ? index : a.id.compareTo(b.id);
}

int _comparePaths(List<WalkLeg> a, List<WalkLeg> b) {
  for (var i = 0; i < a.length; i++) {
    final compared = _compareSegments(a[i].segment, b[i].segment);
    if (compared != 0) return compared;
  }
  return a.last.to.compareTo(b.last.to);
}
