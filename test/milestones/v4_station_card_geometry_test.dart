import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';

void main() {
  test(
    'station cards avoid all visible targets, the cinema screen and each other',
    () {
      final targets = [
        const Rect.fromLTWH(100, 60, 55, 55),
        const Rect.fromLTWH(200, 150, 50, 50),
      ];
      final screen = const Rect.fromLTWH(150, 160, 45, 28);
      final cards = placeStationCards(
        side: 350,
        radius: BorderRadius.circular(20),
        obstacles: [...targets, screen],
        roads: const [],
        specs: const [
          StationCardSpec(
            'lookout',
            Offset(105, 85),
            'lookout.png',
            true,
            'lookout',
          ),
          StationCardSpec(
            'garden_cinema',
            Offset(170, 170),
            'cinema.png',
            false,
            'cinema',
          ),
          StationCardSpec(
            'holdsteg',
            Offset(200, 175),
            'dock.png',
            true,
            'dock',
          ),
        ],
      );
      expect(cards, hasLength(3));
      for (final card in cards) {
        expect(card.visual.size, const Size(32, 32));
        expect(card.hit.width, greaterThanOrEqualTo(48));
        for (final obstacle in [...targets, screen]) {
          expect(card.hit.overlaps(obstacle), isFalse);
        }
        for (final other in cards.where((other) => other != card)) {
          expect(card.hit.overlaps(other.hit), isFalse);
        }
        expect(
          (Offset.zero & const Size.square(350)).contains(card.hit.topLeft),
          isTrue,
        );
        expect(
          (Offset.zero & const Size.square(350)).contains(
            card.hit.bottomRight - const Offset(.01, .01),
          ),
          isTrue,
        );
      }
    },
  );
  test('station card keeps roads visible unless the board is crowded', () {
    const spec = StationCardSpec(
      'lookout',
      Offset(100, 100),
      'lookout.png',
      true,
      'lookout',
    );
    const road = Rect.fromLTWH(70, 50, 60, 60);
    final clear = placeStationCards(
      side: 200,
      radius: BorderRadius.zero,
      obstacles: const [],
      roads: const [road],
      specs: const [spec],
    );
    expect(clear.single.hit.overlaps(road), isFalse);
    final crowded = placeStationCards(
      side: 200,
      radius: BorderRadius.zero,
      obstacles: const [],
      roads: const [Rect.fromLTWH(0, 0, 200, 200)],
      specs: const [spec],
    );
    expect(crowded, hasLength(1));
  });
  test('three cards of a station form a separated ordered group', () {
    final cards = placeStationCards(
      side: 350,
      radius: BorderRadius.circular(20),
      obstacles: const [Rect.fromLTWH(250, 0, 100, 150)],
      roads: const [],
      specs: const [
        StationCardSpec('castle', Offset(220, 100), 'first', true, 'first'),
        StationCardSpec('castle', Offset(220, 100), 'second', true, 'second'),
        StationCardSpec('castle', Offset(220, 100), 'third', true, 'third'),
      ],
    );
    expect(cards.map((card) => card.spec.asset), ['first', 'second', 'third']);
    for (final card in cards) {
      expect(card.hit.size, const Size(48, 48));
      for (final other in cards.where((other) => other != card)) {
        expect(card.hit.overlaps(other.hit), isFalse);
      }
    }
    final ys = cards.map((card) => card.visual.center.dy).toSet();
    expect(ys.length, lessThanOrEqualTo(2));
    expect(
      cards.last.visual.center.dx - cards.first.visual.center.dx,
      lessThanOrEqualTo(96),
    );
    expect(
      cards.first.visual.center.dx - cards.last.visual.center.dx,
      lessThanOrEqualTo(96),
    );
  });
}
