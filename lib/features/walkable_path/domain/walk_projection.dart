import 'walk_json.dart';
import 'walk_network.dart';

export 'path_point.dart';

class WalkProjectedSegment {
  WalkProjectedSegment._({
    required this.topology,
    required List<PathPoint> polygon,
    required List<PathPoint> samples,
  }) : polygon = List.unmodifiable(polygon),
       samples = List.unmodifiable(samples) {
    final lengths = <double>[0];
    for (var i = 1; i < samples.length; i++) {
      lengths.add(lengths.last + samples[i - 1].distanceTo(samples[i]));
    }
    _lengths = List.unmodifiable(lengths);
    if (!_lengths.last.isFinite || _lengths.last <= 0) {
      throw FormatException('Zero-length walking segment: $id');
    }
  }

  final WalkSegment topology;
  String get id => topology.id;
  String get route => topology.route;
  int get index => topology.index;
  String get from => topology.from;
  String get to => topology.to;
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

/// Geometry for one map; the topology is the shared graph, never a second graph.
class WalkProjection {
  WalkProjection._(
    this.network,
    this.width,
    this.height,
    Map<String, PathPoint> nodes,
    Map<String, PathPoint> vertices,
    Map<String, WalkProjectedSegment> segments,
  ) : nodes = Map.unmodifiable(nodes),
      vertices = Map.unmodifiable(vertices),
      segments = Map.unmodifiable(segments);

  factory WalkProjection.fromJson(
    Map<String, dynamic> json, {
    required WalkNetwork network,
  }) {
    final width = walkNumber(json['width']),
        height = walkNumber(json['height']);
    if (width <= 0 || height <= 0) {
      throw const FormatException('Invalid walking map dimensions');
    }
    final nodes = {
      for (final entry in walkObject(json['nodes']).entries)
        entry.key: _point(entry.value),
    };
    if (!_sameIds(nodes.keys, network.nodes)) {
      throw const FormatException('Projection nodes differ from shared graph');
    }
    if (json.containsKey('routes')) {
      final seen = <String>{};
      for (final value in walkList(json['routes'])) {
        final row = walkObject(value);
        final id = walkText(row['id']);
        final route = network.routes[id];
        if (!seen.add(id) ||
            route == null ||
            row['from'] != route.from ||
            row['to'] != route.to ||
            walkPositiveInt(row['steps']) != route.steps) {
          throw FormatException(
            'Projection route differs from shared graph: $id',
          );
        }
      }
      if (!_sameIds(seen, network.routes.keys)) {
        throw const FormatException('Incomplete projection routes');
      }
    }
    final vertices = {...nodes};
    final segments = <String, WalkProjectedSegment>{};
    for (final value in walkList(json['segments'])) {
      final row = walkObject(value);
      final id = walkText(row['id']);
      final topology = network.segments[id];
      if (segments.containsKey(id) ||
          topology == null ||
          row['route'] != topology.route ||
          walkPositiveInt(row['index']) != topology.index ||
          row['from'] != topology.from ||
          row['to'] != topology.to) {
        throw FormatException(
          'Projection segment differs from shared graph: $id',
        );
      }
      final polygon = walkList(row['polygon']).map(_point).toList();
      final samples = walkList(row['samples']).map(_point).toList();
      if (polygon.length < 3 || samples.length < 2) {
        throw FormatException('Incomplete walking segment geometry: $id');
      }
      final segment = WalkProjectedSegment._(
        topology: topology,
        polygon: polygon,
        samples: samples,
      );
      for (final endpoint in [
        (segment.from, samples.first),
        (segment.to, samples.last),
      ]) {
        final previous = vertices[endpoint.$1];
        if (previous != null && previous.distanceTo(endpoint.$2) > .0001) {
          throw FormatException('Discontinuous walking vertex: ${endpoint.$1}');
        }
        vertices[endpoint.$1] = endpoint.$2;
      }
      segments[id] = segment;
    }
    if (!_sameIds(segments.keys, network.segments.keys) ||
        !_sameIds(vertices.keys, network.vertices)) {
      throw const FormatException('Incomplete walking projection');
    }
    return WalkProjection._(network, width, height, nodes, vertices, {
      for (final id in network.segments.keys) id: segments[id]!,
    });
  }

  final WalkNetwork network;
  final double width, height;
  final Map<String, PathPoint> nodes, vertices;
  final Map<String, WalkProjectedSegment> segments;

  PathPoint poseAt(WalkProgress progress) {
    final vertex = progress.vertex;
    if (vertex != null) {
      final point = vertices[vertex];
      if (point == null) throw ArgumentError.value(vertex, 'vertex');
      return point;
    }
    final segment = segments[progress.segmentId];
    if (segment == null ||
        !progress.fraction.isFinite ||
        progress.fraction < 0 ||
        progress.fraction > 1) {
      throw ArgumentError.value(progress, 'progress');
    }
    return segment.pointAt(
      progress.forward ? progress.fraction : 1 - progress.fraction,
    );
  }
}

bool _sameIds(Iterable<String> first, Iterable<String> second) {
  final a = first.toSet(), b = second.toSet();
  return a.length == b.length && a.containsAll(b);
}

PathPoint _point(Object? value) {
  final pair = walkList(value);
  if (pair.length != 2) throw const FormatException('Expected walking point');
  return PathPoint(walkNumber(pair[0]), walkNumber(pair[1]));
}
