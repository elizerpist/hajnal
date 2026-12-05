import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  test(
    'Android performance fixture is one legal network of 50 saved tiles',
    () {
      final fixture =
          jsonDecode(
                File(
                  'android/app/src/androidTest/assets/v4_load_fixture.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final entries = (fixture['tiles'] as List).cast<Map<String, dynamic>>();
      final tiles = [
        for (final entry in entries)
          WaterTile(
            entry['column'] as int,
            entry['row'] as int,
            TileType.values.byName(entry['type'] as String),
            entry['turns'] as int,
          ),
      ];
      expect(tiles, hasLength(50));
      expect(
        tiles.map((tile) => (tile.column, tile.row)).toSet(),
        hasLength(50),
      );
      for (var index = 0; index < tiles.length; index++) {
        expect(
          PathRules.mask(tiles[index].type, tiles[index].turns),
          entries[index]['mask'],
        );
      }
      expect(PathRules.compatible(tiles), isTrue);
      expect(
        PathRules.targets(tiles, TileType.straight),
        contains(const Cell(0, 9)),
      );
    },
  );
}
