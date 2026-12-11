import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/world_bounds_index.dart';

void main() {
  test(
    'bounds index preserves input order and deduplicates spanning items',
    () {
      final bounds = [
        const Rect.fromLTWH(300, -20, 400, 40),
        const Rect.fromLTWH(-30, -20, 60, 40),
        const Rect.fromLTWH(500, -20, 20, 40),
      ];
      final input = [0, 1, 2];
      var reads = 0;
      final index = WorldBoundsIndex<int>(input, (item) {
        reads++;
        return bounds[item];
      });
      input.clear();
      expect(index.visible(const Rect.fromLTWH(-100, -30, 900, 60)), [0, 1, 2]);
      expect(index.visible(const Rect.fromLTWH(480, -30, 100, 60)), [0, 2]);
      expect(index.visible(const Rect.fromLTWH(-1000, -30, 10, 60)), isEmpty);
      expect(reads, 3, reason: 'camera queries must not revisit source bounds');
    },
  );

  test('conservative buckets and exact overlap retain distinct contracts', () {
    final index = WorldBoundsIndex<int>([
      1,
    ], (_) => const Rect.fromLTWH(300, 0, 10, 10));
    const sameBucket = Rect.fromLTWH(260, 0, 10, 10);
    expect(index.visible(sameBucket), [1]);
    expect(index.visible(sameBucket, exact: true), isEmpty);
    expect(index.visible(const Rect.fromLTWH(305, 0, 10, 10), exact: true), [
      1,
    ]);
  });
}
