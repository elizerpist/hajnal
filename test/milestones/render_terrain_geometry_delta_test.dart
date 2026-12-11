import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/forest_geometry.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'direct additions and removals retain remote fragments and match fresh land',
    () async {
      final catalog = await ForestCatalog.load();
      await catalog.prepareTemplates({'straight_meadow', 'curve_meadow'});
      final cache = ForestBlockCache();
      const near = ForestPiece(Cell(0, 0), 'straight_meadow');
      const far = ForestPiece(Cell(12, 0), 'straight_meadow');
      const added = ForestPiece(Cell(1, 0), 'curve_meadow');
      var previous = cache.resolve(catalog, [near, far]);
      for (final pieces in [
        [near, added, far],
        [near, far],
      ]) {
        final distant = previous.fragments
            .where((f) => f.origin.dx > 1000)
            .toSet();
        final next = cache.resolve(catalog, pieces);
        expect(next.fragments.where((f) => distant.contains(f)), isNotEmpty);
        final oracle = ForestBlockCache().resolve(catalog, pieces);
        for (var y = 8.0; y < 256; y += 16) {
          for (var x = 8.0; x < 1664; x += 16) {
            final point = Offset(x, y);
            expect(
              next.land.contains(point),
              oracle.land.contains(point),
              reason: '$point',
            );
          }
        }
        previous = next;
      }
    },
  );
  test(
    'station and occupancy changes agree with fresh scene after repeated deltas',
    () async {
      final catalog = await ForestCatalog.load();
      await catalog.prepareTemplates({
        'straight_meadow',
        'straight_gorge',
        'fenyszovo_3x3',
      });
      const near = ForestPiece(Cell(0, 0), 'straight_meadow');
      const far = ForestPiece(Cell(12, 0), 'straight_meadow');
      const station = ForestPiece(Cell(2, 0), 'fenyszovo_3x3');
      const gorge = ForestPiece(Cell(1, 0), 'straight_gorge');
      final cache = ForestBlockCache();
      final cases = [
        (pieces: [near, far], occupied: <Cell>{}),
        (pieces: [near, gorge, far], occupied: <Cell>{}),
        (pieces: [near, station, far], occupied: <Cell>{const Cell(1, 1)}),
        (pieces: [near, far], occupied: <Cell>{}),
      ];
      for (final item in cases) {
        final actual = cache.resolve(
          catalog,
          item.pieces,
          occupied: item.occupied,
        );
        final fresh = ForestBlockCache().resolve(
          catalog,
          item.pieces,
          occupied: item.occupied,
        );
        for (var y = 7.0; y < 512; y += 17) {
          for (var x = 7.0; x < 1664; x += 17) {
            final point = Offset(x, y);
            expect(
              actual.land.contains(point),
              fresh.land.contains(point),
              reason: '$point',
            );
          }
        }
        List<String> marks(ForestGeometry geometry) => [
          for (final mark in geometry.marks)
            '${mark.sprite.asset}|${mark.worldPin}|${mark.scale}|${mark.rotation}|${mark.shore}',
        ]..sort();
        expect(marks(actual), marks(fresh));
        expect(actual.debugLocalOverlayDepth, lessThanOrEqualTo(1));
        expect(actual.debugRetainedSceneDepth, lessThanOrEqualTo(2));
      }
    },
  );
  test('legacy control rebuilds fragments after a direct edit', () async {
    final catalog = await ForestCatalog.load();
    await catalog.prepareTemplates({'straight_meadow', 'curve_meadow'});
    final cache = ForestBlockCache(incremental: false);
    const near = ForestPiece(Cell(0, 0), 'straight_meadow');
    const far = ForestPiece(Cell(12, 0), 'straight_meadow');
    final before = cache.resolve(catalog, [near, far]);
    final oldFar = before.fragments.where((f) => f.origin.dx > 1000).toSet();
    final after = cache.resolve(catalog, [
      near,
      const ForestPiece(Cell(1, 0), 'curve_meadow'),
      far,
    ]);
    expect(after.fragments.where(oldFar.contains), isEmpty);
  });
}
