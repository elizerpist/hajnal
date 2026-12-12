import 'dart:math' as math;

class PathPoint {
  const PathPoint(this.x, this.y);

  final double x, y;

  double distanceTo(PathPoint other) =>
      math.sqrt(math.pow(x - other.x, 2) + math.pow(y - other.y, 2));

  @override
  bool operator ==(Object other) =>
      other is PathPoint && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);
}

class WalkRoute {
  const WalkRoute(this.id, this.from, this.to, this.steps);

  final String id, from, to;
  final int steps;
}

class WalkSegment {
  WalkSegment._({
    required this.id,
    required this.route,
    required this.index,
    required this.from,
    required this.to,
    required List<PathPoint> polygon,
    required List<PathPoint> samples,
  }) : polygon = List.unmodifiable(polygon),
       samples = List.unmodifiable(samples) {
    final lengths = <double>[0];
    for (var i = 1; i < samples.length; i++) {
      lengths.add(lengths.last + samples[i - 1].distanceTo(samples[i]));
    }
    _lengths = List.unmodifiable(lengths);
    if (_lengths.last <= 0) {
      throw FormatException('Zero-length walking segment: $id');
    }
  }

  final String id, route, from, to;
  final int index;
  final List<PathPoint> polygon, samples;
  late final List<double> _lengths;

  /// Samples share the corrected visible projection used by overlays and hits.
  PathPoint pointAt(double fraction) {
    if (fraction <= 0) return samples.first;
    if (fraction >= 1) return samples.last;
    final distance = fraction * _lengths.last;
    var low = 1, high = samples.length - 1;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_lengths[middle] < distance) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    final before = samples[low - 1], after = samples[low];
    final part =
        (distance - _lengths[low - 1]) / (_lengths[low] - _lengths[low - 1]);
    return PathPoint(
      before.x + (after.x - before.x) * part,
      before.y + (after.y - before.y) * part,
    );
  }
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

  PathPoint poseAt(Duration elapsed) {
    final progress = elapsed.inMicroseconds / stepDuration.inMicroseconds;
    final index = progress.floor().clamp(0, legs.length - 1);
    final leg = legs[index];
    final fraction = (progress - index).clamp(0.0, 1.0);
    return leg.segment.pointAt(leg.forward ? fraction : 1 - fraction);
  }
}

class WalkNetwork {
  WalkNetwork._(
    this.width,
    this.height,
    Map<String, PathPoint> nodes,
    Map<String, PathPoint> vertices,
    Map<String, WalkRoute> routes,
    Map<String, WalkSegment> segments,
    Map<String, List<WalkLeg>> adjacency,
  ) : nodes = Map.unmodifiable(nodes),
      vertices = Map.unmodifiable(vertices),
      routes = Map.unmodifiable(routes),
      segments = Map.unmodifiable(segments),
      _adjacency = Map.unmodifiable({
        for (final entry in adjacency.entries)
          entry.key: List<WalkLeg>.unmodifiable(entry.value),
      });

  factory WalkNetwork.fromJson(Map<String, dynamic> json) {
    final width = _number(json['width']), height = _number(json['height']);
    if (width <= 0 || height <= 0) {
      throw const FormatException('Invalid walking map dimensions');
    }
    final nodes = {
      for (final entry in _object(json['nodes']).entries)
        entry.key: _point(entry.value),
    };
    final routes = <String, WalkRoute>{};
    for (final value in _list(json['routes'])) {
      final row = _object(value);
      final route = WalkRoute(
        _text(row['id']),
        _text(row['from']),
        _text(row['to']),
        _positiveInt(row['steps']),
      );
      if (routes.containsKey(route.id) ||
          !nodes.containsKey(route.from) ||
          !nodes.containsKey(route.to) ||
          route.from == route.to) {
        throw FormatException('Invalid walking route: ${route.id}');
      }
      routes[route.id] = route;
    }
    final segments = <String, WalkSegment>{};
    for (final value in _list(json['segments'])) {
      final row = _object(value);
      final polygon = _list(row['polygon']).map(_point).toList();
      final samples = _list(row['samples']).map(_point).toList();
      if (polygon.length < 3 || samples.length < 2) {
        throw const FormatException('Incomplete walking segment geometry');
      }
      final segment = WalkSegment._(
        id: _text(row['id']),
        route: _text(row['route']),
        index: _positiveInt(row['index']),
        from: _text(row['from']),
        to: _text(row['to']),
        polygon: polygon,
        samples: samples,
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
        for (final endpoint in [
          (from, segment.samples.first),
          (to, segment.samples.last),
        ]) {
          final previous = vertices[endpoint.$1];
          if (previous != null && previous.distanceTo(endpoint.$2) > 0.0001) {
            throw FormatException(
              'Discontinuous walking vertex: ${endpoint.$1}',
            );
          }
          vertices[endpoint.$1] = endpoint.$2;
        }
        (adjacency[from] ??= []).add(WalkLeg(segment, from, to));
        (adjacency[to] ??= []).add(WalkLeg(segment, to, from));
      }
    }
    for (final legs in adjacency.values) {
      legs.sort((a, b) => _compareSegments(a.segment, b.segment));
    }
    final network = WalkNetwork._(width, height, nodes, vertices, routes, {
      for (final segment in ordered) segment.id: segment,
    }, adjacency);
    if (network.distancesFrom(nodes.keys.first).length != vertices.length) {
      throw const FormatException('Disconnected walking network');
    }
    return network;
  }

  final double width, height;
  final Map<String, PathPoint> nodes, vertices;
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
    if (!vertices.containsKey(vertex)) {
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

Map<String, dynamic> _object(Object? value) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw const FormatException('Expected walking data object');
  }
  return Map<String, dynamic>.from(value);
}

List<dynamic> _list(Object? value) {
  if (value is! List) throw const FormatException('Expected walking data list');
  return value;
}

String _text(Object? value) {
  if (value is! String || value.isEmpty) {
    throw const FormatException('Expected walking identifier');
  }
  return value;
}

double _number(Object? value) {
  if (value is! num || !value.isFinite) {
    throw const FormatException('Expected finite walking coordinate');
  }
  return value.toDouble();
}

int _positiveInt(Object? value) {
  if (value is! int || value <= 0) {
    throw const FormatException('Expected positive walking count');
  }
  return value;
}

PathPoint _point(Object? value) {
  final pair = _list(value);
  if (pair.length != 2) throw const FormatException('Expected walking point');
  return PathPoint(_number(pair[0]), _number(pair[1]));
}
