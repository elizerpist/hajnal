import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

const _root = StationFootprint(Cell(2, 7), 1, key: 'lookout');

bool _reachesWithin(
  List<WaterTile> roads,
  List<StationFootprint> stations,
  String target,
  int remaining,
) {
  if (PathRules.network(
    roads,
    stations: stations,
  ).reachedStationKeys.contains(target)) {
    return true;
  }
  if (remaining == 0) return false;
  for (final type in TileType.values) {
    for (final entry in PathRules.targets(
      roads,
      type,
      stations: stations,
    ).entries) {
      for (final turns in entry.value) {
        if (_reachesWithin(
          [...roads, WaterTile(entry.key.column, entry.key.row, type, turns)],
          stations,
          target,
          remaining - 1,
        )) {
          return true;
        }
      }
    }
  }
  return false;
}

void main() {
  for (final station in [gardenCinema, moonDock, auroraWeaver, vampireCastle]) {
    for (final size in [1, 2, 3]) {
      test(
        '${station.key} ${size}x$size may reconnect an old road for exactly three tiles',
        () {
          final roads = [
            const WaterTile(3, 7, TileType.straight, 0),
            for (var x = 5; x <= 8; x++) WaterTile(x, 7, TileType.straight, 0),
          ];
          final anchor = Cell(11, 8 - size);
          final stations = [
            _root,
            StationFootprint(anchor, size, key: station.key),
          ];
          expect(PathRules.geometryValid(roads, stations: stations), isTrue);
          expect(
            _reachesWithin(roads, stations, station.key, 2),
            isFalse,
            reason: 'the destination must require at least three new roads',
          );
          for (final x in [4, 9, 10]) {
            expect(
              PathRules.targets(
                roads,
                TileType.straight,
                stations: stations,
              )[Cell(x, 7)],
              contains(0),
            );
            roads.add(WaterTile(x, 7, TileType.straight, 0));
          }
          expect(
            PathRules.network(roads, stations: stations).reachedStationKeys,
            contains(station.key),
          );
          final beforeReconnect = [
            const WaterTile(3, 7, TileType.straight, 0),
            for (var x = 5; x <= 8; x++) WaterTile(x, 7, TileType.straight, 0),
          ];
          expect(
            PathRules.cinemaCandidates(
              beforeReconnect,
              stations: [_root],
              milestone: station,
              size: size,
            ),
            contains(anchor),
          );
        },
      );
    }
  }

  test(
    'two detached branches remain eligible and D=2/D=4 destinations do not',
    () {
      final roads = [
        const WaterTile(3, 7, TileType.tee, 0),
        for (var x = 5; x <= 8; x++) WaterTile(x, 7, TileType.straight, 0),
        for (var y = 9; y <= 10; y++) WaterTile(3, y, TileType.straight, 1),
      ];
      expect(PathRules.geometryValid(roads, stations: [_root]), isTrue);
      final candidates = PathRules.cinemaCandidates(roads, stations: [_root]);
      expect(candidates, contains(const Cell(11, 7)));
      expect(candidates, contains(const Cell(3, 13)));
      expect(
        candidates,
        isNot(contains(const Cell(10, 7))),
        reason: 'only two roads needed',
      );
      expect(
        candidates,
        isNot(contains(const Cell(12, 7))),
        reason: 'four roads needed',
      );
      expect(
        PathRules.cinemaCandidates(
          roads,
          stations: [_root],
          preview: const Cell(11, 7),
        ),
        isNot(contains(const Cell(11, 7))),
      );
    },
  );

  test('reconnecting an old station also reaches its detached road branch', () {
    final oldStations = [
      _root,
      const StationFootprint(Cell(7, 7), 1, key: 'garden_cinema'),
    ];
    final destination = const StationFootprint(Cell(10, 7), 1, key: 'holdsteg');
    final stations = [...oldStations, destination];
    final roads = [
      const WaterTile(3, 7, TileType.straight, 0),
      const WaterTile(8, 7, TileType.straight, 0),
      const WaterTile(9, 7, TileType.straight, 0),
    ];
    expect(PathRules.geometryValid(roads, stations: stations), isTrue);
    expect(_reachesWithin(roads, stations, 'holdsteg', 2), isFalse);
    expect(
      PathRules.cinemaCandidates(
        roads,
        stations: oldStations,
        milestone: moonDock,
      ),
      contains(destination.anchor),
    );
    for (final x in [4, 5, 6]) {
      expect(
        PathRules.targets(roads, TileType.straight, stations: stations)[Cell(
          x,
          7,
        )],
        contains(0),
      );
      roads.add(WaterTile(x, 7, TileType.straight, 0));
    }
    expect(
      PathRules.network(roads, stations: stations).reachedStationKeys,
      containsAll(['garden_cinema', 'holdsteg']),
    );
  });

  test('alternating detached roads and old stations are free to reconnect', () {
    final oldStations = [
      const StationFootprint(Cell(0, 7), 1, key: 'lookout'),
      const StationFootprint(Cell(4, 7), 1, key: 'garden_cinema'),
      const StationFootprint(Cell(7, 7), 1, key: 'holdsteg'),
    ];
    final destination = const StationFootprint(
      Cell(10, 7),
      1,
      key: 'fenyszovo',
    );
    final stations = [...oldStations, destination];
    final roads = [
      for (final x in [1, 3, 6, 8]) WaterTile(x, 7, TileType.straight, 0),
    ];
    expect(PathRules.geometryValid(roads, stations: stations), isTrue);
    expect(_reachesWithin(roads, stations, 'fenyszovo', 2), isFalse);
    expect(
      PathRules.cinemaCandidates(
        roads,
        stations: oldStations,
        milestone: auroraWeaver,
      ),
      contains(destination.anchor),
    );
    for (final x in [2, 5, 9]) {
      expect(
        PathRules.targets(roads, TileType.straight, stations: stations)[Cell(
          x,
          7,
        )],
        contains(0),
      );
      roads.add(WaterTile(x, 7, TileType.straight, 0));
    }
    expect(
      PathRules.network(roads, stations: stations).reachedStationKeys,
      containsAll(['garden_cinema', 'holdsteg', 'fenyszovo']),
    );
  });

  test('adjacent old stations also reconnect without extra road cost', () {
    final oldStations = [
      const StationFootprint(Cell(0, 7), 1, key: 'lookout'),
      const StationFootprint(Cell(4, 7), 1, key: 'garden_cinema'),
      const StationFootprint(Cell(5, 7), 1, key: 'holdsteg'),
    ];
    final destination = const StationFootprint(Cell(9, 7), 1, key: 'fenyszovo');
    final stations = [...oldStations, destination];
    final roads = [
      for (final x in [1, 3, 6]) WaterTile(x, 7, TileType.straight, 0),
    ];
    expect(PathRules.geometryValid(roads, stations: stations), isTrue);
    expect(_reachesWithin(roads, stations, 'fenyszovo', 2), isFalse);
    expect(
      PathRules.cinemaCandidates(
        roads,
        stations: oldStations,
        milestone: auroraWeaver,
      ),
      contains(destination.anchor),
    );
    for (final x in [2, 7, 8]) {
      expect(
        PathRules.targets(roads, TileType.straight, stations: stations)[Cell(
          x,
          7,
        )],
        contains(0),
      );
      roads.add(WaterTile(x, 7, TileType.straight, 0));
    }
    expect(
      PathRules.network(roads, stations: stations).reachedStationKeys,
      containsAll(['garden_cinema', 'holdsteg', 'fenyszovo']),
    );
  });
}
