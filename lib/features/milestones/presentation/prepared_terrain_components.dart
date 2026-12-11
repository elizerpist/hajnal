import 'dart:math' as math;
import 'dart:ui';

import '../../../core/world_bounds_index.dart';
import 'prepared_terrain.dart';
import 'dusk_shore_geometry.dart';

typedef TerrainDrawKey = (Offset, Offset, Offset, double, double);
TerrainDrawKey _drawKey(PreparedTerrainEdge e) =>
    (e.a, e.b, e.outward, e.start, e.end);

/// One conservative connected set of dry sources; mask and shore share a union.
class PreparedTerrainComponent {
  PreparedTerrainComponent(
    this.sources,
    this.mask,
    this.shore,
    this.bounds,
    this.fallbackReason,
    this.prepareUs,
    this.chunkStats,
    Map<TerrainDrawKey, DuskShoreEdge> priorDraws,
  ) {
    _drawEdges = List.unmodifiable([
      for (final e in shore)
        priorDraws[_drawKey(e)] ??
            (a: e.a, b: e.b, outward: e.outward, start: e.start, end: e.end),
    ]);
    _visibleEdges = WorldBoundsIndex(
      _drawEdges,
      (edge) => Rect.fromPoints(edge.a, edge.b).inflate(.001),
    );
  }
  final List<PreparedTerrainSource> sources;
  final Path mask;
  final List<PreparedTerrainEdge> shore;
  final Rect bounds;
  final String? fallbackReason;
  final int prepareUs;
  final PreparedTerrainStats? chunkStats;
  late final List<DuskShoreEdge> _drawEdges;
  late final WorldBoundsIndex<DuskShoreEdge> _visibleEdges;
}

class PreparedTerrainComponents {
  PreparedTerrainComponents(
    this.components,
    this.coverage,
    this.touchedEdges,
    this.reusedEdges,
    this.rebuiltComponents,
    this.durationUs,
    this.touchedChunks,
    this.reusedChunks,
    this.fallbackUs,
    this.fallbackReasons,
    this.chunkCountsComplete,
  );
  final List<PreparedTerrainComponent> components;
  final Path coverage;
  final int touchedEdges, reusedEdges, rebuiltComponents, durationUs;
  final int touchedChunks, reusedChunks;
  final int fallbackUs;
  final List<String> fallbackReasons;
  final bool chunkCountsComplete;

  /// Resolve conservative visible edges before paint; world units are pixels.
  List<DuskShoreEdge> visibleShore(Rect worldBounds) {
    final selected = <DuskShoreEdge>[];
    for (final component in components) {
      if (!component.bounds.overlaps(worldBounds)) continue;
      selected.addAll(component._visibleEdges.visible(worldBounds));
    }
    return selected;
  }
}

/// Conservative source-bounds components are rebuilt independently. Identity
/// is retained only when every source key, path and bounds is unchanged.
class PreparedTerrainComponentCache {
  List<PreparedTerrainComponent> _previous = [];
  final List<List<PreparedTerrainSource>> _failedTrials = [];
  final Map<Object, PreparedTerrainCache> _chunkCaches = {};
  final Map<(PreparedTerrainChunk, Offset, Offset), Offset> _legacyNormals = {};
  Map<TerrainDrawKey, DuskShoreEdge> _drawCache = {};

  PreparedTerrainComponents prepare(
    Iterable<PreparedTerrainSource> input, {
    void Function(Map<String, Object?>)? onDecision,
  }) {
    final timer = Stopwatch()..start();
    final sources = input.toList(growable: false);
    const cellSize = 256.0;
    final cells = <(int, int), List<int>>{};
    Iterable<(int, int)> cellKeys(Rect bounds) sync* {
      final expanded = bounds.inflate(.0002);
      for (
        var y = (expanded.top / cellSize).floor();
        y <= (expanded.bottom / cellSize).floor();
        y++
      ) {
        for (
          var x = (expanded.left / cellSize).floor();
          x <= (expanded.right / cellSize).floor();
          x++
        ) {
          yield (x, y);
        }
      }
    }

    for (var i = 0; i < sources.length; i++) {
      for (final cell in cellKeys(sources[i].bounds)) {
        (cells[cell] ??= []).add(i);
      }
    }
    final pending = List.generate(sources.length, (index) => index).toSet();
    final groups = <List<PreparedTerrainSource>>[];
    while (pending.isNotEmpty) {
      final queue = <int>[pending.first];
      pending.remove(queue.first);
      final indexes = <int>[];
      for (var i = 0; i < queue.length; i++) {
        final current = queue[i];
        indexes.add(current);
        for (final cell in cellKeys(sources[current].bounds)) {
          for (final other in cells[cell]!) {
            if (pending.contains(other) &&
                sources[current].bounds
                    .inflate(.0002)
                    .overlaps(sources[other].bounds.inflate(.0002))) {
              pending.remove(other);
              queue.add(other);
            }
          }
        }
      }
      indexes.sort();
      groups.add([for (final index in indexes) sources[index]]);
    }
    final mismatches = <String>{};
    bool matches(
      PreparedTerrainComponent prior,
      List<PreparedTerrainSource> group,
    ) {
      if (prior.sources.length != group.length) {
        if (onDecision != null) mismatches.add('source_count');
        return false;
      }
      var same = true;
      for (var i = 0; i < group.length; i++) {
        final key = prior.sources[i].key == group[i].key;
        final path = identical(prior.sources[i].path, group[i].path);
        final bounds = prior.sources[i].bounds == group[i].bounds;
        final forest = prior.sources[i].forest == group[i].forest;
        if (key && path && bounds && forest) continue;
        same = false;
        if (onDecision == null) return false;
        if (!key) mismatches.add('source_key_or_order');
        if (key && !path) mismatches.add('path_identity');
        if (key && !bounds) mismatches.add('bounds');
        if (key && !forest) mismatches.add('source_type');
      }
      return same;
    }

    final components = <PreparedTerrainComponent>[];
    final nextDraws = <TerrainDrawKey, DuskShoreEdge>{};
    var touched = 0, reused = 0, rebuilt = 0;
    var touchedChunks = 0, reusedChunks = 0, fallbackUs = 0;
    final fallbackReasons = <String>[];
    var chunkCountsComplete = true;
    // Skia boolean results use even-odd fill; components have disjoint
    // bounds, so their paths can share that fill rule without canceling.
    final coverage = Path()..fillType = PathFillType.evenOdd;
    for (final group in groups) {
      mismatches.clear();
      PreparedTerrainComponent? component;
      for (final prior in _previous) {
        if (matches(prior, group)) {
          component = prior;
          break;
        }
      }
      if (component == null) {
        final groupKeys = {for (final source in group) source.key};
        final related = _previous
            .where(
              (prior) =>
                  prior.sources.any((source) => groupKeys.contains(source.key)),
            )
            .toList();
        final prior = related.length == 1 ? related.single : null;
        final priorKeys = {
          if (prior != null)
            for (final source in prior.sources) source.key,
        };
        final relatedGroups = prior == null
            ? 0
            : groups
                  .where(
                    (candidate) => candidate.any(
                      (source) => priorKeys.contains(source.key),
                    ),
                  )
                  .length;
        final overlap = group
            .where((source) => priorKeys.contains(source.key))
            .length;
        final reuseFallback =
            prior != null &&
            prior.fallbackReason != null &&
            relatedGroups == 1 &&
            overlap * 4 >= math.max(prior.sources.length, group.length) * 3;
        component = _build(
          group,
          reuseFallback: reuseFallback,
          onDecision: onDecision == null
              ? null
              : (data) {
                  onDecision({
                    'action': 'rebuild',
                    'sources': group.length,
                    'comparison': mismatches.toList(growable: false),
                    'same_source_keys':
                        prior != null &&
                        prior.sources.length == group.length &&
                        overlap == group.length,
                    'source_order_changed':
                        mismatches.contains('source_key_or_order') &&
                        prior != null &&
                        prior.sources.length == group.length &&
                        overlap == group.length,
                    ...data,
                  });
                },
        );
        rebuilt++;
        if (component.fallbackReason != null) {
          fallbackUs += component.prepareUs;
          fallbackReasons.add(component.fallbackReason!);
        }
        touchedChunks += component.chunkStats?.touchedChunks ?? 0;
        reusedChunks += component.chunkStats?.reusedChunks ?? 0;
      } else {
        onDecision?.call({
          'action': 'exact_hit',
          'sources': group.length,
          'ordered_keys_paths_bounds_types': true,
          'fallback_trial': 'none',
          'edges': component.shore.length,
        });
        reusedChunks +=
            (component.chunkStats?.touchedChunks ?? 0) +
            (component.chunkStats?.reusedChunks ?? 0);
      }
      for (var i = 0; i < component.shore.length; i++) {
        final key = _drawKey(component.shore[i]);
        if (_drawCache.containsKey(key)) {
          reused++;
        } else {
          touched++;
        }
        nextDraws[key] = component._drawEdges[i];
      }
      if (component.chunkStats == null) chunkCountsComplete = false;
      components.add(component);
      coverage.addPath(component.mask, Offset.zero);
    }
    _previous = components;
    _drawCache = nextDraws;
    final activeKeys = {for (final group in groups) group.first.key};
    _chunkCaches.removeWhere((key, _) => !activeKeys.contains(key));
    return PreparedTerrainComponents(
      List.unmodifiable(components),
      coverage,
      touched,
      reused,
      rebuilt,
      timer.elapsedMicroseconds,
      touchedChunks,
      reusedChunks,
      fallbackUs,
      List.unmodifiable(fallbackReasons),
      chunkCountsComplete,
    );
  }

  PreparedTerrainComponent _build(
    List<PreparedTerrainSource> sources, {
    required bool reuseFallback,
    void Function(Map<String, Object?>)? onDecision,
  }) {
    final timer = Stopwatch()..start();
    var bounds = sources.first.bounds;
    for (final source in sources.skip(1)) {
      bounds = bounds.expandToInclude(source.bounds);
    }
    // Match DuskSurface's ordered forest aggregation followed by extra land.
    final forest = Path();
    var extra = Path();
    for (final source in sources) {
      if (source.forest) {
        forest.addPath(source.path, Offset.zero);
      } else {
        extra = Path.combine(PathOperation.union, extra, source.path);
      }
    }
    final path = Path.combine(PathOperation.union, forest, extra);
    final sourceKeys = {for (final source in sources) source.key};
    PreparedTerrainComponent? closest;
    var greatestOverlap = 0;
    for (final prior in _previous) {
      final overlap = prior.sources
          .where((source) => sourceKeys.contains(source.key))
          .length;
      if (overlap > greatestOverlap) {
        closest = prior;
        greatestOverlap = overlap;
      }
    }
    final key = sources.first.key;
    var chunks = _chunkCaches[key];
    if (chunks == null && closest != null) {
      chunks = _chunkCaches.remove(closest.sources.first.key);
    }
    chunks ??= PreparedTerrainCache();
    _chunkCaches[key] = chunks;
    String? fallback;
    final knownFailure = _failedTrials.any(
      (prior) =>
          prior.length == sources.length &&
          List.generate(sources.length, (i) => i).every(
            (i) =>
                prior[i].key == sources[i].key &&
                identical(prior[i].path, sources[i].path) &&
                prior[i].bounds == sources[i].bounds &&
                prior[i].forest == sources[i].forest,
          ),
    );
    try {
      if (knownFailure || reuseFallback) {
        chunks.lastStats = null;
        throw StateError(
          knownFailure
              ? 'Terrain chunk trial skipped: previously failed identical sources'
              : 'Terrain chunk trial skipped: previous connected component fallback',
        );
      }
      final stitched = chunks.prepareStitched(sources);
      final anchored = _anchorContours(path, stitched.contours, bounds, {
        for (final region in stitched.regions) region.core: region,
      }, _legacyNormals);
      if (_legacyNormals.length > 50000) _legacyNormals.clear();
      onDecision?.call({
        'fallback_trial': 'stitched',
        'terrain_us': timer.elapsedMicroseconds,
        'edges': anchored.length,
      });
      return PreparedTerrainComponent(
        List.unmodifiable(sources),
        stitched.terrain.coverage,
        anchored,
        bounds,
        null,
        timer.elapsedMicroseconds,
        chunks.lastStats,
        _drawCache,
      );
    } on TerrainStitchFailure catch (error) {
      fallback = error.toString();
    } on StateError catch (error) {
      fallback = error.toString();
    }
    if (!knownFailure && !reuseFallback) {
      _failedTrials.add(List.unmodifiable(sources));
      if (_failedTrials.length > 8) _failedTrials.removeAt(0);
    }
    final legacy =
        _retainedPhaseShore(path, closest, sources) ?? sampleDuskShore(path);
    var contourIndex = -1;
    final shore = <PreparedTerrainEdge>[];
    for (final edge in legacy) {
      if (edge.start == 0 || contourIndex < 0) contourIndex++;
      shore.add((
        a: edge.a,
        b: edge.b,
        outward: edge.outward,
        sample: (edge.a + edge.b) / 2,
        contour: (bounds, contourIndex),
        start: edge.start,
        end: edge.end,
      ));
    }
    onDecision?.call({
      'fallback_trial': knownFailure
          ? 'skip_identical_failure'
          : reuseFallback
          ? 'skip_predecessor_failure'
          : 'first_failure',
      'fallback_reason': fallback,
      'terrain_us': timer.elapsedMicroseconds,
      'edges': shore.length,
      'fallback_builds': 1,
    });
    return PreparedTerrainComponent(
      List.unmodifiable(sources),
      path,
      List.unmodifiable(shore),
      bounds,
      fallback,
      timer.elapsedMicroseconds,
      chunks.lastStats,
      _drawCache,
    );
  }
}

/// Preserve the original component contour's UV origin and traversal direction.
/// If an anchor cannot be placed on the sampled boundary, use the exact legacy
/// contour fallback instead of inventing a UV phase.
List<PreparedTerrainEdge> _anchorContours(
  Path path,
  List<List<PreparedTerrainEdge>> stitched,
  Rect bounds,
  Map<Rect, PreparedTerrainChunk> regions,
  Map<(PreparedTerrainChunk, Offset, Offset), Offset> normalCache,
) {
  final unused = List.generate(stitched.length, (i) => i).toSet();
  final result = <PreparedTerrainEdge>[];
  var contourIndex = 0;
  for (final metric in path.computeMetrics()) {
    final anchor = metric.getTangentForOffset(0)!;
    var bestDistance = double.infinity;
    var bestContour = -1, bestEdge = -1;
    var bestFraction = 0.0;
    for (final index in unused) {
      final edges = stitched[index];
      for (var i = 0; i < edges.length; i++) {
        final edge = edges[i];
        final d = edge.b - edge.a;
        if (d.distanceSquared <= 1e-18) continue;
        final t =
            (((anchor.position.dx - edge.a.dx) * d.dx +
                        (anchor.position.dy - edge.a.dy) * d.dy) /
                    d.distanceSquared)
                .clamp(0.0, 1.0);
        final distance = (edge.a + d * t - anchor.position).distance;
        if (distance < bestDistance) {
          bestDistance = distance;
          bestContour = index;
          bestEdge = i;
          bestFraction = t;
        }
      }
    }
    if (bestContour < 0 || bestDistance > .002) {
      throw StateError(
        'Cannot match legacy component contour anchor: $bestDistance',
      );
    }
    unused.remove(bestContour);
    var edges = stitched[bestContour];
    var selected = edges[bestEdge];
    final direction = selected.b - selected.a;
    final dot =
        direction.dx * anchor.vector.dx + direction.dy * anchor.vector.dy;
    if (dot.abs() <= 1e-9) {
      throw StateError('Ambiguous component contour direction');
    }
    if (dot < 0) {
      edges = [
        for (final edge in edges.reversed)
          (
            a: edge.b,
            b: edge.a,
            outward: edge.outward,
            sample: edge.sample,
            contour: edge.contour,
            start: edge.start,
            end: edge.end,
          ),
      ];
      bestEdge = edges.length - 1 - bestEdge;
      bestFraction = 1 - bestFraction;
      selected = edges[bestEdge];
    }
    final split = selected.a + (selected.b - selected.a) * bestFraction;
    final pieces = <(PreparedTerrainEdge, Offset, Offset, double)>[];
    final length = (selected.end - selected.start).abs();
    if (bestFraction < 1 - 1e-9) {
      pieces.add((selected, split, selected.b, length * (1 - bestFraction)));
    }
    for (var i = 1; i < edges.length; i++) {
      final edge = edges[(bestEdge + i) % edges.length];
      pieces.add((edge, edge.a, edge.b, (edge.end - edge.start).abs()));
    }
    if (bestFraction > 1e-9) {
      pieces.add((selected, selected.a, split, length * bestFraction));
    }
    var distance = 0.0;
    for (final (edge, a, b, length) in pieces) {
      final region = regions[edge.contour.$1];
      if (region == null) {
        throw StateError('Missing shoreline region for normal');
      }
      var consumed = 0.0;
      while (consumed < length - 1e-9) {
        final absolute = distance + consumed;
        final boundary = (absolute / 5).floor() * 5 + 5;
        final end = math.min(length, consumed + boundary - absolute);
        if (end <= consumed + 1e-9) {
          throw StateError('Cannot split shoreline UV');
        }
        final normalStart = (absolute / 5).floor() * 5.0;
        final normalEnd = math.min(normalStart + 5, metric.length);
        final legacyA = metric
            .getTangentForOffset(normalStart.clamp(0, metric.length))!
            .position;
        final legacyB = metric.getTangentForOffset(normalEnd)!.position;
        final key = (region, legacyA, legacyB);
        final outward = normalCache.putIfAbsent(key, () {
          final d = legacyB - legacyA;
          if (d.distance <= 1e-9) {
            throw StateError('Ambiguous legacy shore normal');
          }
          return duskShoreOutward(path, legacyA, legacyB);
        });
        final p = length <= 1e-9 ? a : a + (b - a) * (consumed / length);
        final q = length <= 1e-9 ? b : a + (b - a) * (end / length);
        result.add((
          a: p,
          b: q,
          outward: outward,
          sample: edge.sample,
          contour: (bounds, contourIndex),
          start: absolute,
          end: distance + end,
        ));
        consumed = end;
      }
      distance += length;
    }
    contourIndex++;
  }
  if (unused.isNotEmpty) {
    throw StateError('Unmatched stitched component contours');
  }
  return List.unmodifiable(result);
}

// Retain a surviving contour phase across an edit. Single-contour only:
// split and merged contours take the canonical sampler instead.
List<DuskShoreEdge>? _retainedPhaseShore(
  Path path,
  PreparedTerrainComponent? prior,
  List<PreparedTerrainSource> sources,
) {
  if (prior == null || prior.fallbackReason == null || prior.shore.isEmpty) {
    return null;
  }
  if (prior.shore.any((e) => e.contour != prior.shore.first.contour)) {
    return null;
  }
  final metrics = path.computeMetrics().toList();
  if (metrics.length != 1 || !metrics.single.isClosed) return null;
  final oldByKey = {for (final s in prior.sources) s.key: s};
  final newByKey = {for (final s in sources) s.key: s};
  final changed = <Rect>[];
  for (final s in prior.sources) {
    final other = newByKey[s.key];
    if (other == null || !identical(s.path, other.path)) changed.add(s.bounds);
  }
  for (final s in sources) {
    final other = oldByKey[s.key];
    if (other == null || !identical(s.path, other.path)) changed.add(s.bounds);
  }
  if (changed.isEmpty) return null;
  // Stay outside the dependency halo. This also keeps the new phase seam
  // near the edit instead of introducing a discontinuity in a distant span.
  PreparedTerrainEdge? anchor;
  var nearest = double.infinity;
  for (final edge in prior.shore) {
    final p = edge.a;
    var distance = double.infinity;
    for (final rect in changed) {
      final dx = math.max(math.max(rect.left - p.dx, 0), p.dx - rect.right);
      final dy = math.max(math.max(rect.top - p.dy, 0), p.dy - rect.bottom);
      distance = math.min(distance, math.sqrt(dx * dx + dy * dy));
    }
    if (distance >= 128 && distance < nearest) {
      nearest = distance;
      anchor = edge;
      // Preserve the original seam when it survived the changed halo.
      if (identical(edge, prior.shore.first)) break;
    }
  }
  if (anchor == null) return null;
  final metric = metrics.single;
  // Probe a bounded set of coarse intervals and refine only their local
  // minima. Ambiguous or non-unimodal contours fall back to canonical UVs.
  final candidates = <(double, double)>[];
  for (var d = 0.0; d < metric.length; d += 32) {
    final point = metric.getTangentForOffset(d)!.position;
    candidates.add(((point - anchor.a).distanceSquared, d));
  }
  final endPoint = metric.getTangentForOffset(metric.length)!.position;
  candidates.add(((endPoint - anchor.a).distanceSquared, metric.length));
  candidates.sort((a, b) => a.$1.compareTo(b.$1));
  var offset = 0.0, bestDistance = double.infinity;
  for (final candidate in candidates.take(5)) {
    final begin = math.max(0.0, candidate.$2 - 16);
    final end = math.min(metric.length, candidate.$2 + 16);
    for (var interval = begin; interval < end; interval += 8) {
      var lo = interval, hi = math.min(end, interval + 8);
      for (var i = 0; i < 22; i++) {
        final a = lo + (hi - lo) / 3, b = hi - (hi - lo) / 3;
        final da = (metric.getTangentForOffset(a)!.position - anchor.a)
            .distanceSquared;
        final db = (metric.getTangentForOffset(b)!.position - anchor.a)
            .distanceSquared;
        if (da < db) {
          hi = b;
        } else {
          lo = a;
        }
      }
      final distanceAlong = (lo + hi) / 2;
      final distance =
          (metric.getTangentForOffset(distanceAlong)!.position - anchor.a)
              .distanceSquared;
      if (distance < bestDistance) {
        bestDistance = distance;
        offset = distanceAlong;
      }
    }
  }
  final tangent = metric.getTangentForOffset(offset)!;
  if ((tangent.position - anchor.a).distance > .001 ||
      tangent.vector.dx * (anchor.b - anchor.a).dx +
              tangent.vector.dy * (anchor.b - anchor.a).dy <=
          0) {
    return null;
  }
  final firstPoint = metric.getTangentForOffset(offset)!.position;
  Offset point(double distance) => distance == metric.length
      ? firstPoint
      : metric
            .getTangentForOffset((offset + distance) % metric.length)!
            .position;
  final result = <DuskShoreEdge>[];
  final previous = {for (final edge in prior.shore) edge.start: edge};
  var distance = 0.0;
  var a = point(0);
  while (distance < metric.length) {
    final end = math.min(distance + 5, metric.length);
    final b = point(end);
    final direction = b - a;
    if (direction.distance > 1e-6) {
      final old = previous[anchor.start + distance];
      final area = Rect.fromPoints(a, b).inflate(128);
      final outward =
          old != null &&
              old.end == anchor.start + end &&
              (a - old.a).distance <= .001 &&
              (b - old.b).distance <= .001 &&
              !changed.any((rect) => rect.overlaps(area))
          ? old.outward
          : duskShoreOutward(path, a, b);
      result.add((
        a: a,
        b: b,
        outward: outward,
        start: anchor.start + distance,
        end: anchor.start + end,
      ));
    }
    a = b;
    distance = end;
  }
  // Snap only spans whose entire dependency halo is unchanged. Apply each
  // endpoint to both adjacent edges so the mesh stays closed and watertight.
  final snapped = <Offset, Offset>{};
  final matched = <double, PreparedTerrainEdge>{};
  for (final edge in result) {
    final old = previous[edge.start];
    if (old == null ||
        edge.end != old.end ||
        (edge.a - old.a).distance > .001 ||
        (edge.b - old.b).distance > .001 ||
        edge.outward.dx * old.outward.dx + edge.outward.dy * old.outward.dy <
            .9999) {
      continue;
    }
    final area = Rect.fromPoints(edge.a, edge.b).inflate(128);
    if (changed.any((rect) => rect.overlaps(area))) continue;
    if ((snapped[edge.a] != null && snapped[edge.a] != old.a) ||
        (snapped[edge.b] != null && snapped[edge.b] != old.b)) {
      continue;
    }
    snapped[edge.a] = old.a;
    snapped[edge.b] = old.b;
    matched[edge.start] = old;
  }
  final snappedResult = List<DuskShoreEdge>.unmodifiable([
    for (final edge in result)
      (() {
        final a = snapped[edge.a] ?? edge.a;
        final b = snapped[edge.b] ?? edge.b;
        final old = matched[edge.start];
        if (old != null && a == old.a && b == old.b) {
          return (
            a: old.a,
            b: old.b,
            outward: old.outward,
            start: old.start,
            end: old.end,
          );
        }
        final direction = b - a;
        final outward = a == edge.a && b == edge.b
            ? edge.outward
            : direction.distance > 1e-6
            ? duskShoreOutward(path, a, b)
            : edge.outward;
        return (a: a, b: b, outward: outward, start: edge.start, end: edge.end);
      })(),
  ]);
  return snappedResult;
}
