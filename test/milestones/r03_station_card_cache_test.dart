import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';

void main() {
  List<StationCardSpec> cards({Offset shift = Offset.zero}) => [
    StationCardSpec('a', const Offset(100, 100) + shift, 'a', true, 'a'),
    StationCardSpec('b', const Offset(280, 280) + shift, 'b', true, 'b'),
  ];

  test('only the group affected by a new obstruction is solved again', () {
    final cache = StationCardLayoutCache();
    List<StationCardPlacement> resolve(List<Rect> obstacles) => cache.resolve(
      side: 400,
      radius: BorderRadius.zero,
      obstacles: obstacles,
      roads: const [],
      specs: cards(),
    );
    final initial = resolve(const []);
    expect(initial, hasLength(2));
    final first = initial.first.hit;
    final obstruction = initial.last.hit;
    final before = cache.resolvedGroups;
    final changed = resolve([obstruction]);
    expect(cache.resolvedGroups - before, 1);
    expect(changed, hasLength(2));
    expect(changed.first.hit, first);
    expect(changed.last.hit.overlaps(obstruction), isFalse);
    expect(changed.first.hit.overlaps(changed.last.hit), isFalse);
  });

  test('camera translation reuses valid positions and hit rectangles', () {
    final cache = StationCardLayoutCache();
    List<StationCardPlacement> resolve(Offset shift) => cache.resolve(
      side: 400,
      radius: BorderRadius.zero,
      obstacles: const [],
      roads: const [],
      specs: cards(shift: shift),
    );
    final original = resolve(Offset.zero);
    final before = cache.resolvedGroups;
    const shift = Offset(8, 6);
    final moved = resolve(shift);
    expect(cache.resolvedGroups, before);
    expect(moved, hasLength(original.length));
    for (var i = 0; i < original.length; i++) {
      expect(moved[i].hit, original[i].hit.shift(shift));
      expect(moved[i].visual, original[i].visual.shift(shift));
      expect(
        const Rect.fromLTWH(0, 0, 400, 400).contains(moved[i].hit.topLeft),
        isTrue,
      );
      expect(
        const Rect.fromLTWH(0, 0, 400, 400).contains(moved[i].hit.bottomRight),
        isTrue,
      );
    }
  });
}
