import 'dart:math' as math;
import 'dart:ui';

/// Inputs must retain their path identity until their world-space geometry changes.
class PreparedTerrainSource {
  const PreparedTerrainSource({
    required this.key,
    required this.path,
    required this.bounds,
    this.forest = false,
  });
  final bool forest;
  final Object key;
  final Path path;
  final Rect bounds;
}

typedef PreparedTerrainEdge = ({
  Offset a,
  Offset b,
  Offset outward,
  Offset sample,
  (Rect, int) contour,
  double start,
  double end,
});

class PreparedTerrainChunk {
  PreparedTerrainChunk(this.core, this.mask, this.shore);
  final Rect core;
  final Path mask;
  final List<PreparedTerrainEdge> shore;
}

class PreparedTerrainStats {
  const PreparedTerrainStats(
    this.touchedChunks,
    this.reusedChunks,
    this.durationUs,
    this.degenerateEdges,
  );
  final int touchedChunks;
  final int reusedChunks;
  final int durationUs;
  final int degenerateEdges;
}

class PreparedTerrain {
  PreparedTerrain(this.chunks, this.coverage, this.stats);
  final Map<(int, int), PreparedTerrainChunk> chunks;
  final Path coverage;
  final PreparedTerrainStats stats;

  /// [worldBounds] must already include the projected wall and AA margin.
  PreparedTerrainView visible(Rect worldBounds) {
    final mask = Path()..fillType = PathFillType.evenOdd;
    final edges = <PreparedTerrainEdge>[];
    var visited = 0;
    if (!worldBounds.isEmpty) {
      for (
        var y = (worldBounds.top / PreparedTerrainCache.chunkSize).floor();
        y < (worldBounds.bottom / PreparedTerrainCache.chunkSize).ceil();
        y++
      ) {
        for (
          var x = (worldBounds.left / PreparedTerrainCache.chunkSize).floor();
          x < (worldBounds.right / PreparedTerrainCache.chunkSize).ceil();
          x++
        ) {
          final chunk = chunks[(x, y)];
          if (chunk == null) continue;
          visited++;
          mask.addPath(chunk.mask, Offset.zero);
          edges.addAll(chunk.shore);
        }
      }
    }
    return PreparedTerrainView(mask, List.unmodifiable(edges), visited);
  }
}

class PreparedTerrainView {
  const PreparedTerrainView(this.coverage, this.shore, this.visitedChunks);
  final Path coverage;
  final List<PreparedTerrainEdge> shore;
  final int visitedChunks;
}

class _CachedChunk {
  _CachedChunk(this.sources, this.chunk);
  final List<PreparedTerrainSource> sources;
  final PreparedTerrainChunk chunk;
}

class PreparedTerrainCache {
  PreparedTerrainCache({this.trialSampleLimit = 3000})
    : assert(trialSampleLimit > 0);

  final int trialSampleLimit;
  static const double chunkSize = 256;
  static const double halo = 128;
  Map<(int, int), _CachedChunk> _chunks = {};
  Map<Rect, _CachedChunk> _merged = {};
  final Map<(int, int), (List<PreparedTerrainSource>, String)> _failedRegions =
      {};
  PreparedTerrainStats? lastStats;
  int? _trialBudget;

  bool _sameSources(
    List<PreparedTerrainSource> a,
    List<PreparedTerrainSource> b,
  ) =>
      a.length == b.length &&
      List.generate(a.length, (i) => i).every(
        (i) =>
            a[i].key == b[i].key &&
            identical(a[i].path, b[i].path) &&
            a[i].bounds == b[i].bounds &&
            a[i].forest == b[i].forest,
      );

  (PreparedTerrainChunk, int) _buildRegion(
    Rect core,
    List<PreparedTerrainSource> dependencies,
    (int, int) coordinate,
  ) {
    final neighborhood = core.inflate(halo);
    var degenerate = 0;
    final forest = Path();
    var extra = Path();
    final haloPath = Path()..addRect(neighborhood);
    for (final source in dependencies) {
      if (source.forest) {
        forest.addPath(source.path, Offset.zero);
      } else {
        extra = Path.combine(PathOperation.union, extra, source.path);
      }
    }
    var local = Path.combine(PathOperation.union, forest, extra);
    local = Path.combine(PathOperation.intersect, local, haloPath);
    final mask = Path.combine(
      PathOperation.intersect,
      local,
      Path()..addRect(core),
    );
    final edges = <PreparedTerrainEdge>[];
    var contourIndex = 0;
    for (final metric in local.computeMetrics()) {
      final contourKey = (core, contourIndex++);
      void sample(double start, double end, int depth) {
        final budget = _trialBudget;
        if (budget != null) {
          if (budget <= 0) {
            throw StateError(
              'Terrain chunk trial exceeded $trialSampleLimit curve samples',
            );
          }
          _trialBudget = budget - 1;
        }
        final a = metric.getTangentForOffset(start)!.position;
        final b = metric.getTangentForOffset(end)!.position;
        final middleDistance = (start + end) / 2;
        final tangent = metric.getTangentForOffset(middleDistance)!;
        final midpoint = tangent.position;
        final deviation = (midpoint - (a + b) / 2).distance;
        if (deviation > .01 && depth < 16) {
          sample(start, middleDistance, depth + 1);
          sample(middleDistance, end, depth + 1);
          return;
        }
        final clipped = _clipSegment(a, b, core);
        if (clipped == null || (clipped.$2 - clipped.$1).distance <= 1e-6) {
          return;
        }
        final first = _crossing(metric, start, end, a, b, clipped.$1, core);
        final last = _crossing(metric, start, end, a, b, clipped.$2, core);
        final clippedStart = first.$1;
        final clippedEnd = last.$1;
        final clippedTangent = metric.getTangentForOffset(
          (clippedStart + clippedEnd) / 2,
        )!;
        final boundaryPoint = clippedTangent.position;
        // Skia reports world coordinates as float32; allow a few ULPs.
        const precision = .0002;
        final clippedDeviation =
            (boundaryPoint - (first.$2 + last.$2) / 2).distance;
        if (deviation > precision || clippedDeviation > precision) {
          if (depth >= 20) {
            throw StateError(
              'Terrain curve cannot be sampled accurately at $midpoint',
            );
          }
          sample(start, middleDistance, depth + 1);
          sample(middleDistance, end, depth + 1);
          return;
        }
        final direction = clippedTangent.vector;
        if (direction.distance <= 1e-9) {
          throw StateError('Cannot determine terrain boundary tangent');
        }
        var outward = Offset(-direction.dy, direction.dx) / direction.distance;
        bool? plusLand;
        for (final epsilon in [
          .0002,
          .0005,
          .001,
          .002,
          .01,
          .05,
          .25,
          1.0,
          .00002,
        ]) {
          final plusPoint = boundaryPoint + outward * epsilon;
          final minusPoint = boundaryPoint - outward * epsilon;
          final plus = local.contains(plusPoint);
          final minus = local.contains(minusPoint);
          if (plus != minus) {
            plusLand = plus;
            break;
          }
        }
        if (plusLand == null) {
          if (end - start < .05) {
            var consistent = true;
            for (final fraction in [.25, .75]) {
              final probe = metric.getTangentForOffset(
                start + (end - start) * fraction,
              )!;
              final normal =
                  Offset(-probe.vector.dy, probe.vector.dx) /
                  probe.vector.distance;
              for (final epsilon in [.25, .05, .01, .002, .0002]) {
                final plus = dependencies.any(
                  (source) =>
                      source.path.contains(probe.position + normal * epsilon),
                );
                final minus = dependencies.any(
                  (source) =>
                      source.path.contains(probe.position - normal * epsilon),
                );
                if (plus != minus) consistent = false;
              }
            }
            if (consistent) {
              degenerate++;
              return;
            }
          }
          if (depth < 20) {
            sample(start, middleDistance, depth + 1);
            sample(middleDistance, end, depth + 1);
            return;
          }
          throw StateError('Ambiguous terrain boundary at $midpoint');
        }
        if (plusLand) outward = -outward;
        edges.add((
          a: first.$2,
          b: last.$2,
          outward: outward,
          sample: boundaryPoint,
          contour: contourKey,
          start: clippedStart,
          end: clippedEnd,
        ));
      }

      for (var start = 0.0; start < metric.length;) {
        final end = math.min(start + 5, metric.length);
        sample(start, end, 0);
        start = end;
      }
    }
    return (
      PreparedTerrainChunk(core, mask, List.unmodifiable(edges)),
      degenerate,
    );
  }

  /// Rebuilds only neighboring regions on an ambiguous stitch, up to 1024².
  PreparedTerrainStitched prepareStitched(
    Iterable<PreparedTerrainSource> input,
  ) {
    _trialBudget = trialSampleLimit;
    try {
      return _prepareStitchedBudgeted(input);
    } finally {
      _trialBudget = null;
    }
  }

  PreparedTerrainStitched _prepareStitchedBudgeted(
    Iterable<PreparedTerrainSource> input,
  ) {
    final sources = input.toList(growable: false);
    final terrain = prepare(sources);
    final regions = terrain.chunks.values.toList();
    final clock = Stopwatch()..start();
    var merged = 0;
    var reusedMerged = 0;
    final nextMerged = <Rect, _CachedChunk>{};
    while (true) {
      try {
        final contours = stitchPreparedTerrainShore(
          regions.expand((region) => region.shore),
        );
        _merged = nextMerged;
        return PreparedTerrainStitched(
          terrain,
          contours,
          List.unmodifiable(regions),
          merged,
          clock.elapsedMicroseconds,
          reusedMerged,
        );
      } on TerrainStitchFailure catch (failure) {
        final nearby = regions
            .where(
              (region) => region.core.inflate(.001).contains(failure.point),
            )
            .toList();
        if (nearby.length < 2) {
          throw StateError(
            '$failure; merged=$merged; nearby=${nearby.map((region) => region.core).toList()}',
          );
        }
        var bounds = nearby.first.core;
        for (final region in nearby.skip(1)) {
          bounds = bounds.expandToInclude(region.core);
        }
        var changed = true;
        while (changed) {
          changed = false;
          for (final region in regions) {
            if (!nearby.contains(region) && region.core.overlaps(bounds)) {
              nearby.add(region);
              bounds = bounds.expandToInclude(region.core);
              changed = true;
            }
          }
        }
        if (bounds.width > 1024 || bounds.height > 1024) rethrow;
        final dependencies = sources
            .where((source) => source.bounds.overlaps(bounds.inflate(halo)))
            .toList(growable: false);
        final previous = _merged[bounds];
        final _CachedChunk entry;
        if (previous != null && _sameSources(previous.sources, dependencies)) {
          entry = previous;
          reusedMerged++;
        } else {
          entry = _CachedChunk(
            dependencies,
            _buildRegion(bounds, dependencies, (0, 0)).$1,
          );
        }
        nextMerged[bounds] = entry;
        _merged[bounds] = entry;
        if (_merged.length > 128) _merged.remove(_merged.keys.first);
        regions.removeWhere(nearby.contains);
        regions.add(entry.chunk);
        merged++;
      }
    }
  }

  PreparedTerrain prepare(Iterable<PreparedTerrainSource> sources) {
    lastStats = null;
    final timer = Stopwatch()..start();
    final all = sources.toList(growable: false);
    if (all.map((source) => source.key).toSet().length != all.length) {
      throw ArgumentError('Terrain source keys must be unique');
    }
    final coordinates = <(int, int)>{};
    for (final source in all) {
      if (source.bounds.isEmpty) continue;
      for (
        var y = (source.bounds.top / chunkSize).floor();
        y <= (source.bounds.bottom / chunkSize).ceil() - 1;
        y++
      ) {
        for (
          var x = (source.bounds.left / chunkSize).floor();
          x <= (source.bounds.right / chunkSize).ceil() - 1;
          x++
        ) {
          coordinates.add((x, y));
        }
      }
    }
    _chunks.removeWhere((key, _) => !coordinates.contains(key));
    _failedRegions.removeWhere((key, _) => !coordinates.contains(key));
    final next = <(int, int), _CachedChunk>{};
    var reused = 0;
    var degenerate = 0;
    for (final coordinate in coordinates) {
      final core = Rect.fromLTWH(
        coordinate.$1 * chunkSize,
        coordinate.$2 * chunkSize,
        chunkSize,
        chunkSize,
      );
      final neighborhood = core.inflate(halo);
      final dependencies = all
          .where((source) => source.bounds.overlaps(neighborhood))
          .toList(growable: false);
      final previous = _chunks[coordinate];
      final same =
          previous != null && _sameSources(previous.sources, dependencies);
      if (same) {
        next[coordinate] = previous;
        reused++;
      } else {
        final failed = _failedRegions[coordinate];
        if (failed != null && _sameSources(failed.$1, dependencies)) {
          throw StateError('Previously failed terrain region: ${failed.$2}');
        }
        try {
          final built = _buildRegion(core, dependencies, coordinate);
          degenerate += built.$2;
          next[coordinate] = _CachedChunk(dependencies, built.$1);
          // Successful immutable regions survive a later abort, but are never
          // published until all regions have completed.
          _chunks[coordinate] = next[coordinate]!;
          _failedRegions.remove(coordinate);
        } on StateError catch (error) {
          if (!error.message.toString().contains('trial exceeded')) {
            _failedRegions[coordinate] = (
              List.unmodifiable(dependencies),
              error.toString(),
            );
          }
          rethrow;
        }
      }
    }
    _chunks = next;
    final coverage = Path()..fillType = PathFillType.evenOdd;
    for (final entry in next.values) {
      coverage.addPath(entry.chunk.mask, Offset.zero);
    }
    final stats = PreparedTerrainStats(
      next.length - reused,
      reused,
      timer.elapsedMicroseconds,
      degenerate,
    );
    lastStats = stats;
    return PreparedTerrain(
      Map.unmodifiable(next.map((key, value) => MapEntry(key, value.chunk))),
      coverage,
      stats,
    );
  }
}

(Offset, Offset)? _clipSegment(Offset a, Offset b, Rect rect) {
  final d = b - a;
  var low = 0.0, high = 1.0;
  bool clip(double p, double q) {
    if (p == 0) return q >= 0;
    final t = q / p;
    if (p < 0) {
      if (t > high) return false;
      low = math.max(low, t);
    } else {
      if (t < low) return false;
      high = math.min(high, t);
    }
    return true;
  }

  if (!clip(-d.dx, a.dx - rect.left) ||
      !clip(d.dx, rect.right - a.dx) ||
      !clip(-d.dy, a.dy - rect.top) ||
      !clip(d.dy, rect.bottom - a.dy)) {
    return null;
  }
  return (a + d * low, a + d * high);
}

(double, Offset) _crossing(
  PathMetric metric,
  double start,
  double end,
  Offset a,
  Offset b,
  Offset clipped,
  Rect core,
) {
  if ((clipped - a).distance < 1e-7) return (start, a);
  if ((clipped - b).distance < 1e-7) return (end, b);
  for (final (vertical, line) in [
    (true, core.left),
    (true, core.right),
    (false, core.top),
    (false, core.bottom),
  ]) {
    final target = vertical ? clipped.dx : clipped.dy;
    final from = vertical ? a.dx : a.dy;
    final to = vertical ? b.dx : b.dy;
    if ((target - line).abs() > .0001 || (from - line) * (to - line) > 0) {
      continue;
    }
    var lo = start, hi = end;
    for (var i = 0; i < 26; i++) {
      final mid = (lo + hi) / 2;
      final point = metric.getTangentForOffset(mid)!.position;
      final value = vertical ? point.dx : point.dy;
      if ((value < line) == (from < line)) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final distance = (lo + hi) / 2;
    final point = metric.getTangentForOffset(distance)!.position;
    return (
      distance,
      vertical ? Offset(line, point.dy) : Offset(point.dx, line),
    );
  }
  throw StateError('Cannot locate terrain chunk crossing at $clipped');
}

class TerrainStitchFailure implements Exception {
  const TerrainStitchFailure(this.point, this.candidates, this.nearest);
  final Offset point;
  final int candidates;
  final double nearest;
  @override
  String toString() =>
      'Terrain stitch failed at $point ($candidates candidates, nearest $nearest)';
}

class PreparedTerrainStitched {
  const PreparedTerrainStitched(
    this.terrain,
    this.contours,
    this.regions,
    this.mergedRegions,
    this.fallbackDurationUs,
    this.reusedMergedRegions,
  );
  final PreparedTerrain terrain;
  final List<List<PreparedTerrainEdge>> contours;
  final List<PreparedTerrainChunk> regions;
  final int mergedRegions;
  final int fallbackDurationUs;
  final int reusedMergedRegions;
}

/// Stitches the already prepared segments; rejects gaps or junctions rather than
/// silently inventing shoreline. The returned UV distances start per contour.
List<List<PreparedTerrainEdge>> stitchPreparedTerrainShore(
  Iterable<PreparedTerrainEdge> source, {
  double tolerance = .0002,
}) {
  if (tolerance <= 0) throw ArgumentError.value(tolerance, 'tolerance');
  const seamTolerance = .01;
  bool canJoin(Offset a, Offset b) {
    final gap = (a - b).distance;
    if (gap <= tolerance) return true;
    if (gap > seamTolerance) return false;
    bool sharedPlane(double a, double b) {
      final line = (a / 128).round() * 128;
      return (a - line).abs() <= .002 && (b - line).abs() <= .002;
    }

    return sharedPlane(a.dx, b.dx) || sharedPlane(a.dy, b.dy);
  }

  final edges = source.toList(growable: false);
  final buckets = <(int, int), List<(int, bool)>>{};
  (int, int) bucket(Offset p) =>
      ((p.dx / seamTolerance).floor(), (p.dy / seamTolerance).floor());
  for (var i = 0; i < edges.length; i++) {
    (buckets[bucket(edges[i].a)] ??= []).add((i, false));
    (buckets[bucket(edges[i].b)] ??= []).add((i, true));
  }
  final order = List.generate(edges.length, (i) => i)
    ..sort((i, j) {
      Offset least(PreparedTerrainEdge edge) =>
          edge.a.dx < edge.b.dx ||
              edge.a.dx == edge.b.dx && edge.a.dy <= edge.b.dy
          ? edge.a
          : edge.b;
      final a = least(edges[i]), b = least(edges[j]);
      final x = a.dx.compareTo(b.dx);
      return x == 0 ? a.dy.compareTo(b.dy) : x;
    });
  final used = List.filled(edges.length, false);
  final contours = <List<PreparedTerrainEdge>>[];
  for (final seed in order) {
    if (used[seed]) continue;
    final first = edges[seed];
    final reverse =
        first.b.dx < first.a.dx ||
        first.b.dx == first.a.dx && first.b.dy < first.a.dy;
    final start = reverse ? first.b : first.a;
    var current = start;
    var index = seed;
    var flip = reverse;
    var distance = 0.0;
    final contour = <PreparedTerrainEdge>[];
    while (true) {
      final edge = edges[index];
      used[index] = true;
      final a = current;
      final rawEnd = flip ? edge.a : edge.b;
      final closes = contour.isNotEmpty && canJoin(rawEnd, start);
      final b = closes ? start : rawEnd;
      final end = distance + (edge.end - edge.start).abs();
      contour.add((
        a: a,
        b: b,
        outward: edge.outward,
        sample: edge.sample,
        contour: edge.contour,
        start: distance,
        end: end,
      ));
      distance = end;
      current = b;
      if (closes) break;
      final cell = bucket(current);
      final matches = <(int, bool)>[];
      for (var y = cell.$2 - 1; y <= cell.$2 + 1; y++) {
        for (var x = cell.$1 - 1; x <= cell.$1 + 1; x++) {
          for (final candidate in buckets[(x, y)] ?? <(int, bool)>[]) {
            if (used[candidate.$1]) continue;
            final other = candidate.$2
                ? edges[candidate.$1].b
                : edges[candidate.$1].a;
            final next = edges[candidate.$1];
            final offset = candidate.$2 ? next.end : next.start;
            final exit = flip ? edge.start : edge.end;
            final sameMetric =
                next.contour == edge.contour &&
                (offset - exit).abs() <= seamTolerance &&
                (other - current).distance <= seamTolerance;
            if (canJoin(other, current) || sameMetric) matches.add(candidate);
          }
        }
      }
      if (matches.length > 1) {
        final sameContour = matches
            .where((candidate) => edges[candidate.$1].contour == edge.contour)
            .toList();
        if (sameContour.isNotEmpty) {
          final exit = flip ? edge.start : edge.end;
          double metricGap((int, bool) candidate) {
            final next = edges[candidate.$1];
            return ((candidate.$2 ? next.end : next.start) - exit).abs();
          }

          sameContour.sort((a, b) => metricGap(a).compareTo(metricGap(b)));
          if (metricGap(sameContour.first) <= seamTolerance &&
              (sameContour.length == 1 ||
                  metricGap(sameContour[1]) - metricGap(sameContour.first) >
                      .00001)) {
            matches
              ..clear()
              ..add(sameContour.first);
          }
        }
      }
      if (matches.length > 1) {
        final previousDirection = b - a;
        double cross(Offset vector, Offset normal) =>
            vector.dx * normal.dy - vector.dy * normal.dx;
        final previousHand = cross(previousDirection, edge.outward);
        matches.removeWhere((candidate) {
          final nextEdge = edges[candidate.$1];
          final nextDirection = candidate.$2
              ? nextEdge.a - nextEdge.b
              : nextEdge.b - nextEdge.a;
          final nextHand = cross(nextDirection, nextEdge.outward);
          return previousHand * nextHand <= 0 ||
              edge.outward.dx * nextEdge.outward.dx +
                      edge.outward.dy * nextEdge.outward.dy <=
                  -.25;
        });
      }
      if (matches.length > 1) {
        double pointGap((int, bool) candidate) {
          final next = edges[candidate.$1];
          return ((candidate.$2 ? next.b : next.a) - current).distance;
        }

        matches.sort((a, b) => pointGap(a).compareTo(pointGap(b)));
        if (pointGap(matches[1]) - pointGap(matches.first) > tolerance) {
          matches.removeRange(1, matches.length);
        }
      }
      if (matches.length != 1) {
        var nearest = double.infinity;
        for (var i = 0; i < edges.length; i++) {
          if (used[i]) continue;
          nearest = math.min(
            nearest,
            math.min(
              (edges[i].a - current).distance,
              (edges[i].b - current).distance,
            ),
          );
        }
        throw TerrainStitchFailure(current, matches.length, nearest);
      }
      index = matches.single.$1;
      flip = matches.single.$2;
    }
    contours.add(List.unmodifiable(contour));
  }
  return List.unmodifiable(contours);
}
