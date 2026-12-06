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

/// Retains geometry independently of reward availability and artwork state.
class StationCardLayoutCache {
  int layoutCount = 0;
  Object? _boundsKey;
  List<Rect> _obstacles = const [], _roads = const [];
  List<(String, String?, Offset)> _identities = const [];
  List<(int, Rect, Rect)> _placements = const [];

  List<StationCardPlacement> resolve({
    required double side,
    Rect? viewport,
    required BorderRadius radius,
    required List<Rect> obstacles,
    required List<Rect> roads,
    required List<StationCardSpec> specs,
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
      final placements = placeStationCards(
        side: side,
        viewport: viewport,
        radius: radius,
        obstacles: obstacles,
        roads: roads,
        specs: specs,
      );
      _boundsKey = boundsKey;
      _obstacles = List.of(obstacles);
      _roads = List.of(roads);
      _identities = identities;
      _placements = [
        for (final card in placements)
          (specs.indexOf(card.spec), card.visual, card.hit),
      ];
    }
    return [
      for (final (index, visual, hit) in _placements)
        StationCardPlacement(specs[index], visual, hit),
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
}) {
  final result = <StationCardPlacement>[];
  final used = [...obstacles];
  final bounds = viewport ?? Offset.zero & Size.square(side);
  final clip = radius.toRRect(bounds);
  bool inside(Rect rect) => [
    rect.topLeft,
    rect.topRight,
    rect.bottomLeft,
    rect.bottomRight,
  ].every(clip.contains);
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
      yield* nearby;
      if (BoardMetrics.enabled) BoardMetrics.cardFallbacks++;
      yield* _fallbackCandidates(bounds, pin);
    }

    List<StationCardPlacement>? selected;
    for (final avoidRoads in [true, false]) {
      for (final center in candidates()) {
        for (final layout in layouts) {
          final placements = [
            for (var i = 0; i < count; i++)
              StationCardPlacement(
                group[i],
                Rect.fromCenter(
                  center: center + layout[i],
                  width: 32,
                  height: 32,
                ),
                Rect.fromCenter(
                  center: center + layout[i],
                  width: 48,
                  height: 48,
                ),
              ),
          ];
          if (placements.any(
            (card) =>
                !inside(card.hit) ||
                used.any(card.hit.overlaps) ||
                (avoidRoads && roads.any(card.hit.overlaps)),
          )) {
            continue;
          }
          selected = placements;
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
