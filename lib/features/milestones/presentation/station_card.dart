import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import 'board_metrics.dart';

class StationCardSpec {
  const StationCardSpec(
    this.key,
    this.pin,
    this.asset,
    this.active,
    this.label, {
    this.mediaKey,
  });
  final String key, asset, label;
  final Offset pin;
  final bool active;
  final String? mediaKey;
  (String, String?) get identity => (key, mediaKey);
}

class StationCardPlacement {
  const StationCardPlacement(this.spec, this.visual, this.hit);
  final StationCardSpec spec;
  final Rect visual, hit;
}

/// Per-call opt-in work counters; no timing, persistence or global state.
class StationCardLayoutMetrics {
  int cacheHits = 0, layouts = 0, resolvedGroups = 0, retainedGroups = 0;
  int nearbyCandidates = 0, fallbackCandidates = 0, layoutAttempts = 0;
  int trialHitRects = 0, trialVisualRects = 0, trialPlacements = 0;
  int insideTests = 0, obstacleTests = 0, roadTests = 0;

  Map<String, int> toMap() => {
    'cacheHits': cacheHits,
    'layouts': layouts,
    'resolvedGroups': resolvedGroups,
    'retainedGroups': retainedGroups,
    'nearbyCandidates': nearbyCandidates,
    'fallbackCandidates': fallbackCandidates,
    'layoutAttempts': layoutAttempts,
    'trialHitRects': trialHitRects,
    'trialVisualRects': trialVisualRects,
    'trialPlacements': trialPlacements,
    'insideTests': insideTests,
    'obstacleTests': obstacleTests,
    'roadTests': roadTests,
  };
}

bool _cardOverlaps(
  Rect hit,
  Iterable<Rect> rectangles,
  StationCardLayoutMetrics? metrics, {
  bool road = false,
}) {
  if (metrics == null) return rectangles.any(hit.overlaps);
  for (final rectangle in rectangles) {
    if (road) {
      metrics.roadTests++;
    } else {
      metrics.obstacleTests++;
    }
    if (hit.overlaps(rectangle)) return true;
  }
  return false;
}

/// Retains geometry independently of reward availability and artwork state.
class StationCardLayoutCache {
  int layoutCount = 0;
  int resolvedGroups = 0;
  Object? _boundsKey;
  List<Rect> _obstacles = const [], _roads = const [];
  List<(String, String?, Offset)> _identities = const [];
  List<StationCardPlacement> _placements = const [];

  /// Last published visual and hit rectangles, with their projected pins.
  List<StationCardPlacement> get cachedPlacements =>
      List.unmodifiable(_placements);

  List<StationCardPlacement> resolve({
    required double side,
    Rect? viewport,
    required BorderRadius radius,
    required List<Rect> obstacles,
    required List<Rect> roads,
    required List<StationCardSpec> specs,
    StationCardLayoutMetrics? metrics,
  }) {
    final boundsKey = (side, viewport, radius);
    final identities = [
      for (final spec in specs) (spec.key, spec.mediaKey, spec.pin),
    ];
    if (_boundsKey != boundsKey ||
        !listEquals(_obstacles, obstacles) ||
        !listEquals(_roads, roads) ||
        !listEquals(_identities, identities)) {
      layoutCount++;
      if (metrics != null) metrics.layouts++;
      final bounds = viewport ?? Offset.zero & Size.square(side);
      final clip = radius.toRRect(bounds);
      bool inside(Rect rect) {
        if (metrics != null) metrics.insideTests++;
        return [
          rect.topLeft,
          rect.topRight,
          rect.bottomLeft,
          rect.bottomRight,
        ].every(clip.contains);
      }

      final groups = <String, List<StationCardSpec>>{};
      final oldGroups = <String, List<StationCardPlacement>>{};
      for (final spec in specs) {
        groups.putIfAbsent(spec.key, () => []).add(spec);
      }
      for (final card in _placements) {
        oldGroups.putIfAbsent(card.spec.key, () => []).add(card);
      }
      final retained = <StationCardPlacement>[];
      final needsLayout = <String>{...groups.keys};
      // Preserve unmoved valid groups before groups translated by camera motion.
      for (final moved in [false, true]) {
        for (final entry in groups.entries) {
          final old = oldGroups[entry.key];
          final group = entry.value;
          if (old == null ||
              old.length != group.length ||
              !listEquals(
                old.map((c) => c.spec.mediaKey).toList(),
                group.map((c) => c.mediaKey).toList(),
              )) {
            continue;
          }
          final delta = group.first.pin - old.first.spec.pin;
          if ((delta != Offset.zero) != moved) continue;
          final hits = [
            for (var i = 0; i < group.length; i++) old[i].hit.shift(delta),
          ];
          final invalid = hits.indexed.any((item) {
            final (index, hit) = item;
            final previouslyOnRoad = _cardOverlaps(
              old[index].hit,
              _roads,
              metrics,
              road: true,
            );
            return !inside(hit) ||
                _cardOverlaps(hit, obstacles, metrics) ||
                _cardOverlaps(
                  hit,
                  retained.map((other) => other.hit),
                  metrics,
                ) ||
                (!previouslyOnRoad &&
                    _cardOverlaps(hit, roads, metrics, road: true));
          });
          if (!invalid) {
            retained.addAll([
              for (var i = 0; i < group.length; i++)
                StationCardPlacement(
                  group[i],
                  old[i].visual.shift(delta),
                  hits[i],
                ),
            ]);
            if (metrics != null) metrics.trialPlacements += group.length;
            needsLayout.remove(entry.key);
            if (metrics != null) metrics.retainedGroups++;
          }
        }
      }
      resolvedGroups += needsLayout.length;
      if (metrics != null) metrics.resolvedGroups += needsLayout.length;
      final changed = _placeStationCards(
        side: side,
        viewport: viewport,
        radius: radius,
        obstacles: obstacles,
        roads: roads,
        specs: [
          for (final spec in specs)
            if (needsLayout.contains(spec.key)) spec,
        ],
        reserved: [for (final card in retained) card.hit],
        metrics: metrics,
      );
      final byIdentity = {
        for (final card in [...retained, ...changed]) card.spec.identity: card,
      };
      _boundsKey = boundsKey;
      _obstacles = List.of(obstacles);
      _roads = List.of(roads);
      _identities = identities;
      _placements = [for (final spec in specs) ?byIdentity[spec.identity]];
    } else {
      if (metrics != null) metrics.cacheHits++;
    }
    final byIdentity = {
      for (final card in _placements) card.spec.identity: card,
    };
    return [
      for (final spec in specs)
        if (byIdentity[spec.identity] case final card?)
          StationCardPlacement(spec, card.visual, card.hit),
    ];
  }
}

/// Each row advances outwards from its closest grid column.
class _CandidateRow {
  _CandidateRow(this.y, this.minX, this.maxIndex, this.pin) {
    left = ((pin.dx - minX) / 12).floor().clamp(-1, maxIndex);
    right = left + 1;
  }
  final double y, minX;
  final int maxIndex;
  final Offset pin;
  late int left, right;

  bool get empty => left < 0 && right > maxIndex;
  int get next {
    if (left < 0) return right;
    if (right > maxIndex) return left;
    final leftDistance = (minX + left * 12 - pin.dx).abs();
    final rightDistance = (minX + right * 12 - pin.dx).abs();
    return leftDistance <= rightDistance ? left : right;
  }

  Offset get point => Offset(minX + next * 12, y);
  void advance() {
    if (next == left) {
      left--;
    } else {
      right++;
    }
  }
}

/// Merge rows lazily by distance; equal distances use row/column order.
Iterable<Offset> _fallbackCandidates(Rect bounds, Offset pin) sync* {
  final minX = bounds.left + 24;
  final maxX = bounds.right - 24;
  final maxY = bounds.bottom - 24;
  if (maxX < minX || maxY < bounds.top + 24) return;
  final maxIndex = ((maxX - minX) / 12).floor();
  final heap = <_CandidateRow>[];
  int compare(_CandidateRow a, _CandidateRow b) {
    final ap = a.point, bp = b.point;
    final distance = (ap - pin).distanceSquared.compareTo(
      (bp - pin).distanceSquared,
    );
    if (distance != 0) return distance;
    final y = ap.dy.compareTo(bp.dy);
    return y != 0 ? y : ap.dx.compareTo(bp.dx);
  }

  void insert(_CandidateRow row) {
    heap.add(row);
    var i = heap.length - 1;
    while (i > 0) {
      final parent = (i - 1) ~/ 2;
      if (compare(heap[parent], row) <= 0) break;
      heap[i] = heap[parent];
      i = parent;
    }
    heap[i] = row;
  }

  for (var y = bounds.top + 24; y <= maxY; y += 12) {
    insert(_CandidateRow(y, minX, maxIndex, pin));
  }
  while (heap.isNotEmpty) {
    final row = heap.first;
    yield row.point;
    row.advance();
    if (row.empty) {
      final last = heap.removeLast();
      if (heap.isEmpty) break;
      heap[0] = last;
    }
    var i = 0;
    while (true) {
      final left = 2 * i + 1;
      if (left >= heap.length) break;
      final right = left + 1;
      final child = right < heap.length && compare(heap[right], heap[left]) < 0
          ? right
          : left;
      if (compare(heap[i], heap[child]) <= 0) break;
      final swap = heap[i];
      heap[i] = heap[child];
      heap[child] = swap;
      i = child;
    }
  }
}

/// The same rectangles drive placement, hit testing, and accessibility.
List<StationCardPlacement> placeStationCards({
  required double side,
  Rect? viewport,
  required BorderRadius radius,
  required List<Rect> obstacles,
  required List<Rect> roads,
  required List<StationCardSpec> specs,
  StationCardLayoutMetrics? metrics,
}) => _placeStationCards(
  side: side,
  viewport: viewport,
  radius: radius,
  obstacles: obstacles,
  roads: roads,
  specs: specs,
  reserved: const [],
  metrics: metrics,
);

List<StationCardPlacement> _placeStationCards({
  required double side,
  Rect? viewport,
  required BorderRadius radius,
  required List<Rect> obstacles,
  required List<Rect> roads,
  required List<StationCardSpec> specs,
  required List<Rect> reserved,
  StationCardLayoutMetrics? metrics,
}) {
  final result = <StationCardPlacement>[];
  final used = [...obstacles, ...reserved];
  final bounds = viewport ?? Offset.zero & Size.square(side);
  final clip = radius.toRRect(bounds);
  bool inside(Rect rect) {
    if (metrics != null) metrics.insideTests++;
    return [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ].every(clip.contains);
  }

  final groups = <String, List<StationCardSpec>>{};
  for (final spec in specs) {
    groups.putIfAbsent(spec.key, () => []).add(spec);
  }
  for (final group in groups.values) {
    final pin = group.first.pin;
    final count = group.length;
    final layouts = <List<Offset>>[
      [for (var i = 0; i < count; i++) Offset((i - (count - 1) / 2) * 48, 0)],
      if (count == 3) const [Offset(-24, -24), Offset(24, -24), Offset(0, 24)],
      if (count == 3) const [Offset(0, -24), Offset(-24, 24), Offset(24, 24)],
      if (count > 1 && count != 3)
        [for (var i = 0; i < count; i++) Offset(0, (i - (count - 1) / 2) * 48)],
    ];
    final nearby = <Offset>[
      pin + const Offset(0, -27),
      pin + const Offset(27, -27),
      pin + const Offset(-27, -27),
      pin + const Offset(27, 0),
      pin + const Offset(-27, 0),
      pin + const Offset(0, 27),
      pin + const Offset(27, 27),
      pin + const Offset(-27, 27),
    ];
    Iterable<Offset> candidates() sync* {
      for (final point in nearby) {
        if (metrics != null) metrics.nearbyCandidates++;
        yield point;
      }
      if (BoardMetrics.enabled) BoardMetrics.cardFallbacks++;
      for (final point in _fallbackCandidates(bounds, pin)) {
        if (metrics != null) metrics.fallbackCandidates++;
        yield point;
      }
    }

    List<StationCardPlacement>? selected;
    for (final avoidRoads in [true, false]) {
      for (final center in candidates()) {
        for (final layout in layouts) {
          if (metrics != null) {
            metrics.layoutAttempts++;
            metrics.trialHitRects += count;
          }
          final hits = [
            for (var i = 0; i < count; i++)
              Rect.fromCenter(
                center: center + layout[i],
                width: 48,
                height: 48,
              ),
          ];
          if (hits.any(
            (hit) =>
                !inside(hit) ||
                _cardOverlaps(hit, used, metrics) ||
                (avoidRoads && _cardOverlaps(hit, roads, metrics, road: true)),
          )) {
            continue;
          }
          if (metrics != null) {
            metrics.trialVisualRects += count;
            metrics.trialPlacements += count;
          }
          selected = [
            for (var i = 0; i < count; i++)
              StationCardPlacement(
                group[i],
                Rect.fromCenter(
                  center: center + layout[i],
                  width: 32,
                  height: 32,
                ),
                hits[i],
              ),
          ];
          break;
        }
        if (selected != null) break;
      }
      if (selected != null) break;
    }
    if (selected != null) {
      result.addAll(selected);
      used.addAll(selected.map((card) => card.hit));
    }
  }
  return result;
}

class StationCardArt extends StatelessWidget {
  const StationCardArt({super.key, required this.card, required this.style});
  final StationCardPlacement card;
  final HajnalStyle style;

  static const _gray = ColorFilter.matrix(<double>[
    .2126,
    .7152,
    .0722,
    0,
    0,
    .2126,
    .7152,
    .0722,
    0,
    0,
    .2126,
    .7152,
    .0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);

  @override
  Widget build(BuildContext context) => Positioned.fromRect(
    key: ValueKey(('station-card-art', card.spec.identity)),
    rect: card.visual,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: WaterVisual.stationCardBorder,
          boxShadow: [
            BoxShadow(
              color: style.color('border').withValues(alpha: .5),
              blurRadius: 3,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: WaterVisual.stationCardBorder,
          child: CustomPaint(
            foregroundPainter: _StationCardFrame(style.color('accent')),
            child: ColorFiltered(
              colorFilter: card.spec.active
                  ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                  : _gray,
              child: Image.asset(
                card.spec.asset,
                fit: BoxFit.cover,
                cacheWidth: 96,
                cacheHeight: 96,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _StationCardFrame extends CustomPainter {
  const _StationCardFrame(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = WaterVisual.stationCardBorder.toRRect(Offset.zero & size);
    final width = WaterVisual.stationCardFrameWidth;
    canvas.drawRRect(
      outer.deflate(width / 2),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_StationCardFrame oldDelegate) =>
      oldDelegate.color != color;
}
