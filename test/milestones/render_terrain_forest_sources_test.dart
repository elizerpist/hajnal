import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/forest_geometry.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/prepared_forest_sources.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'preview overlay retains world path identity for distant forest fragments',
    () async {
      final catalog = await ForestCatalog.load();
      await catalog.prepareTemplates({'straight_meadow', 'curve_meadow'});
      final geometryCache = ForestBlockCache();
      final adapter = PreparedForestSources();
      final first = geometryCache.resolve(catalog, [
        const ForestPiece(Cell(0, 0), 'straight_meadow'),
        const ForestPiece(Cell(12, 0), 'straight_meadow'),
      ]);
      final before = adapter.resolve(first);
      final second = geometryCache.resolve(catalog, [
        const ForestPiece(Cell(0, 0), 'straight_meadow'),
        const ForestPiece(Cell(12, 0), 'straight_meadow'),
      ], preview: const ForestPiece(Cell(1, 0), 'curve_meadow'));
      final after = adapter.resolve(second);
      final far = before.firstWhere((source) => source.bounds.left > 1000);
      final reused = after.firstWhere((source) => source.key == far.key);
      expect(identical(far.path, reused.path), isTrue);
      expect(
        far.path.contains(const Offset(12 * 128 + 64, 64)),
        first.land.contains(const Offset(12 * 128 + 64, 64)),
      );
    },
  );
}
