enum TileType { straight, curve, tee }

enum PlaceResult { placed, occupied, empty, invalid }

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

class Cell {
  const Cell(this.column, this.row);
  final int column;
  final int row;
  @override
  bool operator ==(Object other) =>
      other is Cell && other.column == column && other.row == row;
  @override
  int get hashCode => Object.hash(column, row);
}
