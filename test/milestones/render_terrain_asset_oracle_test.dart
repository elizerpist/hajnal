import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/dusk_surface.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_geometry.dart';
import 'package:hajnal/features/milestones/presentation/prepared_forest_sources.dart';
import 'package:hajnal/features/milestones/presentation/prepared_terrain.dart';
import 'package:hajnal/features/milestones/presentation/prepared_terrain_components.dart';

// Frozen reference of the original DuskSurface per-edge policy. Keep independent
// of the extracted production helper so UV and normal changes fail this test.
List<({Offset a, Offset b, Offset outward, double start, double end})> legacy(
  Path path,
) {
  final result =
      <({Offset a, Offset b, Offset outward, double start, double end})>[];
  for (final metric in path.computeMetrics()) {
    var start = 0.0;
    var a = metric.getTangentForOffset(0)!.position;
    while (start < metric.length) {
      final end = math.min(start + 5, metric.length);
      final b = metric.getTangentForOffset(end)!.position;
      final d = b - a;
      if (d.distance > 1e-6) {
        var normal = Offset(-d.dy, d.dx) / d.distance;
        if (path.contains((a + b) / 2 + normal)) normal = -normal;
        result.add((a: a, b: b, outward: normal, start: start, end: end));
      }
      a = b;
      start = end;
    }
  }
  return result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'unresolved chunk stitching fails closed before component fallback',
    () async {
      final catalog = await ForestCatalog.load();
      final pieces = [
        const ForestPiece(Cell(0, 0), 'straight_meadow'),
        const ForestPiece(Cell(1, 0), 'straight_gorge'),
        const ForestPiece(Cell(2, 0), 'curve_meadow'),
        const ForestPiece(Cell(3, 0), 'fenyszovo_3x3'),
      ];
      await catalog.prepareTemplates(pieces.map((p) => p.artworkId).toSet());
      final sources = PreparedForestSources().resolve(
        ForestBlockCache().resolve(catalog, pieces),
      );
      expect(
        () => PreparedTerrainCache().prepareStitched(sources),
        throwsStateError,
      );
      final result = PreparedTerrainComponentCache().prepare(sources);
      expect(result.components.any((c) => c.fallbackReason != null), isTrue);
    },
  );
  test(
    'approved neighboring stations retain frozen legacy fallback normals and UV',
    () async {
      final catalog = await ForestCatalog.load();
      final pieces = [
        const ForestPiece(Cell(3, 4), 'garden_cinema_3x3'),
        const ForestPiece(Cell(6, 4), 'vampirkastely_3x3'),
        const ForestPiece(Cell(9, 4), 'holdsteg_3x3'),
        const ForestPiece(Cell(4, 7), 'straight_meadow'),
        const ForestPiece(Cell(5, 7), 'curve_meadow'),
        const ForestPiece(Cell(6, 7), 'straight_gorge'),
      ];
      await catalog.prepareTemplates(pieces.map((p) => p.artworkId).toSet());
      final sources = PreparedForestSources().resolve(
        ForestBlockCache().resolve(catalog, pieces),
      );
      final result = PreparedTerrainComponentCache().prepare(sources);
      var oracle = Path();
      for (final source in sources) {
        oracle = Path.combine(PathOperation.union, oracle, source.path);
      }
      for (var y = 500.0; y < 1300; y += 11) {
        for (var x = 350.0; x < 1600; x += 11) {
          expect(
            result.coverage.contains(Offset(x, y)),
            oracle.contains(Offset(x, y)),
          );
        }
      }
      final fallbacks = result.components
          .where((c) => c.fallbackReason != null)
          .toList();
      expect(fallbacks, isNotEmpty);
      var strictCounterexamples = 0;
      for (final component in fallbacks) {
        final reference = legacy(component.mask);
        expect(component.shore.length, reference.length);
        for (var i = 0; i < reference.length; i++) {
          final edge = component.shore[i], expected = reference[i];
          expect(
            (edge.a, edge.b, edge.outward, edge.start, edge.end),
            (
              expected.a,
              expected.b,
              expected.outward,
              expected.start,
              expected.end,
            ),
          );
          if (![.0002, .001, .01, .05, .25, 1.0, 2.0].any(
            (e) =>
                !component.mask.contains(edge.sample + edge.outward * e) &&
                component.mask.contains(edge.sample - edge.outward * e),
          )) {
            strictCounterexamples++;
          }
        }
      }
      // Chord midpoint probes are not valid for every original curved/retraced
      // Skia contour: preserve the counterexample rather than weakening parity.
      expect(strictCounterexamples, greaterThan(0));
    },
  );
  test(
    'six-station fallback matches baseline shore UV and normal records',
    () async {
      final catalog = await ForestCatalog.load();
      final pieces = [
        const ForestPiece(Cell(3, 4), 'garden_cinema_3x3'),
        const ForestPiece(Cell(6, 4), 'vampirkastely_3x3'),
        const ForestPiece(Cell(9, 4), 'holdsteg_3x3'),
        const ForestPiece(Cell(4, 7), 'straight_meadow'),
        const ForestPiece(Cell(5, 7), 'curve_meadow'),
        const ForestPiece(Cell(6, 7), 'straight_gorge'),
      ];
      await catalog.prepareTemplates(pieces.map((p) => p.artworkId).toSet());
      final geometry = ForestBlockCache().resolve(catalog, pieces);
      final pictures = ForestPictureCatalog();
      addTearDown(pictures.dispose);
      await pictures.prepareDuskMaterials();
      final material = pictures.duskMaterials!;
      final baseline = DuskSurface(geometry, [], null, material);
      final extra = DuskExtraLand(
        geometry,
        [],
        null,
        material,
        cache: DuskExtraLandCache(),
        combine: false,
      );
      final prepared = PreparedTerrainComponentCache().prepare([
        ...PreparedForestSources().resolve(geometry),
        ...extra.sources,
      ]);
      final actual = prepared.components.expand((c) => c.shore).toList();
      expect(prepared.fallbackReasons, isNotEmpty);
      expect(actual.length, baseline.shore.length);
      for (var i = 0; i < actual.length; i++) {
        final a = actual[i], b = baseline.shore[i];
        expect(
          (a.a, a.b, a.outward, a.start, a.end),
          (b.a, b.b, b.outward, b.start, b.end),
          reason: 'shore edge $i',
        );
      }
    },
  );
  test(
    'disconnected island edit retains global legacy shore records',
    () async {
      final catalog = await ForestCatalog.load();
      final fixed = [
        const ForestPiece(Cell(3, 4), 'garden_cinema_3x3'),
        const ForestPiece(Cell(6, 4), 'vampirkastely_3x3'),
        const ForestPiece(Cell(9, 4), 'holdsteg_3x3'),
        const ForestPiece(Cell(4, 7), 'straight_meadow'),
        const ForestPiece(Cell(5, 7), 'curve_meadow'),
        const ForestPiece(Cell(6, 7), 'straight_gorge'),
      ];
      await catalog.prepareTemplates({
        ...fixed.map((p) => p.artworkId),
        'straight_meadow',
        'curve_meadow',
      });
      final pictures = ForestPictureCatalog();
      addTearDown(pictures.dispose);
      await pictures.prepareDuskMaterials();
      final forestCache = ForestBlockCache();
      final sourceCache = PreparedForestSources();
      final extraCache = DuskExtraLandCache();
      final terrainCache = PreparedTerrainComponentCache();
      PreparedTerrainComponents? before;
      for (final far in ['straight_meadow', 'curve_meadow']) {
        final geometry = forestCache.resolve(catalog, [
          ...fixed,
          ForestPiece(const Cell(24, 4), far),
        ]);
        final material = pictures.duskMaterials!;
        final baseline = DuskSurface(geometry, [], null, material);
        final extra = DuskExtraLand(
          geometry,
          [],
          null,
          material,
          cache: extraCache,
          combine: false,
        );
        final result = terrainCache.prepare([
          ...sourceCache.resolve(geometry),
          ...extra.sources,
        ]);
        final actual = result.components.expand((c) => c.shore).toList();
        final nearBaseline = baseline.shore
            .where((e) => e.a.dx < 2000)
            .map((e) => (e.a, e.b, e.outward, e.start, e.end))
            .toSet();
        final nearActual = actual
            .where((e) => e.a.dx < 2000)
            .map((e) => (e.a, e.b, e.outward, e.start, e.end))
            .toSet();
        expect(nearActual, nearBaseline);
        final baselinePath = Path.combine(
          PathOperation.union,
          geometry.land,
          baseline.extraLand,
        );
        final baselineMetrics = baselinePath.computeMetrics().toList();
        var maxDistance = 0.0, maxUvError = 0.0, minNormalDot = 1.0;
        for (final reference in baseline.shore.where((e) => e.a.dx > 2500)) {
          final referenceUv =
              reference.start + (reference.end - reference.start) * .01;
          final chordPoint = reference.a + (reference.b - reference.a) * .01;
          final candidates =
              baselineMetrics
                  .where((m) => m.length >= referenceUv)
                  .map((m) => m.getTangentForOffset(referenceUv)!.position)
                  .toList()
                ..sort(
                  (a, b) => (a - chordPoint).distance.compareTo(
                    (b - chordPoint).distance,
                  ),
                );
          final referencePoint = candidates.first;
          PreparedTerrainEdge? nearest;
          var best = double.infinity, fraction = 0.0;
          for (final edge in actual.where((e) => e.a.dx > 2500)) {
            final d = edge.b - edge.a;
            if (d.distanceSquared <= 1e-18) continue;
            final v = referencePoint - edge.a;
            final t = ((v.dx * d.dx + v.dy * d.dy) / d.distanceSquared).clamp(
              0.0,
              1.0,
            );
            final distance = (edge.a + d * t - referencePoint).distance;
            final candidateUv = edge.start + (edge.end - edge.start) * t;
            final priorUv = nearest == null
                ? double.infinity
                : nearest.start + (nearest.end - nearest.start) * fraction;
            if (distance < best - .001 ||
                (distance <= best + .001 &&
                    (candidateUv - referenceUv).abs() <
                        (priorUv - referenceUv).abs())) {
              best = distance;
              nearest = edge;
              fraction = t;
            }
          }
          expect(nearest, isNotNull);
          maxDistance = math.max(maxDistance, best);
          final edge = nearest!;
          final uv = edge.start + (edge.end - edge.start) * fraction;
          maxUvError = math.max(
            maxUvError,
            (uv - (reference.start + (reference.end - reference.start) * .01))
                .abs(),
          );
          minNormalDot = math.min(
            minNormalDot,
            edge.outward.dx * reference.outward.dx +
                edge.outward.dy * reference.outward.dy,
          );
        }
        expect(maxDistance, lessThan(.001));
        expect(maxUvError, lessThan(.001));
        expect(minNormalDot, greaterThan(.999));
        expect(result.components.length, greaterThan(1));
        if (before != null) {
          final old = before.components.firstWhere((c) => c.bounds.left < 1000);
          final current = result.components.firstWhere(
            (c) => c.bounds.left < 1000,
          );
          expect(identical(old, current), isTrue);
        }
        before = result;
      }
    },
  );
  test(
    'dense connected asset edit reuses distant visible draw records',
    () async {
      final catalog = await ForestCatalog.load();
      await catalog.prepareTemplates({'straight_meadow', 'curve_meadow'});
      final forest = ForestBlockCache();
      final sources = PreparedForestSources();
      final cache = PreparedTerrainComponentCache();
      List<ForestPiece> pieces(String last) => [
        for (var i = 0; i < 24; i++)
          ForestPiece(Cell(i, 0), i == 0 ? last : 'straight_meadow', seed: i),
      ];
      final before = cache.prepare(
        sources.resolve(forest.resolve(catalog, pieces('straight_meadow'))),
      );
      final editedGeometry = forest.resolve(catalog, pieces('curve_meadow'));
      final after = cache.prepare(sources.resolve(editedGeometry));
      final first = before.visibleShore(const Rect.fromLTWH(2500, 0, 500, 200));
      final second = after.visibleShore(const Rect.fromLTWH(2500, 0, 500, 200));
      final shared = first
          .where((a) => second.any((b) => identical(a, b)))
          .length;
      expect(before.components.length, 1);
      expect(after.components.length, 1);
      expect(shared, greaterThan(0));
      expect(second, hasLength(first.length));
      expect(
        shared,
        first.length,
        reason: 'every distant visible edge survives',
      );
      expect(after.reusedEdges, greaterThanOrEqualTo(shared));
      expect(after.touchedEdges, greaterThan(0));
      if (after.chunkCountsComplete) {
        expect(after.reusedChunks, greaterThan(0));
      } else {
        expect(after.fallbackReasons, isNotEmpty);
      }
      final contour = after.components.single.shore;
      expect((contour.first.a - contour.last.b).distance, lessThan(.0002));
      for (var i = 1; i < contour.length; i++) {
        expect(contour[i].a, contour[i - 1].b);
        expect(contour[i].start, contour[i - 1].end);
      }
      final restored = cache.prepare(
        sources.resolve(forest.resolve(catalog, pieces('straight_meadow'))),
      );
      final restoredContour = restored.components.single.shore;
      expect(
        (restoredContour.first.a - restoredContour.last.b).distance,
        lessThan(.0002),
      );
      for (var i = 1; i < restoredContour.length; i++) {
        expect(restoredContour[i].a, restoredContour[i - 1].b);
        expect(restoredContour[i].start, restoredContour[i - 1].end);
      }
      expect(restored.reusedEdges, greaterThan(0));
    },
  );
}
