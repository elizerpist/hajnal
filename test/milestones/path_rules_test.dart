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
      const WaterTile(2, 3, TileType.straight, 0),
      const WaterTile(3, 3, TileType.tee, 0),
    ];
    expect(PathRules.compatible(tiles), isTrue);
    expect(PathRules.targets(tiles, TileType.curve).keys.toSet(), {
      const Cell(4, 3),
      const Cell(3, 4),
    });
    tiles.add(const WaterTile(3, 4, TileType.curve, 1));
    expect(
      PathRules.targets(tiles, TileType.curve).containsKey(const Cell(4, 3)),
      isTrue,
    );
    tiles.add(const WaterTile(4, 3, TileType.curve, 3));
    expect(PathRules.targets(tiles, TileType.curve), {
      const Cell(4, 4): [0],
    });
    expect(
      PathRules.closes(tiles, const WaterTile(4, 4, TileType.curve, 0)),
      isTrue,
    );
    tiles.add(const WaterTile(4, 4, TileType.curve, 0));
    expect(PathRules.compatible(tiles), isTrue);
    expect(PathRules.targets(tiles, TileType.tee), isEmpty);
  });
  test('isolated, blocked, occupied and out of bounds are incompatible', () {
    expect(
      PathRules.compatible([const WaterTile(6, 6, TileType.straight, 0)]),
      isFalse,
    );
    expect(
      PathRules.compatible([const WaterTile(1, 3, TileType.straight, 0)]),
      isFalse,
    );
    expect(
      PathRules.compatible([const WaterTile(2, 3, TileType.straight, 1)]),
      isFalse,
    );
    expect(
      PathRules.compatible([const WaterTile(7, 3, TileType.straight, 0)]),
      isFalse,
    );
    expect(PathRules.targets([], TileType.straight), {
      const Cell(2, 3): [0],
    });
  });
  test('a path can reach the edge; all tile types are checked for closure', () {
    final tiles = <WaterTile>[
      for (var x = 2; x < 6; x++) WaterTile(x, 3, TileType.straight, 0),
    ];
    expect(PathRules.targets(tiles, TileType.straight), {
      const Cell(6, 3): [0],
    });
    expect(
      PathRules.closes(tiles, const WaterTile(6, 3, TileType.straight, 0)),
      isTrue,
    );
    expect(
      PathRules.closes([], const WaterTile(2, 3, TileType.straight, 0)),
      isFalse,
    );
  });
  test('one tee can join three connected incoming ends', () {
    final tiles = <WaterTile>[
      const WaterTile(2, 3, TileType.tee, 2),
      const WaterTile(2, 2, TileType.curve, 2),
      const WaterTile(3, 2, TileType.tee, 0),
      const WaterTile(4, 2, TileType.curve, 3),
      const WaterTile(4, 3, TileType.curve, 0),
    ];
    expect(PathRules.compatible(tiles), isTrue);
    expect(PathRules.targets(tiles, TileType.tee)[const Cell(3, 3)], [2]);
    expect(PathRules.targets(tiles, TileType.curve), isEmpty);
    expect(PathRules.targets(tiles, TileType.straight), isEmpty);
    expect(
      PathRules.closes(tiles, const WaterTile(3, 3, TileType.tee, 2)),
      isTrue,
    );
  });
}
