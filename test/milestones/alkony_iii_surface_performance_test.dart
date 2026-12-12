import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/dusk_surface.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'support/osveny_fixture.dart';

// Added after the historical surface-parity oracle was recorded.
const _newStationArtworks = <String>{
  'forditott_obszervatorium_1x1',
  'forditott_obszervatorium_2x2',
  'forditott_obszervatorium_3x3',
  'csillagvonat_1x1',
  'csillagvonat_2x2',
  'csillagvonat_3x3',
};

// ARM/x86 Skia path sampling differs by float32 rounding (observed up to 0.000122
// world units). Keep subpixel tolerance; normal direction and edge order matter.
bool _sameEdge(List<dynamic> a, List<dynamic> b) =>
    a.length == 8 &&
    b.length == 8 &&
    List.generate(
      8,
      (i) => i,
    ).every((i) => ((a[i] as num) - (b[i] as num)).abs() <= 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'parity tolerance rejects every saved inverted-normal counterexample',
    () {
      final rejected =
          jsonDecode(
                File(
                  'evidence/alkony-iii/lag/surface-parity-rejected-trial.json',
                ).readAsStringSync(),
              )
              as Map;
      expect(rejected, hasLength(14));
      for (final entry in rejected.entries) {
        final first = (entry.value as Map)['first'] as Map;
        expect(
          _sameEdge(first['actual'] as List, first['expected'] as List),
          isFalse,
          reason: entry.key as String,
        );
      }
      // Exact final short-edge pair reported by the x86 CI runner.
      expect(
        _sameEdge(
          [
            286202301,
            266391968,
            286279266,
            266432617,
            467018,
            -884248,
            1030000000,
            1030087036,
          ],
          [
            286202209,
            266391907,
            286279266,
            266432617,
            467131,
            -884188,
            1030000000,
            1030087158,
          ],
        ),
        isTrue,
      );
      final edge = [0, 0, 0, 0, 1000000, 0, 0, 0];
      expect(_sameEdge(edge, [30, 0, 0, 0, 1000000, 0, 0, 0]), isTrue);
      expect(_sameEdge(edge, [201, 0, 0, 0, 1000000, 0, 0, 0]), isFalse);
    },
  );
  test('warm full contour preparation and complete edge/UV/normal parity', () async {
    final directory = Directory(
      '${Platform.environment['OSVENY_EVIDENCE_ROOT'] ?? 'evidence/osveny-trace-v2'}/surface',
    )..createSync(recursive: true);
    final catalog = await ForestCatalog.load();
    final pictures = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    await pictures.prepareDuskMaterials();
    final actual = <String, Object>{};
    final samples = <String, List<int>>{};
    for (final roads in [8, 50]) {
      final state = osvenyStationFixture(roads);
      final pieces = [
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
        const ForestPiece(Cell(8, 3), 'fenyszovo_3x3'),
      ];
      await catalog.prepareTemplates(pieces.map((p) => p.artworkId).toSet());
      final geometry = ForestBlockCache().resolve(catalog, pieces);
      DuskSurface surface() =>
          DuskSurface(geometry, [], null, pictures.duskMaterials!);
      final warm = surface();
      final diagnosticClock = Stopwatch()..start();
      Map<String, Object?>? diagnostic;
      final measured = DuskSurface(
        geometry,
        [],
        null,
        pictures.duskMaterials!,
        diagnosticNow: () => diagnosticClock.elapsedMicroseconds,
        onPrepared: (stats) => diagnostic = stats,
      );
      expect(
        measured.shore,
        warm.shore,
        reason: 'instrumentation preserves every coordinate, UV and normal',
      );
      expect(diagnostic!['surface_contains_count'], greaterThan(0));
      expect(diagnostic!['surface_union_count'], greaterThan(0));
      actual['$roads'] = [
        for (final edge in warm.shore)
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
      samples['$roads'] = [];
      for (var i = 0; i < 10; i++) {
        final clock = Stopwatch()..start();
        final result = surface();
        samples['$roads']!.add(clock.elapsedMicroseconds);
        expect(result.shore.length, warm.shore.length);
      }
    }
    await catalog.prepareTemplates(catalog.artworks.keys.toSet());
    for (final art in catalog.artworks.values) {
      final geometry = ForestGeometry(catalog, [
        ForestPiece(const Cell(2, 2), art.id),
      ]);
      final surface = DuskSurface(geometry, [], null, pictures.duskMaterials!);
      actual[art.id] = [
        for (final edge in surface.shore)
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
    final label = Platform.environment['ALKONY_III_LABEL'] ?? 'ci-control';
    File('${directory.path}/surface-$label.json').writeAsStringSync(
      jsonEncode({
        'environment':
            'Ubuntu proot ARM64 software Flutter test debug JIT; fixed full persistent geometry/materials; CPU preparation only',
        'samples_us': samples,
      }),
    );
    final oracle = File('evidence/alkony-iii/lag/surface-parity.json');
    if (Platform.environment['RECORD_ALKONY_III_SURFACE'] == '1') {
      oracle.writeAsStringSync(jsonEncode(actual));
    } else {
      final expected = jsonDecode(oracle.readAsStringSync()) as Map;
      expect(expected.keys.toSet().intersection(_newStationArtworks), isEmpty);
      expect(
        actual.keys.toSet(),
        {...expected.keys.cast<String>(), ..._newStationArtworks},
        reason: 'all historical surfaces and exactly six new artworks',
      );
      for (final id in _newStationArtworks) {
        final rows = actual[id] as List;
        expect(rows, isNotEmpty, reason: '$id has a prepared shoreline');
        for (final row in rows) {
          expect(row, hasLength(8), reason: '$id edge/normal/UV fields');
          expect((row as List).whereType<int>(), hasLength(8), reason: id);
        }
      }
      final differences = <String, Object>{};
      for (final entry in expected.entries) {
        final rows = actual[entry.key] as List;
        final previous = entry.value as List;
        final mismatches = [
          for (var i = 0; i < rows.length; i++)
            if (i >= previous.length ||
                !_sameEdge(rows[i] as List, previous[i] as List))
              i,
        ];
        if (mismatches.isNotEmpty || rows.length != previous.length) {
          final first = mismatches.firstOrNull;
          differences[entry.key] = {
            'edgeCount': rows.length,
            'changed': mismatches.length,
            if (first != null)
              'first': {
                'index': first,
                'actual': rows[first],
                'expected': previous[first],
              },
          };
        }
      }
      File(
        '${directory.path}/surface-parity-$label.json',
      ).writeAsStringSync(jsonEncode(differences));
      expect(
        differences,
        isEmpty,
        reason:
            'complete pre-change edge order/count, coordinates/UV (0.0002), normals (0.0002)',
      );
    }
  });
}
