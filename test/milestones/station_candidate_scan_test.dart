import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

const edgeRoot = StationFootprint(Cell(12, 7), 1, key: 'lookout');
const edgeRoads = [
  WaterTile(13, 7, TileType.straight, 0),
  WaterTile(14, 7, TileType.straight, 0),
  WaterTile(15, 7, TileType.straight, 0),
];

List<WaterTile> fragmentedRoads() => [
  for (var y = 0; y < WaterBoard.size; y += 2)
    for (var x = 0; x < WaterBoard.size; x++)
      if (x != 0 || y != 0)
        WaterTile(
          x,
          y,
          x == 1 && y == 0 ? TileType.curve : TileType.straight,
          x == 1 && y == 0 ? 3 : 1,
        ),
];

List<WaterTile> fullRoads({Cell? hole}) => [
  for (var y = 0; y < WaterBoard.size; y++)
    for (var x = 0; x < WaterBoard.size; x++)
      if ((x != 0 || y != 0) && Cell(x, y) != hole)
        WaterTile(x, y, TileType.straight, 0),
];

// A single 3x3 hole; every surrounding occupied port matches Holdsteg's gates.
List<WaterTile> singleDockFootprintRoads() {
  final masks = <(int, int), int>{
    (13, 0): 12,
    for (var y = 1; y < 14; y++) (13, y): 13,
    (4, 3): 14,
    (3, 4): 12,
    (3, 5): 9,
    (7, 5): 6,
    (7, 6): 5,
    (8, 6): 6,
    (6, 7): 9,
    (7, 7): 5,
    (8, 7): 5,
    (9, 7): 6,
    (7, 8): 9,
    (8, 8): 5,
    (9, 8): 5,
    (10, 8): 6,
    (8, 9): 9,
    (9, 9): 5,
    (10, 9): 5,
    (11, 9): 6,
    (9, 10): 9,
    (10, 10): 5,
    (11, 10): 5,
    (12, 10): 6,
    (10, 11): 9,
    (11, 11): 5,
    (12, 11): 3,
    (11, 12): 9,
    (12, 12): 6,
    (12, 13): 11,
  };
  return [
    for (var y = 0; y < WaterBoard.size; y++)
      for (var x = 0; x < WaterBoard.size; x++)
        if ((x != 0 || y != 0) && !(x >= 4 && x <= 6 && y >= 4 && y <= 6))
          for (final (type, turns) in [
            [
              for (final type in TileType.values)
                for (var turns = 0; turns < 4; turns++)
                  if (PathRules.mask(type, turns) ==
                      (masks[(x, y)] ??
                          (x >= 14 ? 5 : (y >= 14 && x == 13 ? 13 : 10))))
                    (type, turns),
            ].first,
          ])
            WaterTile(x, y, type, turns),
  ];
}

void main() {
  test(
    'native edge fixture counts and deterministic disconnected fallback',
    () {
      final scan = PathRules.stationCandidates(
        [const WaterTile(15, 7, TileType.straight, 0)],
        size: 3,
        milestone: moonDock,
        stations: [const StationFootprint(Cell(14, 7), 1, key: 'lookout')],
      );
      expect(scan.availability.freeCells, 254);
      expect(scan.availability.freeFootprints, 190);
      expect(scan.availability.geometryCompatible, 187);
      expect(scan.exact, isEmpty);
      expect(scan.fallback, StationFallback.freePort);
      expect(scan.options.first, const Cell(0, 0));
      expect(scan.discardPreview, isFalse);
    },
  );
  test('fragmented is not full and available sizes have separate reasons', () {
    final fit = PathRules.stationAvailability(
      fragmentedRoads(),
      milestone: moonDock,
      stations: [const StationFootprint(Cell(0, 0), 1, key: 'lookout')],
    );
    expect(fit[1]!.freeCells, 128);
    expect(fit[1]!.freeFootprints, 128);
    expect(fit[1]!.geometryCompatible, 127);
    expect(fit[1]!.fits, isTrue);
    for (final size in [2, 3]) {
      expect(fit[size]!.freeFootprints, 0);
      expect(fit[size]!.failure, StationDeploymentFailure.noFootprint);
    }
  });
  test('full and incompatible ports are different outcomes', () {
    const root = StationFootprint(Cell(0, 0), 1, key: 'lookout');
    final full = PathRules.stationAvailability(fullRoads(), stations: [root]);
    expect(full[1]!.freeCells, 0);
    expect(full[1]!.failure, StationDeploymentFailure.boardFull);
    final hole = PathRules.stationAvailability(
      fullRoads(hole: const Cell(1, 1)),
      stations: [root],
    );
    expect(hole[1]!.freeCells, 1);
    expect(hole[1]!.freeFootprints, 1);
    expect(hole[1]!.failure, StationDeploymentFailure.noCompatiblePort);
  });
  test('invalid size, missing root and corrupt geometry are explicit', () {
    expect(
      PathRules.stationCandidates([], size: 4).availability.failure,
      StationDeploymentFailure.invalidSize,
    );
    expect(
      PathRules.stationCandidates([]).availability.failure,
      StationDeploymentFailure.missingRoot,
    );
    expect(
      PathRules.stationCandidates(
        [const WaterTile(12, 7, TileType.straight, 0)],
        stations: [edgeRoot],
      ).availability.failure,
      StationDeploymentFailure.invalidGeometry,
    );
  });
  test(
    'a trapped saved root permits free-port fallback while new roots keep an in-board exit',
    () {
      final scan = PathRules.stationCandidates(
        [],
        size: 3,
        milestone: moonDock,
        stations: [const StationFootprint(Cell(15, 7), 1, key: 'lookout')],
      );
      expect(scan.availability.fits, isTrue);
      expect(scan.exact, isEmpty);
      expect(scan.fallback, StationFallback.freePort);
      expect(scan.options.first, const Cell(0, 0));
      for (final size in [1, 2, 3]) {
        final expected = [
          for (var y = 0; y <= WaterBoard.size - size; y++)
            for (var x = 0; x < WaterBoard.size - size; x++) Cell(x, y),
        ];
        final root = PathRules.rootCandidates([], size: size);
        final unified = PathRules.stationCandidates(
          [],
          size: size,
          milestone: lookoutStation,
        );
        expect(root, expected);
        expect(unified.options, expected);
        expect(root.every((c) => c.column + size < WaterBoard.size), isTrue);
      }
    },
  );
  test(
    'exact wrapper preserves its filtered ordered list and RNG candidates',
    () {
      const root = StationFootprint(Cell(2, 7), 1, key: 'lookout');
      for (final preview in [null, const Cell(6, 7)]) {
        final scan = PathRules.stationCandidates(
          [],
          size: 1,
          milestone: moonDock,
          preview: preview,
          stations: [root],
        );
        expect(scan.exact, isNotEmpty);
        expect(scan.options, scan.exact);
        expect(scan.fallback, StationFallback.none);
        expect(
          scan.exact,
          PathRules.cinemaCandidates(
            [],
            size: 1,
            milestone: moonDock,
            preview: preview,
            stations: [root],
          ),
        );
        expect(
          scan.exact.map((c) => c.row * WaterBoard.size + c.column).toList(),
          orderedEquals(
            scan.exact.map((c) => c.row * WaterBoard.size + c.column).toList()
              ..sort(),
          ),
        );
      }
    },
  );
  test(
    'last compatible footprint uses bounded connected fallback and may sacrifice preview',
    () {
      final roads = singleDockFootprintRoads();
      const root = StationFootprint(Cell(0, 0), 1, key: 'lookout');
      expect(PathRules.geometryValid(roads, stations: [root]), isTrue);
      expect(
        PathRules.targets(
          roads,
          TileType.straight,
          stations: [root],
        )[const Cell(4, 4)],
        contains(1),
      );
      final scan = PathRules.stationCandidates(
        roads,
        stations: [root],
        milestone: moonDock,
        size: 3,
        preview: const Cell(4, 4),
      );
      expect(scan.availability.freeCells, 9);
      expect(scan.availability.freeFootprints, 1);
      expect(scan.availability.geometryCompatible, 1);
      expect(scan.exact, isEmpty);
      expect(scan.options, [const Cell(4, 4)]);
      expect(scan.fallback, StationFallback.connectable);
      expect(scan.discardPreview, isTrue);
    },
  );
}
