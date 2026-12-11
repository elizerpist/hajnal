import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

void main() {
  testWidgets('prepared dusk path publishes prepared terrain stats', (
    tester,
  ) async {
    final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
    await tester.runAsync(() => catalog.prepareTemplates({'straight_meadow'}));
    final geometry = ForestBlockCache().resolve(catalog, [
      const ForestPiece(Cell(0, 0), 'straight_meadow'),
    ]);
    final pictures = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    await tester.runAsync(pictures.prepareDuskMaterials);
    final reports = <Map<String, Object?>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 400,
          height: 400,
          child: ForestGround(
            geometry: geometry,
            origin: const Cell(0, 0),
            projection: BoardProjection.flat(),
            perspective: false,
            svgPictures: pictures,
            theme: MapArtworkTheme.dusk,
            usePreparedTerrain: true,
            onPictureStats: reports.add,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      reports.any((report) => report['terrain_mode'] == 'prepared'),
      isTrue,
    );
  });
  testWidgets('switching prepared dusk to classic rebuilds retained ground', (
    tester,
  ) async {
    final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
    await tester.runAsync(() => catalog.prepareTemplates({'straight_meadow'}));
    final geometry = ForestBlockCache().resolve(catalog, [
      const ForestPiece(Cell(0, 0), 'straight_meadow'),
    ]);
    final pictures = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    await tester.runAsync(pictures.prepareDuskMaterials);
    final reports = <Map<String, Object?>>[];
    Widget ground(MapArtworkTheme theme) => MaterialApp(
      home: SizedBox(
        width: 400,
        height: 400,
        child: ForestGround(
          geometry: geometry,
          origin: const Cell(0, 0),
          projection: BoardProjection.flat(),
          perspective: false,
          svgPictures: pictures,
          theme: theme,
          usePreparedTerrain: true,
          onPictureStats: reports.add,
        ),
      ),
    );
    await tester.pumpWidget(ground(MapArtworkTheme.dusk));
    await tester.pump();
    reports.clear();
    await tester.pumpWidget(ground(MapArtworkTheme.classic));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(reports.any((r) => (r['created'] as int? ?? 0) > 0), isTrue);
  });
}
