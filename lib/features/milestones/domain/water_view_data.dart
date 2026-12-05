enum TileType { straight, curve, tee }

enum PlaceResult { placed, occupied, empty, invalid }

class WaterTile {
  const WaterTile(this.column, this.row, this.type, this.turns);
  final int column, row, turns;
  final TileType type;
}

class WaterState {
  WaterState(
    Map<TileType, int> counts,
    List<WaterTile> tiles, {
    this.cinema,
    this.cinemaSize = 1,
    this.perspective = false,
    this.reached = false,
    this.rewardEarned = false,
    this.rewardShown = false,
    this.revision = 0,
  }) : counts = Map.unmodifiable(counts),
       tiles = List.unmodifiable(tiles);
  final Map<TileType, int> counts;
  final List<WaterTile> tiles;
  final Cell? cinema;
  final int cinemaSize;
  final bool perspective;
  final bool reached, rewardEarned, rewardShown;
  final int revision;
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
