import 'dart:math' as math;
import 'dart:ui';

typedef DuskShoreEdge = ({
  Offset a,
  Offset b,
  Offset outward,
  double start,
  double end,
});

/// Shared per-chord normal policy used by both shoreline preparation paths.
Offset duskShoreOutward(
  Path land,
  Offset a,
  Offset b, {
  bool Function(Path, Offset)? contains,
}) {
  final direction = b - a;
  if (direction.distance <= 1e-9) throw StateError('Ambiguous shore normal');
  var outward = Offset(-direction.dy, direction.dx) / direction.distance;
  if ((contains ?? (path, point) => path.contains(point))(
    land,
    (a + b) / 2 + outward,
  )) {
    outward = -outward;
  }
  return outward;
}

/// The established five-unit contour sampling and normal policy.
List<DuskShoreEdge> sampleDuskShore(
  Path land, {
  bool Function(Path, Offset)? contains,
}) {
  final containsPath = contains ?? (path, point) => path.contains(point);
  final edges = <DuskShoreEdge>[];
  for (final metric in land.computeMetrics()) {
    var distance = 0.0;
    var a = metric.getTangentForOffset(0)!.position;
    while (distance < metric.length) {
      final end = math.min(distance + 5, metric.length);
      final b = metric.getTangentForOffset(end)!.position;
      final direction = b - a;
      if (direction.distance > 1e-6) {
        final outward = duskShoreOutward(land, a, b, contains: containsPath);
        edges.add((a: a, b: b, outward: outward, start: distance, end: end));
      }
      a = b;
      distance = end;
    }
  }
  return List.unmodifiable(edges);
}
