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
    this.label,
  );
  final String key, asset, label;
  final Offset pin;
  final bool active;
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
  for (final spec in specs) {
    final nearby = <Offset>[
      const Offset(0, -27),
      const Offset(27, -27),
      const Offset(-27, -27),
      const Offset(27, 0),
      const Offset(-27, 0),
      const Offset(0, 27),
      const Offset(27, 27),
      const Offset(-27, 27),
    ].map((offset) => spec.pin + offset).toList();
    List<Offset>? grid;
    List<Offset> fallback() {
      if (grid != null) return grid!;
      if (BoardMetrics.enabled) BoardMetrics.cardFallbacks++;
      return grid =
          <Offset>[
            for (double y = bounds.top + 24; y <= bounds.bottom - 24; y += 12)
              for (double x = bounds.left + 24; x <= bounds.right - 24; x += 12)
                Offset(x, y),
          ]..sort((a, b) {
            final distance = (a - spec.pin).distanceSquared.compareTo(
              (b - spec.pin).distanceSquared,
            );
            if (distance != 0) return distance;
            final row = a.dy.compareTo(b.dy);
            return row != 0 ? row : a.dx.compareTo(b.dx);
          });
    }

    Iterable<Offset> candidates() sync* {
      yield* nearby;
      yield* fallback();
    }

    StationCardPlacement? selected;
    for (final avoidRoads in [true, false]) {
      for (final extent in [48.0, 32.0]) {
        for (final center in candidates()) {
          final hit = Rect.fromCenter(
            center: center,
            width: extent,
            height: extent,
          );
          if (!inside(hit) ||
              used.any(hit.overlaps) ||
              (avoidRoads && roads.any(hit.overlaps))) {
            continue;
          }
          selected = StationCardPlacement(
            spec,
            Rect.fromCenter(center: center, width: 32, height: 32),
            hit,
          );
          break;
        }
        if (selected != null) break;
      }
      if (selected != null) break;
    }
    if (selected != null) {
      result.add(selected);
      used.add(selected.hit);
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
    key: ValueKey(('station-card-art', card.spec.key)),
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
