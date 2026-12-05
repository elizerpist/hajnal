import 'dart:convert';

import 'water_view_data.dart';

/// The saved visual identity is chosen once when a tile is committed.
class ForestChoice {
  const ForestChoice._(this.seed, this.variantId);

  final int seed;
  final String variantId;
  static const artVersion = 1;

  static const _variants = <TileType, List<String>>{
    TileType.straight: ['straight_meadow', 'straight_gorge', 'straight_pines'],
    TileType.curve: ['curve_meadow', 'curve_reeds', 'curve_fern'],
    TileType.tee: ['tee_glade', 'tee_spring', 'tee_waypost'],
  };

  static ForestChoice _choose(String input, TileType type) {
    var hash = 2166136261;
    for (final byte in utf8.encode(input)) {
      hash = ((hash ^ byte) * 16777619) & 0xffffffff;
    }
    return ForestChoice._(hash, _variants[type]![hash % 3]);
  }

  static ForestChoice placement(
    int boardSeed,
    int nextSerial,
    int column,
    int row,
    TileType type,
  ) => _choose(
    'forest-v1|$boardSeed|$nextSerial|$column|$row|${type.name}',
    type,
  );

  static ForestChoice legacy(int column, int row, TileType type, int turns) =>
      _choose('legacy-v15|$column|$row|${type.name}|$turns', type);

  static bool matchesType(String id, TileType type) =>
      _variants[type]!.contains(id);
}
