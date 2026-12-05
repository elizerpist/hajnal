import 'historical_board_fixture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  const cinema = CinemaFootprint(Cell(8, 5), 2);
  final toCinema = <WaterTile>[
    for (var x = 5; x <= 7; x++) WaterTile(x, 6, TileType.straight, 0),
  ];

  test('IT-2: a second station is exactly three legal roads away', () {
    for (final size in [1, 2]) {
      const dock = Cell(9, 10);
      final stations = [historicalRoot, cinema];
      expect(PathRules.compatible(toCinema, stations: stations), isTrue);
      expect(
        PathRules.cinemaCandidates(
          toCinema,
          stations: stations,
          size: size,
          milestone: moonDock,
        ),
        contains(dock),
        reason: 'reachable cinema south gate provides exactly three roads',
      );
      final roads = [...toCinema];
      final both = [
        historicalRoot,
        cinema,
        CinemaFootprint(dock, size, key: 'holdsteg'),
      ];
      for (var y = 7; y <= 9; y++) {
        if (y > 7) {
          expect(
            PathRules.cinemaCandidates(
              roads,
              milestone: moonDock,
              stations: stations,
              size: size,
            ),
            isNot(contains(dock)),
            reason: 'fewer than three new roads remain',
          );
        }
        expect(
          PathRules.targets(roads, TileType.straight, stations: both)[Cell(
            9,
            y,
          )],
          contains(1),
        );
        expect(
          PathRules.arrives(roads, dock, cinemaSize: size, stations: both),
          isFalse,
        );
        roads.add(WaterTile(9, y, TileType.straight, 1));
      }
      expect(PathRules.compatible(roads, stations: both), isTrue);
      expect(
        PathRules.arrives(roads, dock, cinemaSize: size, stations: both),
        isTrue,
      );
      if (size == 2) {
        expect(
          PathRules.targets(
            roads,
            TileType.straight,
            stations: both,
          )[const Cell(11, 10)],
          contains(0),
        );
        roads.add(const WaterTile(11, 10, TileType.straight, 0));
        expect(PathRules.compatible(roads, stations: both), isTrue);
        expect(
          PathRules.targets(roads, TileType.straight, stations: both),
          contains(const Cell(12, 10)),
        );
      }
    }
  });

  test('a shared road can connect both stations at once', () {
    const nearCinema = CinemaFootprint(Cell(8, 5), 1);
    const nearDock = CinemaFootprint(Cell(10, 5), 1, key: 'holdsteg');
    final stations = [historicalRoot, nearCinema, nearDock];
    final roads = <WaterTile>[
      const WaterTile(5, 6, TileType.straight, 0),
      const WaterTile(6, 6, TileType.curve, 3),
      const WaterTile(6, 7, TileType.curve, 1),
      for (var x = 7; x <= 8; x++) WaterTile(x, 7, TileType.straight, 0),
      const WaterTile(9, 7, TileType.curve, 0),
      const WaterTile(9, 6, TileType.straight, 1),
    ];
    expect(
      PathRules.arrives(roads, nearCinema.anchor, stations: stations),
      isFalse,
    );
    expect(
      PathRules.arrives(roads, nearDock.anchor, stations: stations),
      isFalse,
    );
    expect(
      PathRules.targets(roads, TileType.tee, stations: stations)[const Cell(
        9,
        5,
      )],
      contains(0),
    );
    roads.add(const WaterTile(9, 5, TileType.tee, 0));
    expect(PathRules.compatible(roads, stations: stations), isTrue);
    expect(
      PathRules.arrives(roads, nearCinema.anchor, stations: stations),
      isTrue,
    );
    expect(
      PathRules.arrives(roads, nearDock.anchor, stations: stations),
      isTrue,
    );
  });

  test('closed station and non-gate adjacency never shortcut the network', () {
    const closed = CinemaFootprint(Cell(9, 10), 2, key: 'holdsteg');
    // These roads would be connected only if the unconnected dock were treated
    // as a free shortcut from the reached cinema's south gate.
    final floating = [
      ...toCinema,
      const WaterTile(11, 10, TileType.straight, 0),
    ];
    expect(historicalCompatible(floating, stations: [cinema, closed]), isFalse);
    expect(
      PathRules.network(
        floating,
        stations: [historicalRoot, cinema, closed],
      ).reachableRoads,
      isNot(contains(const Cell(11, 10))),
    );
    expect(
      PathRules.arrives(
        floating,
        closed.anchor,
        cinemaSize: 2,
        stations: [historicalRoot, cinema, closed],
      ),
      isFalse,
    );
    // The west neighbor of (9,10) is not a gate of a 2x2 footprint; the west
    // gate is beside (9,11). An east-facing road alone cannot open it.
    const nonGate = CinemaFootprint(Cell(8, 5), 2);
    final adjacent = [
      const WaterTile(5, 6, TileType.straight, 0),
      const WaterTile(6, 6, TileType.straight, 0),
      const WaterTile(7, 6, TileType.curve, 0),
    ];
    expect(
      PathRules.arrives(
        adjacent,
        nonGate.anchor,
        cinemaSize: 2,
        stations: [historicalRoot, nonGate],
      ),
      isFalse,
    );
  });

  test('candidate placement respects the entire other footprint and ghost', () {
    final stations = [historicalRoot, cinema];
    final candidates = PathRules.cinemaCandidates(
      toCinema,
      stations: stations,
      milestone: moonDock,
      size: 2,
    );
    expect(candidates, contains(const Cell(9, 10)));
    expect(candidates, isNot(contains(const Cell(9, 6))));
    expect(
      PathRules.cinemaCandidates(
        toCinema,
        stations: stations,
        milestone: moonDock,
        size: 2,
        preview: const Cell(10, 11),
      ),
      isNot(contains(const Cell(9, 10))),
    );
    expect(
      PathRules.compatible(
        toCinema,
        stations: [
          historicalRoot,
          cinema,
          const CinemaFootprint(Cell(9, 6), 2, key: 'holdsteg'),
        ],
      ),
      isFalse,
    );
  });

  test(
    'distance search may connect a closed station and continue through it',
    () {
      const closed = CinemaFootprint(Cell(7, 6), 1);
      const destination = Cell(7, 9);
      final stations = [historicalRoot, closed];
      final roads = [const WaterTile(5, 6, TileType.straight, 0)];
      expect(
        PathRules.arrives(roads, closed.anchor, stations: stations),
        isFalse,
      );
      expect(
        PathRules.cinemaCandidates(
          roads,
          milestone: moonDock,
          stations: stations,
        ),
        contains(destination),
        reason:
            '(6,6) opens the station, then (7,7) and (7,8) reach the target',
      );
      final both = [
        historicalRoot,
        closed,
        const CinemaFootprint(destination, 1, key: 'holdsteg'),
      ];
      for (final next in [
        const WaterTile(6, 6, TileType.straight, 0),
        const WaterTile(7, 7, TileType.straight, 1),
        const WaterTile(7, 8, TileType.straight, 1),
      ]) {
        expect(
          PathRules.targets(roads, next.type, stations: both)[Cell(
            next.column,
            next.row,
          )],
          contains(next.turns),
        );
        roads.add(next);
      }
      expect(PathRules.arrives(roads, destination, stations: both), isTrue);
    },
  );

  test('historical wrong-facing adjacency is retained but rejected by V5', () {
    final roads = <WaterTile>[
      const WaterTile(5, 6, TileType.straight, 0),
      const WaterTile(6, 6, TileType.tee, 0),
      const WaterTile(7, 6, TileType.curve, 0),
      const WaterTile(7, 5, TileType.curve, 3),
      const WaterTile(6, 5, TileType.straight, 0),
    ];
    const station = CinemaFootprint(Cell(5, 5), 1);
    expect(historicalCompatible(roads, stations: [station]), isTrue);
    expect(
      PathRules.compatible(roads, stations: [historicalRoot, station]),
      isFalse,
    );
    expect(
      PathRules.cinemaCandidates(
        roads.take(2).toList(),
        stations: [historicalRoot],
        preview: const Cell(6, 7),
      ),
      isNot(contains(station.anchor)),
    );
  });
}
