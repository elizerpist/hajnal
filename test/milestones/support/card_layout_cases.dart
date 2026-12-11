import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';

class CardLayoutCase {
  const CardLayoutCase(
    this.name,
    this.bounds,
    this.radius,
    this.obstacles,
    this.roads,
    this.specs,
  );
  final String name;
  final Rect bounds;
  final BorderRadius radius;
  final List<Rect> obstacles, roads;
  final List<StationCardSpec> specs;

  List<StationCardPlacement> place({StationCardLayoutMetrics? metrics}) =>
      placeStationCards(
        side: bounds.width,
        viewport: bounds,
        radius: radius,
        obstacles: obstacles,
        roads: roads,
        specs: specs,
        metrics: metrics,
      );

  List<StationCardPlacement> resolve(
    StationCardLayoutCache cache, {
    StationCardLayoutMetrics? metrics,
  }) => cache.resolve(
    side: bounds.width,
    viewport: bounds,
    radius: radius,
    obstacles: obstacles,
    roads: roads,
    specs: specs,
    metrics: metrics,
  );
}

List<CardLayoutCase> cardLayoutCases() {
  final random = math.Random(466);
  return [
    for (var sample = 0; sample < 40; sample++)
      CardLayoutCase(
        'case-$sample',
        Rect.fromLTWH(
          sample.isEven ? -31.25 : 0,
          sample % 3 == 0 ? 13.5 : 0,
          sample % 5 == 0 ? 200 : 412,
          sample % 5 == 0 ? 200 : 560,
        ),
        BorderRadius.circular(sample % 4 == 0 ? 24 : 0),
        [
          if (sample % 5 == 0) const Rect.fromLTWH(25, 45, 115, 115),
          for (var i = 0; i < sample % 9; i++)
            Rect.fromLTWH(
              random.nextDouble() * 350 - 20,
              random.nextDouble() * 500,
              35 + random.nextDouble() * 45,
              20 + random.nextDouble() * 50,
            ),
          if (sample == 39) const Rect.fromLTWH(-100, -100, 1000, 1000),
        ],
        [
          if (sample % 7 == 0) const Rect.fromLTWH(-100, -100, 1000, 1000),
          for (var i = 0; i < sample % 2 * 50; i++)
            Rect.fromLTWH((i % 7) * 55 - 8, (i ~/ 7) * 54 + 20, 42, 31),
        ],
        [
          for (var group = 0; group < 1 + sample % 4; group++)
            for (var media = 0; media < 1 + (sample + group) % 4; media++)
              StationCardSpec(
                'station-$group',
                Offset(70 + group * 64.25, 82 + group * 54.5),
                'asset-$media',
                media.isEven,
                'label-$media',
                mediaKey: '$media',
              ),
        ],
      ),
  ];
}

List<CardLayoutCase> cardCameraCases() => [
  for (var step = 0; step < 20; step++)
    CardLayoutCase(
      'camera-$step',
      Rect.fromLTWH(0, 0, step < 14 ? 412 : 360, 560),
      BorderRadius.circular(step < 16 ? 12 : 24),
      [
        const Rect.fromLTWH(0, 0, 412, 40),
        if (step > 5 && step < 12) const Rect.fromLTWH(90, 110, 75, 55),
      ],
      [Rect.fromLTWH(40 + (step ~/ 3) * 4, 195, 260, 28)],
      [
        if (step != 12)
          for (var group = 0; group < 3; group++)
            for (
              var media = 0;
              media <
                  (group == 0
                      ? 3
                      : step > 17
                      ? 2
                      : 1);
              media++
            )
              StationCardSpec(
                'station-$group',
                Offset(
                  100 + group * 90 + (step ~/ 3) * 4,
                  130 + group * 120 + (step ~/ 3) * 2,
                ),
                'asset-$step-$media',
                step.isEven,
                'step-$step',
                mediaKey: '$media',
              ),
      ],
    ),
];

List<Map<String, Object?>> cardRectangles(List<StationCardPlacement> cards) => [
  for (final card in cards)
    {
      'key': card.spec.key,
      'mediaKey': card.spec.mediaKey,
      'visual': [
        card.visual.left,
        card.visual.top,
        card.visual.right,
        card.visual.bottom,
      ],
      'hit': [card.hit.left, card.hit.top, card.hit.right, card.hit.bottom],
    },
];

/// Independent eager-grid oracle: no production candidate iterator or cache.
List<StationCardPlacement> eagerCardLayout(CardLayoutCase input) {
  final result = <StationCardPlacement>[];
  final used = [...input.obstacles];
  final clip = input.radius.toRRect(input.bounds);
  final groups = <String, List<StationCardSpec>>{};
  for (final spec in input.specs) {
    groups.putIfAbsent(spec.key, () => []).add(spec);
  }
  for (final group in groups.values) {
    final pin = group.first.pin, count = group.length;
    final layouts = [
      [for (var i = 0; i < count; i++) Offset((i - (count - 1) / 2) * 48, 0)],
      if (count == 3) const [Offset(-24, -24), Offset(24, -24), Offset(0, 24)],
      if (count == 3) const [Offset(0, -24), Offset(-24, 24), Offset(24, 24)],
      if (count > 1 && count != 3)
        [for (var i = 0; i < count; i++) Offset(0, (i - (count - 1) / 2) * 48)],
    ];
    final grid =
        [
          for (
            var y = input.bounds.top + 24;
            y <= input.bounds.bottom - 24;
            y += 12
          )
            for (
              var x = input.bounds.left + 24;
              x <= input.bounds.right - 24;
              x += 12
            )
              Offset(x, y),
        ]..sort((a, b) {
          final distance = (a - pin).distanceSquared.compareTo(
            (b - pin).distanceSquared,
          );
          if (distance != 0) return distance;
          final row = a.dy.compareTo(b.dy);
          return row != 0 ? row : a.dx.compareTo(b.dx);
        });
    final centers = [
      for (final delta in const [
        Offset(0, -27),
        Offset(27, -27),
        Offset(-27, -27),
        Offset(27, 0),
        Offset(-27, 0),
        Offset(0, 27),
        Offset(27, 27),
        Offset(-27, 27),
      ])
        pin + delta,
      ...grid,
    ];
    List<Rect>? selected;
    for (final avoidRoads in [true, false]) {
      for (final center in centers) {
        for (final layout in layouts) {
          final hits = [
            for (final offset in layout)
              Rect.fromCenter(center: center + offset, width: 48, height: 48),
          ];
          if (hits.any(
            (hit) =>
                ![
                  hit.topLeft,
                  hit.topRight,
                  hit.bottomLeft,
                  hit.bottomRight,
                ].every(clip.contains) ||
                used.any(hit.overlaps) ||
                avoidRoads && input.roads.any(hit.overlaps),
          )) {
            continue;
          }
          selected = hits;
          break;
        }
        if (selected != null) break;
      }
      if (selected != null) break;
    }
    if (selected != null) {
      for (var i = 0; i < count; i++) {
        result.add(
          StationCardPlacement(group[i], selected[i].deflate(8), selected[i]),
        );
      }
      used.addAll(selected);
    }
  }
  return result;
}
