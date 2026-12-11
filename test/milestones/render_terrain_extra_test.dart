import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/dusk_surface.dart';
import 'package:hajnal/features/milestones/presentation/forest_geometry.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('shared extra land preserves baseline basic mask', () async {
    final catalog = await ForestCatalog.load();
    final pictures = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    await pictures.prepareDuskMaterials();
    final geometry = ForestGeometry(catalog, []);
    final basic = [
      (
        cell: const Cell(0, 0),
        road: 'road_straight.svg',
        turns: 0,
        preview: false,
      ),
    ];
    final baseline = DuskSurface(
      geometry,
      basic,
      null,
      pictures.duskMaterials!,
    );
    final extra = DuskExtraLand(geometry, basic, null, pictures.duskMaterials!);
    for (var y = 0.0; y < 128; y += 4) {
      for (var x = 0.0; x < 128; x += 4) {
        final point = Offset(x, y);
        expect(extra.land.contains(point), baseline.extraLand.contains(point));
      }
    }
  });
  test('extra land retains distant source paths on a local edit', () async {
    final catalog = await ForestCatalog.load();
    final pictures = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    await pictures.prepareDuskMaterials();
    final geometry = ForestGeometry(catalog, []);
    final near = (
      cell: const Cell(0, 0),
      road: 'road_straight.svg',
      turns: 0,
      preview: false,
    );
    final far = (
      cell: const Cell(12, 0),
      road: 'road_straight.svg',
      turns: 0,
      preview: false,
    );
    final cache = DuskExtraLandCache();
    final first = DuskExtraLand(
      geometry,
      [near, far],
      null,
      pictures.duskMaterials!,
      cache: cache,
    );
    final farSource = first.sources.firstWhere(
      (source) => source.bounds.left > 1000,
    );
    final changed = (
      cell: const Cell(1, 0),
      road: 'road_curve.svg',
      turns: 0,
      preview: false,
    );
    final second = DuskExtraLand(
      geometry,
      [near, changed, far],
      null,
      pictures.duskMaterials!,
      cache: cache,
    );
    final after = second.sources.firstWhere(
      (source) => source.key == farSource.key,
    );
    expect(identical(farSource.path, after.path), isTrue);
  });
  test(
    'individual basic and connector sources reproduce shared combined land',
    () async {
      final catalog = await ForestCatalog.load();
      final pictures = ForestPictureCatalog();
      addTearDown(pictures.dispose);
      await pictures.prepareDuskMaterials();
      final geometry = ForestGeometry(catalog, [
        const ForestPiece(Cell(1, 0), 'straight_meadow'),
      ]);
      final pieces = [
        (
          cell: const Cell(0, 0),
          road: 'road_straight.svg',
          turns: 0,
          preview: false,
        ),
        (
          cell: const Cell(0, 1),
          road: 'road_straight.svg',
          turns: 0,
          preview: false,
        ),
      ];
      final extra = DuskExtraLand(
        geometry,
        pieces,
        null,
        pictures.duskMaterials!,
      );
      var union = Path();
      for (final source in extra.sources) {
        union = Path.combine(PathOperation.union, union, source.path);
      }
      for (var y = -4.0; y < 260; y += 3) {
        for (var x = -4.0; x < 260; x += 3) {
          final point = Offset(x, y);
          expect(
            union.contains(point),
            extra.land.contains(point),
            reason: '$point',
          );
        }
      }
    },
  );
}
