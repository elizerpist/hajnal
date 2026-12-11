import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';

import 'support/card_layout_89bb545_legacy.dart';
import 'support/card_layout_cases.dart';

void main() {
  test('frozen original lazy placer and current implementation interleaved', () {
    final phase = Platform.environment['CARD_LAYOUT_PHASE'];
    final samples = <Map<String, Object?>>[];
    for (final input in cardLayoutCases().where(
      (input) => ['case-5', 'case-17', 'case-29'].contains(input.name),
    )) {
      List<StationCardPlacement> baseline() => legacyPlaceStationCards(
        side: input.bounds.width,
        viewport: input.bounds,
        radius: input.radius,
        obstacles: input.obstacles,
        roads: input.roads,
        specs: input.specs,
        reserved: const [],
      );
      expect(
        cardRectangles(input.place()),
        cardRectangles(baseline()),
        reason: input.name,
      );
      if (phase == null) continue;
      for (var warm = 0; warm < 20; warm++) {
        baseline();
        input.place();
      }
      for (var pair = 0; pair < 10; pair++) {
        for (final variant
            in pair.isEven
                ? ['baseline', 'optimized']
                : ['optimized', 'baseline']) {
          final clock = Stopwatch()..start();
          final cards = variant == 'baseline' ? baseline() : input.place();
          clock.stop();
          samples.add({
            'case': input.name,
            'pair': pair,
            'first': pair.isEven ? 'baseline' : 'optimized',
            'variant': variant,
            'duration_us': clock.elapsedMicroseconds,
            'cards': cards.length,
          });
        }
      }
    }
    if (phase != null) {
      final output = File(
        'evidence/osveny-hotpaths-holdsteg/card-interleaved-$phase.json',
      );
      output.parent.createSync(recursive: true);
      output.writeAsStringSync(
        jsonEncode({
          'base': '89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8',
          'environment':
              'same process Ubuntu proot ARM64 debug JIT unit CPU control; no phone/frame inference',
          'warmupPerVariantPerCase': 20,
          'pairsPerCase': 10,
          'samples': samples,
        }),
      );
    }
  });
}
