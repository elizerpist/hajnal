enum TileType { straight, curve, tee }

enum PlaceResult { placed, occupied, empty }

class WaterTile {
  const WaterTile(this.column, this.row, this.type, this.turns);
  final int column, row, turns;
  final TileType type;
}

class WaterState {
  WaterState(Map<TileType, int> counts, List<WaterTile> tiles)
    : counts = Map.unmodifiable(counts),
      tiles = List.unmodifiable(tiles);
  final Map<TileType, int> counts;
  final List<WaterTile> tiles;
}

abstract interface class WaterBoardStore {
  Future<WaterState> load();
  Future<void> add(TileType type);
  Future<PlaceResult> place(int column, int row, TileType type, int turns);
}
