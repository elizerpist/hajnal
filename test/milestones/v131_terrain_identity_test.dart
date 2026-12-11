import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/prepared_terrain.dart';
import 'package:hajnal/features/milestones/presentation/prepared_terrain_components.dart';

void main() {
  test(
    'component proof rejects order, path, bounds, type and real water changes',
    () {
      final a = PreparedTerrainSource(
        key: 'a',
        path: Path()..addRect(const Rect.fromLTWH(0, 0, 180, 180)),
        bounds: const Rect.fromLTWH(0, 0, 180, 180),
      );
      final b = PreparedTerrainSource(
        key: 'b',
        path: Path()..addRect(const Rect.fromLTWH(160, 0, 180, 180)),
        bounds: const Rect.fromLTWH(160, 0, 180, 180),
      );
      for (final change in ['order', 'path', 'bounds', 'type', 'water']) {
        final cache = PreparedTerrainComponentCache();
        final initial = cache.prepare([a, b]);
        final hit = cache.prepare([a, b]);
        expect(hit.rebuiltComponents, 0);
        expect(hit.components.single, same(initial.components.single));
        expect(
          hit.visibleShore(const Rect.fromLTWH(0, 0, 400, 400)).first,
          same(initial.visibleShore(const Rect.fromLTWH(0, 0, 400, 400)).first),
        );
        final changed = PreparedTerrainSource(
          key: a.key,
          path: change == 'water'
              ? Path.combine(
                  PathOperation.difference,
                  a.path,
                  Path()..addRect(const Rect.fromLTWH(50, 50, 40, 40)),
                )
              : change == 'path'
              ? Path.from(a.path)
              : a.path,
          bounds: change == 'bounds' ? a.bounds.inflate(1) : a.bounds,
          forest: change == 'type',
        );
        final decisions = <Map<String, Object?>>[];
        final next = cache.prepare(
          change == 'order' ? [b, a] : [changed, b],
          onDecision: decisions.add,
        );
        expect(next.rebuiltComponents, 1, reason: change);
        expect(decisions.single['action'], 'rebuild');
        if (change == 'order') {
          expect(decisions.single['source_order_changed'], isTrue);
        }
        expect(next.coverage.contains(const Offset(70, 70)), change != 'water');
        expect(initial.coverage.contains(const Offset(70, 70)), isTrue);
      }
    },
  );
}
