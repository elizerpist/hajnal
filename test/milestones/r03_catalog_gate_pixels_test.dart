import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';

ui.Offset _edge(Cell cell, int side) => ui.Offset(
  cell.column + const <double>[.5, 1, .5, 0][side],
  cell.row + const <double>[0, .5, 1, .5][side],
);

void main() {
  testWidgets('all nine rendered SVG road variants reach their rotated edges', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final definitions = await ForestCatalog.load();
      final variants = definitions.artworks.values
          .where(
            (art) =>
                art.id.startsWith('straight_') ||
                art.id.startsWith('curve_') ||
                art.id.startsWith('tee_'),
          )
          .toList();
      expect(variants, hasLength(9));
      final pictures = ForestPictureCatalog();
      expect(await pictures.prepare(variants.map((art) => art.ground)), isTrue);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      for (var row = 0; row < variants.length; row++) {
        for (var turn = 0; turn < 4; turn++) {
          expect(
            pictures.draw(
              canvas,
              variants[row].ground,
              ui.Rect.fromLTWH(turn * 128, row * 128, 128, 128),
              quarterTurns: turn,
            ),
            isTrue,
          );
        }
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(512, 128 * variants.length);
      final pixels = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      for (var row = 0; row < variants.length; row++) {
        final type = TileType.values.byName(variants[row].id.split('_').first);
        for (var turn = 0; turn < 4; turn++) {
          final mask = PathRules.mask(type, turn);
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
              ],
              [243, 223, 178],
              reason: '${variants[row].id} quarter turn $turn edge $side',
            );
            final cell = Cell(6, 6);
            final neighbor = Cell(
              cell.column + const [0, 1, 0, -1][side],
              cell.row + const [-1, 0, 1, 0][side],
            );
            expect(_edge(cell, side), _edge(neighbor, (side + 2) % 4));
          }
        }
      }
      image.dispose();
      picture.dispose();
      pictures.dispose();
    });
  });

  test(
    'each supported station gate and its neighbor identify one grid edge',
    () {
      for (final definition in stationDefinitions.values) {
        for (final size in definition.allowedSizes) {
          for (final anchor in [
            const Cell(4, 4),
            const Cell(1, 1),
            const Cell(10, 9),
          ]) {
            final station = CinemaFootprint(anchor, size, key: definition.key);
            for (final gate in station.gates) {
              expect(
                _edge(gate.cell, gate.side),
                _edge(gate.neighbor, (gate.side + 2) % 4),
                reason: '${definition.key} $size at $anchor gate ${gate.side}',
              );
            }
          }
        }
      }
    },
  );
}
