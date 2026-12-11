import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/dusk_surface.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'support/osveny_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('placement surface separates all suspected preparation phases', () async {
    final catalog = await ForestCatalog.load();
    final pictures = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    await pictures.prepareDuskMaterials();
    final samples = <Map<String, Object?>>[];
    final shores = <String, Object>{};
    for (final roads in [8, 50]) {
      final state = osvenyStationFixture(roads);
      final base = [
        for (final tile in state.tiles)
          ForestPiece(
            Cell(tile.column, tile.row),
            tile.variantId,
            turns: tile.turns,
            seed: tile.visualSeed,
          ),
        for (final station in state.stations.values)
          ForestPiece(
            station.anchor,
            '${station.key}_${station.size}x${station.size}',
          ),
      ];
      for (final action in ['road', 'station']) {
        final added = action == 'road'
            ? const ForestPiece(Cell(11, 7), 'straight_meadow', seed: 8)
            : const ForestPiece(Cell(8, 3), 'fenyszovo_3x3');
        await catalog.prepareTemplates({
          for (final piece in [...base, added]) piece.artworkId,
        });
        // A fresh persistent coast geometry on every actual topology change.
        for (var repetition = -1; repetition < 10; repetition++) {
          final cache = ForestBlockCache();
          DuskSurface(
            cache.resolve(catalog, base),
            [],
            null,
            pictures.duskMaterials!,
          );
          final geometry = cache.resolve(catalog, [...base, added]);
          final clock = Stopwatch()..start();
          Map<String, Object?>? stats;
          final result = DuskSurface(
            geometry,
            [],
            null,
            pictures.duskMaterials!,
            diagnosticNow: () => clock.elapsedMicroseconds,
            onPrepared: (value) => stats = value,
          );
          for (final phase in [
            'surface_geometry_land_us',
            'surface_artwork_mask_us',
            'surface_port_build_us',
            'surface_extra_mask_us',
            'surface_union_us',
            'surface_contour_us',
          ]) {
            expect(stats![phase], isA<int>(), reason: phase);
          }
          if (repetition < 0) continue;
          samples.add({
            'roads': roads,
            'action': action,
            'repetition': repetition,
            'fragmentCount': geometry.fragments.length,
            ...stats!,
          });
          if (repetition == 0) {
            shores['$roads-$action'] = [
              for (final edge in result.shore)
                [
                  edge.a.dx,
                  edge.a.dy,
                  edge.b.dx,
                  edge.b.dy,
                  edge.outward.dx,
                  edge.outward.dy,
                  edge.start,
                  edge.end,
                ].map((v) => (v * 1000000).round()).toList(),
            ];
          }
        }
      }
    }
    final phase = Platform.environment['SURFACE_PHASE'];
    if (phase != null) {
      final directory = Directory('evidence/osveny-hotpaths-holdsteg/surface')
        ..createSync(recursive: true);
      File('${directory.path}/$phase.json').writeAsStringSync(
        jsonEncode({
          'environment':
              'Ubuntu proot ARM64 Flutter test debug/JIT software Skia; CPU preparation only; no phone/engine pairing',
          'fixture':
              'osvenyStationFixture seed466, same four stations, 8/50 roads; road(11,7) or fenyszovo3(8,3); fresh persistent coast cache base->placement every sample; 1 warmup +10 repetitions',
          'samples': samples,
        }),
      );
      final oracle = File('${directory.path}/shore-before.json');
      if (phase == 'before') {
        oracle.writeAsStringSync(jsonEncode(shores));
      } else {
        expect(
          shores,
          jsonDecode(oracle.readAsStringSync()),
          reason: 'every sampled complete edge, normal and UV stays exact',
        );
      }
    }
  });
}
