import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  test('clockwise masks and symmetric rotations', () {
    expect(
      [for (var i = 0; i < 4; i++) PathRules.mask(TileType.straight, i)],
      [10, 5, 10, 5],
    );
    expect(
      [for (var i = 0; i < 4; i++) PathRules.mask(TileType.curve, i)],
      [9, 3, 6, 12],
    );
    expect(
      [for (var i = 0; i < 4; i++) PathRules.mask(TileType.tee, i)],
      [14, 13, 11, 7],
    );
  });
  test('both tee ends survive, then converge and warn before closing', () {
    final tiles = <WaterTile>[
      const WaterTile(5, 6, TileType.straight, 0),
      const WaterTile(6, 6, TileType.tee, 0),
    ];
    expect(PathRules.compatible(tiles), isTrue);
    expect(PathRules.targets(tiles, TileType.curve).keys.toSet(), {
      const Cell(7, 6),
      const Cell(6, 7),
    });
    tiles.add(const WaterTile(6, 7, TileType.curve, 1));
    expect(
      PathRules.targets(tiles, TileType.curve).containsKey(const Cell(7, 6)),
      isTrue,
    );
    tiles.add(const WaterTile(7, 6, TileType.curve, 3));
    expect(PathRules.targets(tiles, TileType.curve), {
      const Cell(7, 7): [0],
    });
    expect(
      PathRules.closes(tiles, const WaterTile(7, 7, TileType.curve, 0)),
      isTrue,
    );
    tiles.add(const WaterTile(7, 7, TileType.curve, 0));
    expect(PathRules.compatible(tiles), isTrue);
    expect(PathRules.targets(tiles, TileType.tee), isEmpty);
  });
  test('isolated, blocked, occupied and out of bounds are incompatible', () {
    expect(
      PathRules.compatible([const WaterTile(9, 9, TileType.straight, 0)]),
      isFalse,
    );
    expect(
      PathRules.compatible([const WaterTile(4, 6, TileType.straight, 0)]),
      isFalse,
    );
    expect(
      PathRules.compatible([const WaterTile(5, 6, TileType.straight, 1)]),
      isFalse,
    );
    expect(
      PathRules.compatible([const WaterTile(14, 6, TileType.straight, 0)]),
      isFalse,
    );
    expect(PathRules.targets([], TileType.straight), {
      const Cell(5, 6): [0],
    });
  });
  test('a path can reach the edge; all tile types are checked for closure', () {
    final tiles = <WaterTile>[
      for (var x = 5; x < 13; x++) WaterTile(x, 6, TileType.straight, 0),
    ];
    expect(PathRules.targets(tiles, TileType.straight), {
      const Cell(13, 6): [0],
    });
    expect(
      PathRules.closes(tiles, const WaterTile(13, 6, TileType.straight, 0)),
      isTrue,
    );
    expect(
      PathRules.closes([], const WaterTile(5, 6, TileType.straight, 0)),
      isFalse,
    );
  });
  test('one tee can join three connected incoming ends', () {
    final tiles = <WaterTile>[
      const WaterTile(5, 6, TileType.tee, 2),
      const WaterTile(5, 5, TileType.curve, 2),
      const WaterTile(6, 5, TileType.tee, 0),
      const WaterTile(7, 5, TileType.curve, 3),
      const WaterTile(7, 6, TileType.curve, 0),
    ];
    expect(PathRules.compatible(tiles), isTrue);
    expect(PathRules.targets(tiles, TileType.tee)[const Cell(6, 6)], [2]);
    expect(PathRules.targets(tiles, TileType.curve), isEmpty);
    expect(PathRules.targets(tiles, TileType.straight), isEmpty);
    expect(
      PathRules.closes(tiles, const WaterTile(6, 6, TileType.tee, 2)),
      isTrue,
    );
  });
}
