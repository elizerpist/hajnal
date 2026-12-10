import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/dusk_surface.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'shared material is opaque and invariant under fragment origins',
    () async {
      final pictures = ForestPictureCatalog();
      addTearDown(pictures.dispose);
      await pictures.prepareDuskMaterials();
      final material = pictures.duskMaterials!;
      Future<List<int>> pixels(bool fragment) async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        if (fragment) canvas.translate(64, 32);
        canvas.drawRect(
          fragment
              ? const Rect.fromLTWH(-64, -32, 128, 128)
              : const Rect.fromLTWH(0, 0, 128, 128),
          material.meadow(
            origin: fragment ? const Offset(64, 32) : Offset.zero,
          ),
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(128, 128);
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List().toList();
        image.dispose();
        picture.dispose();
        return bytes;
      }

      final whole = await pixels(false);
      expect(await pixels(true), whole);
      expect({for (var i = 3; i < whole.length; i += 4) whole[i]}, {255});
    },
  );
  test(
    'Basic/Extended cinema 1/2 shoulders require two opposing committed earth ports',
    () async {
      final catalog = await ForestCatalog.load();
      final pictures = ForestPictureCatalog();
      addTearDown(pictures.dispose);
      await pictures.prepareDuskMaterials();
      const directions = [
        Offset(0, -1),
        Offset(1, 0),
        Offset(0, 1),
        Offset(-1, 0),
      ];
      for (final size in [1, 2]) {
        for (final basic in [true, false]) {
          final southwest = size == 1 ? 64.0 : 192.0;
          final gates = [
            const Offset(64, 0),
            Offset(size * 128.0, 64),
            Offset(southwest, size * 128.0),
            Offset(0, southwest),
          ];
          for (var side = 0; side < 4; side++) {
            final point = const Offset(4 * 128, 4 * 128) + gates[side];
            final center = point + directions[side] * 64;
            final cell = Cell(
              (center.dx / 128).floor(),
              (center.dy / 128).floor(),
            );
            for (final connected in [true, false]) {
              final turns = (side.isEven ? 1 : 0) + (connected ? 0 : 1);
              final geometry = ForestGeometry(
                catalog,
                basic
                    ? []
                    : [ForestPiece(cell, 'straight_meadow', turns: turns)],
              );
              final surface = DuskSurface(
                geometry,
                basic
                    ? [
                        (
                          cell: cell,
                          road:
                              'assets/artwork/milestones/sea/road_straight.svg',
                          turns: turns,
                          preview: false,
                        ),
                      ]
                    : [],
                (cell: const Cell(4, 4), extent: size, asset: 'unused'),
                pictures.duskMaterials!,
              );
              final tangent = Offset(-directions[side].dy, directions[side].dx);
              expect(
                surface.extraLand.contains(
                  point - directions[side] + tangent * 18,
                ),
                connected,
                reason:
                    'size=$size basic=$basic side=$side connected=$connected',
              );
              if (connected) {
                expect(
                  surface.shore.where(
                    (edge) => ((edge.a + edge.b) / 2 - point).distance < 12,
                  ),
                  isEmpty,
                );
              }
            }
          }
        }
      }
    },
  );
  test(
    'station bridge stays dry and its interior has no coast or changed UV origin',
    () async {
      final catalog = await ForestCatalog.load();
      final pictures = ForestPictureCatalog();
      addTearDown(pictures.dispose);
      await pictures.prepareDuskMaterials();
      final geometry = ForestGeometry(catalog, const [
        ForestPiece(Cell(3, 4), 'viharkertesz_1x1'),
        ForestPiece(Cell(4, 4), 'lookout_1x1'),
      ]);
      final surface = DuskSurface(geometry, [], null, pictures.duskMaterials!);
      const bridge = Offset(4 * 128, 4.5 * 128);
      expect(geometry.land.contains(bridge), isTrue);
      expect(
        surface.shore.where(
          (edge) => ((edge.a + edge.b) / 2 - bridge).distance < 20,
        ),
        isEmpty,
      );
      for (var i = 1; i < surface.shore.length; i++) {
        final previous = surface.shore[i - 1], current = surface.shore[i];
        if ((previous.b - current.a).distance < .001) {
          expect(current.start, closeTo(previous.end, .001));
        }
      }
    },
  );
}
