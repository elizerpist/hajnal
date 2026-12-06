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
    List<Offset>? grid;
    List<Offset> fallback() {
      if (grid != null) return grid!;
      if (BoardMetrics.enabled) BoardMetrics.cardFallbacks++;
      return grid =
          <Offset>[
            for (double y = bounds.top + 24; y <= bounds.bottom - 24; y += 12)
              for (double x = bounds.left + 24; x <= bounds.right - 24; x += 12)
                Offset(x, y),
          ]..sort(
            (a, b) =>
                (a - pin).distanceSquared.compareTo((b - pin).distanceSquared),
          );
    }

    Iterable<Offset> candidates() sync* {
      yield* nearby;
      yield* fallback();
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
