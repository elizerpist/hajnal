import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  test('arrival requires a reachable road opening toward the island', () {
    final roads = [const WaterTile(5, 6, TileType.straight, 0)];
    expect(PathRules.arrives(roads, const Cell(5, 5)), isFalse);
    expect(PathRules.arrives(roads, const Cell(6, 6)), isTrue);
    expect(PathRules.arrives(roads, const Cell(6, 5)), isFalse);
    expect(
      PathRules.arrives([
        const WaterTile(9, 9, TileType.straight, 0),
      ], const Cell(10, 9)),
      isFalse,
    );
  });
  test('bounded search agrees with independent exhaustive legal builds', () {
    final found = <Cell, int>{};
    const dx = [0, 1, 0, -1], dy = [-1, 0, 1, 0];
    void enumerate(List<WaterTile> roads, int cost) {
      final grid = <Cell, int>{
        PathRules.lookout: 2,
        for (final t in roads)
          Cell(t.column, t.row): PathRules.mask(t.type, t.turns),
      };
      for (final e in grid.entries) {
        for (var side = 0; side < 4; side++) {
          final next = Cell(e.key.column + dx[side], e.key.row + dy[side]);
          if ((e.value & (1 << side)) == 0 ||
              next.column < 0 ||
              next.column >= 14 ||
              next.row < 0 ||
              next.row >= 14 ||
              grid.containsKey(next)) {
            continue;
          }
          if (!found.containsKey(next) || found[next]! > cost) {
            found[next] = cost;
          }
        }
      }
      if (cost == 3) return;
      for (final type in TileType.values) {
        for (final target in PathRules.targets(roads, type).entries) {
          for (final turn in target.value) {
            enumerate([
              ...roads,
              WaterTile(target.key.column, target.key.row, type, turn),
            ], cost + 1);
          }
        }
      }
    }

    enumerate([], 0);
    expect(PathRules.cinemaDistances([]), found);
  });
  test('a dense joined network still starts from every open branch', () {
    final roads = [
      const WaterTile(5, 6, TileType.straight, 0),
      const WaterTile(6, 6, TileType.tee, 0),
      const WaterTile(7, 6, TileType.tee, 0),
      const WaterTile(6, 7, TileType.curve, 1),
      const WaterTile(7, 7, TileType.tee, 2),
      const WaterTile(8, 7, TileType.curve, 3),
      const WaterTile(8, 6, TileType.straight, 0),
    ];
    expect(PathRules.compatible(roads), isTrue);
    final distances = PathRules.cinemaDistances(roads);
    expect(distances[const Cell(9, 6)], 0);
    expect(distances[const Cell(10, 6)], 1);
    expect(distances[const Cell(12, 6)], 3);
    expect(PathRules.cinemaCandidates(roads), contains(const Cell(12, 6)));
  });
  final examples =
      jsonDecode(
            File(
              'docs/implementation/merfoldkovek/kertmozi/deploy-peldak.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  for (final example in examples['boards'] as List<dynamic>) {
    test('cinema distances: ${example['name']}', () {
      final roads = [
        for (final row in example['roads'] as List<dynamic>)
          WaterTile(
            row[0] as int,
            row[1] as int,
            TileType.values.byName(row[2] as String),
            row[3] as int,
          ),
      ];
      final previewData = example['unconfirmedPreview'] as List<dynamic>?;
      final preview = previewData == null
          ? null
          : Cell(previewData[0] as int, previewData[1] as int);
      final cinemaData = example['cinema'] as List<dynamic>?;
      if (cinemaData != null) {
        final cinema = Cell(cinemaData[0] as int, cinemaData[1] as int);
        for (final name in ['witness', 'detourWitness']) {
          final witness = example[name] as List<dynamic>?;
          if (witness == null) continue;
          final placed = [...roads];
          for (final row in witness) {
            final tile = WaterTile(
              row[0] as int,
              row[1] as int,
              TileType.values.byName(row[2] as String),
              row[3] as int,
            );
            expect(
              PathRules.targets(placed, tile.type, cinema: cinema)[Cell(
                tile.column,
                tile.row,
              )],
              contains(tile.turns),
              reason: name,
            );
            placed.add(tile);
          }
          expect(PathRules.arrives(placed, cinema), isTrue, reason: name);
        }
      }
      final distances = PathRules.cinemaDistances(roads);
      final candidates = PathRules.cinemaCandidates(roads, preview: preview);
      expect(candidates, hasLength(example['eligibleCellCount'] as int));
      for (final item
          in (example['distancesWithinThree'] as List<dynamic>? ?? [])) {
        final coordinates = item['cell'] as List<dynamic>;
        final cell = Cell(coordinates[0] as int, coordinates[1] as int);
        expect(distances[cell], item['distance'], reason: '$cell');
        expect(candidates.contains(cell), item['eligible'], reason: '$cell');
      }
    });
  }
}
