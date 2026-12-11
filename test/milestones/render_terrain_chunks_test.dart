import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/prepared_terrain.dart';

PreparedTerrainSource rect(String id, Rect bounds) => PreparedTerrainSource(
  key: id,
  path: Path()..addRect(bounds),
  bounds: bounds,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'aborted trial retains completed regions without publishing partial terrain',
    () {
      final left = rect('left', const Rect.fromLTWH(0, 0, 100, 100));
      final right = rect('right', const Rect.fromLTWH(512, 0, 100, 100));
      final cache = PreparedTerrainCache(trialSampleLimit: 100);
      expect(
        () => cache.prepareStitched([left, right]),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'reported trial budget',
            contains('100 curve samples'),
          ),
        ),
      );
      expect(cache.lastStats, isNull);
      final complete = cache.prepare([left, right]);
      expect(complete.stats.reusedChunks, 1);
      expect(complete.stats.touchedChunks, 1);
      expect(complete.coverage.contains(const Offset(50, 50)), isTrue);
      expect(complete.coverage.contains(const Offset(562, 50)), isTrue);
    },
  );

  test('local edit keeps distant chunk and shares dry and water topology', () {
    final left = rect('left', const Rect.fromLTWH(0, 0, 400, 180));
    final right = rect('right', const Rect.fromLTWH(1024, 0, 300, 180));
    final cache = PreparedTerrainCache();
    final before = cache.prepare([left, right]);
    final changed = rect('left', const Rect.fromLTWH(0, 0, 420, 180));
    final after = cache.prepare([changed, right]);
    expect(identical(before.chunks[(4, 0)], after.chunks[(4, 0)]), isTrue);
    expect(after.coverage.contains(const Offset(410, 90)), isTrue);
    expect(after.coverage.contains(const Offset(600, 90)), isFalse);
    expect(after.stats.reusedChunks, greaterThan(0));
    expect(after.stats.touchedChunks, greaterThan(0));
  });

  test('shore edges face water and exclude artificial chunk boundaries', () {
    final cache = PreparedTerrainCache();
    final prepared = cache.prepare([
      rect('island', const Rect.fromLTWH(0, 0, 600, 160)),
    ]);
    final oracle = Path()..addRect(const Rect.fromLTWH(0, 0, 600, 160));
    expect(prepared.chunks.values.expand((chunk) => chunk.shore), isNotEmpty);
    for (final chunk in prepared.chunks.values) {
      for (final edge in chunk.shore) {
        final middle = (edge.a + edge.b) / 2;
        expect(oracle.contains(middle + edge.outward * 2), isFalse);
        expect(oracle.contains(middle - edge.outward * 2), isTrue);
        expect(
          (middle.dx - 256).abs() < .01 && middle.dy > 1 && middle.dy < 159,
          isFalse,
        );
      }
    }
  });
  test(
    'coverage tracks merge, split and a water hole against union oracle',
    () {
      final left = rect('left', const Rect.fromLTWH(0, 0, 220, 220));
      final right = rect('right', const Rect.fromLTWH(400, 0, 220, 220));
      final bridge = rect('bridge', const Rect.fromLTWH(200, 80, 220, 60));
      final ringBounds = const Rect.fromLTWH(700, 0, 220, 220);
      final ringPath = Path.combine(
        PathOperation.difference,
        Path()..addRect(ringBounds),
        Path()..addRect(const Rect.fromLTWH(760, 60, 100, 100)),
      );
      final ring = PreparedTerrainSource(
        key: 'ring',
        path: ringPath,
        bounds: ringBounds,
      );
      final cache = PreparedTerrainCache();
      for (final sources in [
        [left, right, ring],
        [left, right, bridge, ring],
        [left, right, ring],
      ]) {
        var oracle = Path();
        for (final source in sources) {
          oracle = Path.combine(PathOperation.union, oracle, source.path);
        }
        final prepared = cache.prepare(sources);
        for (var y = 10.0; y < 220; y += 20) {
          for (var x = 10.0; x < 930; x += 20) {
            final point = Offset(x, y);
            expect(
              prepared.coverage.contains(point),
              oracle.contains(point),
              reason: '$point',
            );
          }
        }
        expect(prepared.coverage.contains(const Offset(800, 100)), isFalse);
      }
    },
  );
  test('thin water channel retains two real shore sides', () {
    final land = Path.combine(
      PathOperation.difference,
      Path()..addRect(const Rect.fromLTWH(0, 0, 300, 200)),
      Path()..addRect(const Rect.fromLTWH(120, 40, .1, 120)),
    );
    final result = PreparedTerrainCache().prepare([
      PreparedTerrainSource(key: 'thin', path: land, bounds: land.getBounds()),
    ]);
    expect(result.coverage.contains(const Offset(120.05, 100)), isFalse);
    final edges = result.chunks.values.expand((chunk) => chunk.shore);
    expect(
      edges.where(
        (edge) =>
            edge.a.dx > 119.9 &&
            edge.a.dx < 120.2 &&
            edge.a.dy > 50 &&
            edge.a.dy < 150 &&
            edge.outward.dx > .9,
      ),
      isNotEmpty,
    );
    expect(
      edges.where(
        (edge) =>
            edge.a.dx > 119.9 &&
            edge.a.dx < 120.2 &&
            edge.a.dy > 50 &&
            edge.a.dy < 150 &&
            edge.outward.dx < -.9,
      ),
      isNotEmpty,
    );
  });
  test('chunk shore segments stitch into continuous canonical contour UVs', () {
    final prepared = PreparedTerrainCache().prepare([
      rect('island', const Rect.fromLTWH(10, 10, 600, 160)),
    ]);
    final contours = stitchPreparedTerrainShore(
      prepared.chunks.values.expand((chunk) => chunk.shore),
    );
    expect(contours, hasLength(1));
    final contour = contours.single;
    expect(contour, isNotEmpty);
    expect((contour.first.a - contour.last.b).distance, lessThan(.0002));
    expect(contour.first.start, 0);
    for (var i = 1; i < contour.length; i++) {
      expect((contour[i - 1].b - contour[i].a).distance, lessThan(.0002));
      expect(contour[i].start, contour[i - 1].end);
    }
  });
  test('viewport preparation visits only intersecting chunks', () {
    final prepared = PreparedTerrainCache().prepare([
      rect('near', const Rect.fromLTWH(0, 0, 200, 200)),
      rect('far', const Rect.fromLTWH(2048, 0, 200, 200)),
    ]);
    final visible = prepared.visible(const Rect.fromLTWH(0, 0, 256, 256));
    expect(visible.visitedChunks, 1);
    expect(visible.coverage.contains(const Offset(100, 100)), isTrue);
    expect(visible.coverage.contains(const Offset(2100, 100)), isFalse);
    expect(visible.shore.every((edge) => edge.a.dx < 256), isTrue);
  });
}
