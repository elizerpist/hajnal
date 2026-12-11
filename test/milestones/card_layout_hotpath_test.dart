import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';

import 'support/card_layout_cases.dart';

void main() {
  test('camera retains a valid group already allowed on roads', () {
    final cache = StationCardLayoutCache();
    List<StationCardPlacement> resolve(Offset shift) => cache.resolve(
      side: 400,
      radius: BorderRadius.zero,
      obstacles: const [],
      roads: const [Rect.fromLTWH(0, 0, 400, 400)],
      specs: [
        StationCardSpec('road', const Offset(160, 160) + shift, 'a', true, 'a'),
      ],
    );
    final original = resolve(Offset.zero);
    final groups = cache.resolvedGroups;
    const shift = Offset(8, 6);
    final moved = resolve(shift);
    expect(cache.resolvedGroups, groups);
    expect(moved.single.hit, original.single.hit.shift(shift));
    expect(moved.single.visual, original.single.visual.shift(shift));
  });

  test('rejected layouts allocate no placements', () {
    final input = cardLayoutCases()[17];
    final metrics = StationCardLayoutMetrics();
    final cards = input.place(metrics: metrics);
    expect(metrics.layoutAttempts, greaterThan(1000));
    expect(metrics.trialPlacements, cards.length);
    expect(metrics.trialVisualRects, cards.length);
    expect(cardRectangles(cards), cardRectangles(eagerCardLayout(input)));
  });

  test(
    'linear collisions preserve exact overlaps for edge, nested and nonfinite rectangles',
    () {
      for (final rectangles in [
        const [
          Rect.fromLTWH(-2000, -2000, 4000, 1),
          Rect.fromLTRB(26, 0, 26, 120),
          Rect.fromLTRB(150, 170, 140, 160),
          Rect.fromLTWH(26, 26, 48, 48),
          Rect.fromLTWH(74, 26, 48, 48),
        ],
        const [
          Rect.fromLTWH(-500, 60, 900, 20),
          Rect.fromLTWH(-20, -20, 70, 70),
          Rect.fromLTWH(25, 25, 2, 2),
        ],
        [Rect.fromLTRB(double.nan, 0, double.nan, 100)],
        const [Rect.fromLTRB(double.negativeInfinity, 60, double.infinity, 80)],
      ]) {
        final input = CardLayoutCase(
          'edge-contract',
          const Rect.fromLTWH(-60, -40, 300, 300),
          BorderRadius.zero,
          rectangles,
          rectangles.reversed.toList(),
          const [
            StationCardSpec('a', Offset(50, 50), 'a', true, 'a'),
            StationCardSpec('b', Offset(105, 50), 'b', true, 'b'),
          ],
        );
        expect(
          cardRectangles(input.place()),
          cardRectangles(eagerCardLayout(input)),
        );
      }
    },
  );

  test(
    'card placement matches independent eager ordering and frozen old camera output',
    () {
      final phase = Platform.environment['CARD_LAYOUT_PHASE'];
      final actual = <String, Object?>{};
      final measurements = <Map<String, Object?>>[];
      for (final input in cardLayoutCases()) {
        final metrics = StationCardLayoutMetrics();
        final cards = input.place(metrics: metrics);
        expect(
          cardRectangles(cards),
          cardRectangles(eagerCardLayout(input)),
          reason: input.name,
        );
        actual[input.name] = cardRectangles(cards);
        measurements.add({'case': input.name, ...metrics.toMap()});
      }
      final cache = StationCardLayoutCache();
      for (final input in cardCameraCases()) {
        final metrics = StationCardLayoutMetrics();
        actual[input.name] = cardRectangles(
          input.resolve(cache, metrics: metrics),
        );
        measurements.add({'case': input.name, ...metrics.toMap()});
      }
      final fixture = File('test/milestones/fixtures/card_layout_89bb545.json');
      if (phase == 'before' && !fixture.existsSync()) {
        fixture.parent.createSync(recursive: true);
        fixture.writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert({
            'base': '89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8',
            'cases': actual,
          }),
        );
      }
      final frozen =
          jsonDecode(fixture.readAsStringSync()) as Map<String, dynamic>;
      expect(actual, frozen['cases']);
      if (phase != null) {
        final samples = <Map<String, Object?>>[];
        final inputs = cardLayoutCases()
            .where(
              (input) => ['case-5', 'case-17', 'case-29'].contains(input.name),
            )
            .toList();
        for (final input in inputs) {
          for (var warm = 0; warm < 3; warm++) {
            input.place();
          }
          for (var repetition = 0; repetition < 10; repetition++) {
            final clock = Stopwatch()..start();
            final cards = input.place();
            clock.stop();
            samples.add({
              'case': input.name,
              'repetition': repetition,
              'duration_us': clock.elapsedMicroseconds,
              'cards': cards.length,
            });
          }
        }
        final output = File(
          'evidence/osveny-hotpaths-holdsteg/card-layout-$phase.json',
        );
        output.parent.createSync(recursive: true);
        output.writeAsStringSync(
          jsonEncode({
            'environment':
                'Ubuntu proot ARM64 debug JIT unit control; no phone frame timing',
            'work': measurements,
            'samples': samples,
          }),
        );
      }
    },
  );
}
