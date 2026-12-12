import 'historical_board_fixture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

// Independent exhaustive construction: enumerate complete legal boards, not
// the allocation engine's frontier or Manhattan pruning.
int? minimumRoads(List<WaterTile> initial, Cell anchor, int size) {
  const dx = [0, 1, 0, -1], dy = [-1, 0, 1, 0];
  final occupied = <Cell>{
    for (var y = 0; y < size; y++)
      for (var x = 0; x < size; x++) Cell(anchor.column + x, anchor.row + y),
  };
  final gateCells = [
    anchor,
    Cell(anchor.column + size - 1, anchor.row),
    Cell(anchor.column + size - 1, anchor.row + size - 1),
    Cell(anchor.column, anchor.row + size - 1),
  ];
  Cell neighbor(Cell c, int side) =>
      Cell(c.column + dx[side], c.row + dy[side]);
  bool arrived(Map<Cell, int> grid) {
    for (var side = 0; side < 4; side++) {
      final road = neighbor(gateCells[side], side);
      if (road != historicalRoot.anchor &&
          ((grid[road] ?? 0) & (1 << ((side + 2) % 4))) != 0) {
        return true;
      }
    }
    return false;
  }

  var boards = <Map<Cell, int>>[
    {
      historicalRoot.anchor: 2,
      for (final t in initial)
        Cell(t.column, t.row): PathRules.mask(t.type, t.turns),
    },
  ];
  for (var cost = 0; cost <= 3; cost++) {
    final nextBoards = <Map<Cell, int>>[];
    for (final grid in boards) {
      if (arrived(grid)) return cost;
      if (cost == 3) continue;
      final frontier = <Cell>{};
      for (final source in grid.entries) {
        for (var side = 0; side < 4; side++) {
          final c = neighbor(source.key, side);
          if ((source.value & (1 << side)) != 0 &&
              c.column >= 0 &&
              c.column < WaterBoard.size &&
              c.row >= 0 &&
              c.row < WaterBoard.size &&
              !occupied.contains(c) &&
              !grid.containsKey(c)) {
            frontier.add(c);
          }
        }
      }
      for (final cell in frontier) {
        for (final type in TileType.values) {
          for (var turn = 0; turn < 4; turn++) {
            final value = PathRules.mask(type, turn);
            var valid = true;
            for (var side = 0; side < 4; side++) {
              final other = grid[neighbor(cell, side)];
              if (other != null &&
                  ((value >> side) & 1) != ((other >> ((side + 2) % 4)) & 1)) {
                valid = false;
                break;
              }
            }
            if (valid) nextBoards.add({...grid, cell: value});
          }
        }
      }
    }
    boards = nextBoards;
  }
  return null;
}

void main() {
  const large = Cell(8, 5);
  const small = Cell(8, 6);
  final roads = [
    for (var x = 5; x <= 7; x++) WaterTile(x, 6, TileType.straight, 0),
  ];

  test(
    'large footprint gates and external targets follow the specification',
    () {
      final footprint = CinemaFootprint(large, 2);
      expect(footprint.cells, {
        const Cell(8, 5),
        const Cell(9, 5),
        const Cell(8, 6),
        const Cell(9, 6),
      });
      expect(footprint.gates.map((gate) => gate.neighbor).toList(), [
        const Cell(8, 4),
        const Cell(10, 5),
        const Cell(9, 7),
        const Cell(7, 6),
      ]);
      for (final (anchor, size, exits) in [
        (small, 1, {const Cell(8, 5), const Cell(9, 6), const Cell(8, 7)}),
        (large, 2, {const Cell(8, 4), const Cell(10, 5), const Cell(9, 7)}),
      ]) {
        expect(
          PathRules.arrives(
            roads.take(2).toList(),
            anchor,
            cinemaSize: size,
            stations: [historicalRoot],
          ),
          isFalse,
        );
        expect(
          PathRules.arrives(
            roads,
            anchor,
            cinemaSize: size,
            stations: [historicalRoot],
          ),
          isTrue,
        );
        final targets = <Cell>{};
        for (final type in TileType.values) {
          targets.addAll(
            PathRules.targets(
              roads,
              type,
              cinema: anchor,
              cinemaSize: size,
              stations: [historicalRoot],
            ).keys,
          );
        }
        expect(targets, exits);
      }
    },
  );

  test('road through cinema remains connected and can continue', () {
    final east = [...roads, const WaterTile(10, 5, TileType.straight, 0)];
    expect(
      PathRules.compatible(
        east,
        cinema: large,
        cinemaSize: 2,
        stations: [historicalRoot],
      ),
      isTrue,
    );
    expect(historicalCompatible(east), isFalse);
    expect(
      PathRules.network(east, stations: [historicalRoot]).reachableRoads,
      isNot(contains(const Cell(10, 5))),
    );
    expect(
      PathRules.targets(
        east,
        TileType.straight,
        cinema: large,
        cinemaSize: 2,
        stations: [historicalRoot],
      ).keys,
      contains(const Cell(11, 5)),
    );
    expect(
      PathRules.targets(
        roads,
        TileType.straight,
        cinema: large,
        cinemaSize: 2,
        stations: [historicalRoot],
      )[const Cell(10, 5)],
      [0],
    );
    expect(
      PathRules.closes(
        roads.take(2).toList(),
        roads.last,
        cinema: large,
        cinemaSize: 2,
        stations: [historicalRoot],
      ),
      isFalse,
    );
  });

  test('wrong direction or a non-gate adjacency does not open cinema', () {
    final wrong = [const WaterTile(5, 6, TileType.curve, 3)];
    expect(
      PathRules.arrives(wrong, const Cell(5, 5), stations: [historicalRoot]),
      isFalse,
    );
    final adjacent = [const WaterTile(5, 6, TileType.straight, 0)];
    expect(
      PathRules.arrives(
        adjacent,
        const Cell(5, 5),
        cinemaSize: 2,
        stations: [historicalRoot],
      ),
      isFalse,
    );
    expect(
      PathRules.compatible(
        adjacent,
        cinema: const Cell(5, 5),
        cinemaSize: 2,
        stations: [historicalRoot],
      ),
      isFalse,
    );
  });

  test('deployment uses whole footprint and exact three real roads', () {
    final largeCandidates = PathRules.cinemaCandidates(
      [],
      size: 2,
      stations: [historicalRoot],
    );
    expect(largeCandidates, contains(large));
    expect(largeCandidates, isNot(contains(const Cell(13, 6))));
    expect(
      PathRules.cinemaCandidates(
        [],
        size: 2,
        preview: const Cell(9, 6),
        stations: [historicalRoot],
      ),
      isNot(contains(large)),
    );
    expect(
      PathRules.cinemaCandidates([], stations: [historicalRoot]),
      contains(small),
    );
    expect(
      PathRules.cinemaCandidates(
        roads.take(2).toList(),
        size: 2,
        stations: [historicalRoot],
      ),
      isNot(contains(large)),
    );
  });
  test(
    'independent exhaustive construction distinguishes D0 to D3 and unreachable',
    () {
      final oneRoad = [const WaterTile(5, 6, TileType.straight, 0)];
      expect(minimumRoads(oneRoad, const Cell(6, 6), 1), 0);
      expect(minimumRoads([], const Cell(6, 6), 1), 1);
      expect(minimumRoads([], const Cell(7, 6), 1), 2);
      expect(minimumRoads([], small, 1), 3);
      expect(minimumRoads([], const Cell(9, 6), 1), isNull);
      expect(minimumRoads([], large, 2), 3);
      for (final size in [1, 2]) {
        final actual = PathRules.cinemaCandidates(
          [],
          size: size,
          stations: [historicalRoot],
        ).toSet();
        for (var x = 5; x <= 10; x++) {
          for (var y = 3; y <= 8; y++) {
            final anchor = Cell(x, y);
            final footprint = CinemaFootprint(anchor, size);
            final marginClear = footprint.cells.every(
              (c) => (c.column - 4).abs() + (c.row - 6).abs() > 1,
            );
            final expected = marginClear && minimumRoads([], anchor, size) == 3;
            expect(
              actual.contains(anchor),
              expected,
              reason: 'size=$size anchor=($x,$y)',
            );
          }
        }
      }
    },
  );
  test('each large gate becomes reachable only by its outward road', () {
    const start = WaterTile(5, 6, TileType.straight, 0);
    final paths = <List<WaterTile>>[
      [
        start,
        const WaterTile(6, 6, TileType.curve, 0),
        const WaterTile(6, 5, TileType.straight, 1),
        const WaterTile(6, 4, TileType.curve, 2),
        const WaterTile(7, 4, TileType.straight, 0),
        const WaterTile(8, 4, TileType.curve, 3),
      ],
      [
        start,
        const WaterTile(6, 6, TileType.curve, 0),
        const WaterTile(6, 5, TileType.straight, 1),
        const WaterTile(6, 4, TileType.straight, 1),
        const WaterTile(6, 3, TileType.curve, 2),
        const WaterTile(7, 3, TileType.straight, 0),
        const WaterTile(8, 3, TileType.straight, 0),
        const WaterTile(9, 3, TileType.straight, 0),
        const WaterTile(10, 3, TileType.curve, 3),
        const WaterTile(10, 4, TileType.straight, 1),
        const WaterTile(10, 5, TileType.curve, 0),
      ],
      [
        start,
        const WaterTile(6, 6, TileType.curve, 3),
        const WaterTile(6, 7, TileType.curve, 1),
        const WaterTile(7, 7, TileType.straight, 0),
        const WaterTile(8, 7, TileType.straight, 0),
        const WaterTile(9, 7, TileType.curve, 0),
      ],
      roads,
    ];
    for (final path in paths) {
      for (var i = 0; i < path.length; i++) {
        final before = path.take(i).toList();
        final t = path[i];
        expect(
          PathRules.targets(
            before,
            t.type,
            cinema: large,
            cinemaSize: 2,
            stations: [historicalRoot],
          )[Cell(t.column, t.row)],
          contains(t.turns),
          reason: 'step $i',
        );
        expect(
          PathRules.arrives(
            before,
            large,
            cinemaSize: 2,
            stations: [historicalRoot],
          ),
          isFalse,
        );
      }
      expect(
        PathRules.compatible(
          path,
          cinema: large,
          cinemaSize: 2,
          stations: [historicalRoot],
        ),
        isTrue,
      );
      expect(
        PathRules.arrives(
          path,
          large,
          cinemaSize: 2,
          stations: [historicalRoot],
        ),
        isTrue,
      );
    }
  });
}
