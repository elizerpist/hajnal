import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';

void main() {
  test(
    'layout is retained while availability changes and invalidates on geometry',
    () {
      final cache = StationCardLayoutCache();
      List<StationCardPlacement> resolve({
        required bool active,
        double x = 120,
      }) => cache.resolve(
        side: 320,
        radius: BorderRadius.zero,
        obstacles: const [Rect.fromLTWH(70, 70, 100, 100)],
        roads: const [],
        specs: [
          StationCardSpec(
            'station',
            Offset(x, 120),
            'card',
            active,
            active ? 'open' : 'locked',
            mediaKey: 'photo',
          ),
        ],
      );
      final locked = resolve(active: false);
      expect(locked, hasLength(1));
      final open = resolve(active: true);
      expect(cache.layoutCount, 1);
      expect(open.single.hit, locked.single.hit);
      expect(open.single.visual, locked.single.visual);
      expect(open.single.spec.active, isTrue);
      expect(open.single.spec.label, 'open');
      resolve(active: true, x: 121);
      expect(cache.layoutCount, 2);
    },
  );

  test(
    'fallback is deterministic and chooses the closest allowed grid point',
    () {
      final cards = placeStationCards(
        side: 200,
        radius: BorderRadius.zero,
        obstacles: const [Rect.fromLTWH(55, 55, 90, 90)],
        roads: const [],
        specs: const [
          StationCardSpec('station', Offset(100, 100), 'card', true, 'open'),
        ],
      );
      expect(cards, hasLength(1));
      expect(
        cards.single.hit.overlaps(const Rect.fromLTWH(55, 55, 90, 90)),
        isFalse,
      );
      final selected = cards.single.hit.center;
      final candidates = <Offset>[];
      for (double y = 24; y <= 176; y += 12) {
        for (double x = 24; x <= 176; x += 12) {
          final point = Offset(x, y);
          final hit = Rect.fromCenter(center: point, width: 48, height: 48);
          if (!hit.overlaps(const Rect.fromLTWH(55, 55, 90, 90))) {
            candidates.add(point);
          }
        }
      }
      candidates.sort((a, b) {
        final d = (a - const Offset(100, 100)).distanceSquared.compareTo(
          (b - const Offset(100, 100)).distanceSquared,
        );
        if (d != 0) return d;
        final y = a.dy.compareTo(b.dy);
        return y != 0 ? y : a.dx.compareTo(b.dx);
      });
      expect(selected, candidates.first);
    },
  );
}
