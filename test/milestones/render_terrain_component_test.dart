import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/prepared_terrain_components.dart';
import 'package:hajnal/features/milestones/presentation/prepared_terrain.dart';

PreparedTerrainSource box(String key, Rect bounds) => PreparedTerrainSource(
  key: key,
  path: Path()..addRect(bounds),
  bounds: bounds,
);

void main() {
  test(
    'local edit retains disconnected component shore identity and exact coverage',
    () {
      final left = box('left', const Rect.fromLTWH(0, 0, 220, 100));
      final distant = box('distant', const Rect.fromLTWH(1500, 0, 200, 100));
      final cache = PreparedTerrainComponentCache();
      final old = cache.prepare([left, distant]);
      final changed = box('left', const Rect.fromLTWH(0, 0, 230, 100));
      final updated = cache.prepare([changed, distant]);
      expect(identical(old.components.last, updated.components.last), isTrue);
      expect(
        identical(old.components.last.shore, updated.components.last.shore),
        isTrue,
      );
      expect(updated.coverage.contains(const Offset(225, 50)), isTrue);
      expect(updated.coverage.contains(const Offset(500, 50)), isFalse);
      expect(
        updated.reusedEdges,
        greaterThanOrEqualTo(old.components.last.shore.length),
      );
      expect(updated.touchedEdges, greaterThan(0));
    },
  );
  test(
    'merge, split and a water hole retain exact dry coverage and closed UVs',
    () {
      final left = box('left', const Rect.fromLTWH(0, 0, 200, 200));
      final right = box('right', const Rect.fromLTWH(400, 0, 200, 200));
      final bridge = box('bridge', const Rect.fromLTWH(180, 80, 240, 40));
      final hole = Path.combine(
        PathOperation.difference,
        Path()..addRect(const Rect.fromLTWH(800, 0, 200, 200)),
        Path()..addRect(const Rect.fromLTWH(850, 50, 100, 100)),
      );
      final ring = PreparedTerrainSource(
        key: 'ring',
        path: hole,
        bounds: hole.getBounds(),
      );
      final cache = PreparedTerrainComponentCache();
      for (final sources in [
        [left, right, ring],
        [left, right, bridge, ring],
        [left, right, ring],
      ]) {
        final result = cache.prepare(sources);
        var oracle = Path();
        for (final source in sources) {
          oracle = Path.combine(PathOperation.union, oracle, source.path);
        }
        for (var y = 10.0; y < 200; y += 20) {
          for (var x = 10.0; x < 1000; x += 20) {
            expect(
              result.coverage.contains(Offset(x, y)),
              oracle.contains(Offset(x, y)),
              reason:
                  'point $x,$y component=${result.components.map((c) => (c.bounds, c.mask.contains(Offset(x, y)), c.mask.fillType)).toList()} coverageType=${result.coverage.fillType}',
            );
          }
        }
        expect(result.coverage.contains(const Offset(900, 100)), isFalse);
        for (final component in result.components) {
          final contours = <(Rect, int), List<PreparedTerrainEdge>>{};
          for (final edge in component.shore) {
            (contours[edge.contour] ??= []).add(edge);
          }
          for (final edges in contours.values) {
            expect((edges.first.a - edges.last.b).distance, lessThan(.0002));
            for (var i = 1; i < edges.length; i++) {
              expect(edges[i].start, edges[i - 1].end);
            }
          }
        }
      }
    },
  );
  test(
    'connected local edit retains actually visible distant shore records',
    () {
      final base = box('base', const Rect.fromLTWH(0, 0, 1400, 200));
      final spur = box('spur', const Rect.fromLTWH(1050, 190, 20, 20));
      final cache = PreparedTerrainComponentCache();
      final before = cache.prepare([base]);
      final after = cache.prepare([base, spur]);
      expect(before.components.length, 1);
      expect(after.components.length, 1);
      final oldVisible = before.visibleShore(
        const Rect.fromLTWH(0, 0, 200, 200),
      );
      final newVisible = after.visibleShore(
        const Rect.fromLTWH(0, 0, 200, 200),
      );
      final shared = oldVisible
          .where((old) => newVisible.any((edge) => identical(old, edge)))
          .length;
      expect(shared, greaterThan(0));
      expect(after.reusedEdges, greaterThanOrEqualTo(shared));
      expect(after.touchedEdges, greaterThan(0));
    },
  );
}
