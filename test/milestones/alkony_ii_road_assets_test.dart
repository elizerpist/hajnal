import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

void main() {
  testWidgets(
    'all Extended and Basic dusk roads reach ports in four rotations',
    (tester) async {
      await tester.runAsync(() async {
        final catalog = await ForestCatalog.load();
        final roads = <({String path, TileType type, bool basic})>[
          for (final art in catalog.artworks.values.where(
            (art) =>
                art.id.startsWith('straight_') ||
                art.id.startsWith('curve_') ||
                art.id.startsWith('tee_'),
          ))
            (
              path: MapArtworkTheme.dusk.asset(art.ground),
              type: TileType.values.byName(art.id.split('_').first),
              basic: false,
            ),
          for (final type in TileType.values)
            (
              path:
                  'assets/artwork/milestones/dusk/legacy/road_${type.name}.svg',
              type: type,
              basic: true,
            ),
        ];
        expect(roads, hasLength(12));
        final pictures = ForestPictureCatalog();
        expect(await pictures.prepare(roads.map((road) => road.path)), isTrue);
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        for (var row = 0; row < roads.length; row++) {
          for (var turn = 0; turn < 4; turn++) {
            expect(
              pictures.draw(
                canvas,
                roads[row].path,
                ui.Rect.fromLTWH(turn * 128, row * 128, 128, 128),
                quarterTurns: turn,
              ),
              isTrue,
            );
          }
        }
        final picture = recorder.endRecording();
        final image = await picture.toImage(512, 128 * roads.length);
        final pixels = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        for (var row = 0; row < roads.length; row++) {
          for (var turn = 0; turn < 4; turn++) {
            final mask = PathRules.mask(roads[row].type, turn);
            for (var side = 0; side < 4; side++) {
              if ((mask & (1 << side)) == 0) continue;
              final x = turn * 128 + const [64, 125, 64, 2][side];
              final y = row * 128 + const [2, 64, 125, 64][side];
              final offset = (y * 512 + x) * 4;
              expect(
                [
                  pixels.getUint8(offset),
                  pixels.getUint8(offset + 1),
                  pixels.getUint8(offset + 2),
                  pixels.getUint8(offset + 3),
                ],
                roads[row].basic ? [255, 220, 154, 255] : [255, 215, 141, 255],
                reason: '${roads[row].path}, turn=$turn, side=$side',
              );
            }
          }
        }
        image.dispose();
        picture.dispose();
        pictures.dispose();
      });
    },
  );
}
