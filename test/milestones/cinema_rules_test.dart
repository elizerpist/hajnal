import 'historical_board_fixture.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  test('arrival requires a reachable road opening toward the island', () {
    final roads = [const WaterTile(5, 6, TileType.straight, 0)];
    expect(
      PathRules.arrives(roads, const Cell(5, 5), stations: [historicalRoot]),
      isFalse,
    );
    expect(
      PathRules.arrives(roads, const Cell(6, 6), stations: [historicalRoot]),
      isTrue,
    );
    expect(
      PathRules.arrives(roads, const Cell(6, 5), stations: [historicalRoot]),
      isFalse,
    );
    expect(
      PathRules.arrives(
        [const WaterTile(9, 9, TileType.straight, 0)],
        const Cell(10, 9),
        stations: [historicalRoot],
      ),
      isFalse,
    );
  });
  test('bounded search agrees with independent exhaustive legal builds', () {
    final found = <Cell, int>{};
    const dx = [0, 1, 0, -1], dy = [-1, 0, 1, 0];
    void enumerate(List<WaterTile> roads, int cost) {
      final grid = <Cell, int>{
        historicalRoot.anchor: 2,
        for (final t in roads)
          Cell(t.column, t.row): PathRules.mask(t.type, t.turns),
      };
      for (final e in grid.entries) {
        for (var side = 0; side < 4; side++) {
          final next = Cell(e.key.column + dx[side], e.key.row + dy[side]);
          if ((e.value & (1 << side)) == 0 ||
              next.column < 0 ||
              next.column >= WaterBoard.size ||
              next.row < 0 ||
              next.row >= WaterBoard.size ||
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
        for (final target in PathRules.targets(
          roads,
          type,
          stations: [historicalRoot],
        ).entries) {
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
    expect(PathRules.cinemaDistances([], stations: [historicalRoot]), found);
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
    expect(PathRules.compatible(roads, stations: [historicalRoot]), isTrue);
    final distances = PathRules.cinemaDistances(
      roads,
      stations: [historicalRoot],
    );
    expect(distances[const Cell(9, 6)], 0);
    expect(distances[const Cell(10, 6)], 1);
    expect(distances[const Cell(12, 6)], 3);
    expect(
      PathRules.cinemaCandidates(roads, stations: [historicalRoot]),
      contains(const Cell(12, 6)),
    );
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
          var witness = example[name] as List<dynamic>?;
          if (witness == null) continue;
          if (name == 'detourWitness') {
            final historical = [
              for (final row in witness)
                WaterTile(
                  row[0] as int,
                  row[1] as int,
                  TileType.values.byName(row[2] as String),
                  row[3] as int,
                ),
            ];
            expect(
              historicalCompatible(
                historical,
                stations: [CinemaFootprint(cinema, 1)],
              ),
              isTrue,
            );
            expect(
              PathRules.compatible(
                historical,
                stations: [historicalRoot, CinemaFootprint(cinema, 1)],
              ),
              isFalse,
            );
            // V5 detour avoids brushing the unopened north gate with a closed side.
            witness = [
              [5, 6, 'curve', 0],
              [5, 5, 'straight', 1],
              [5, 4, 'curve', 2],
              [6, 4, 'straight', 0],
              [7, 4, 'straight', 0],
              [8, 4, 'straight', 0],
              [9, 4, 'curve', 3],
              [9, 5, 'straight', 1],
              [9, 6, 'curve', 0],
            ];
          }
          final placed = [...roads];
          for (final row in witness) {
            final tile = WaterTile(
              row[0] as int,
              row[1] as int,
              TileType.values.byName(row[2] as String),
              row[3] as int,
            );
            expect(
              PathRules.targets(
                placed,
                tile.type,
                cinema: cinema,
                stations: [historicalRoot],
              )[Cell(tile.column, tile.row)],
              contains(tile.turns),
              reason: name,
            );
            placed.add(tile);
          }
          expect(
            PathRules.arrives(placed, cinema, stations: [historicalRoot]),
            isTrue,
            reason: name,
          );
        }
      }
      final distances = PathRules.cinemaDistances(
        roads,
        stations: [historicalRoot],
      );
      final candidates = PathRules.cinemaCandidates(
        roads,
        preview: preview,
        stations: [historicalRoot],
      );
      if (example['name'] == 'two_free_branches_screen_reference') {
        expect(
          example['eligibleCellCount'],
          13,
        ); // Unchanged historical reference.
        expect(candidates, hasLength(12));
        expect(
          candidates,
          isNot(contains(const Cell(5, 5))),
          reason: 'V5 requires reciprocal ports on every occupied shared edge',
        );
      } else {
        expect(candidates, hasLength(example['eligibleCellCount'] as int));
      }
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
