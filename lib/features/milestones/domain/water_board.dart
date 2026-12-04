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

abstract final class WaterBoard {
  static const size = 7;
  static Cell? cellAt(double x, double y, double side) {
    if (!x.isFinite ||
        !y.isFinite ||
        !side.isFinite ||
        side <= 0 ||
        x < 0 ||
        y < 0 ||
        x >= side ||
        y >= side) {
      return null;
    }
    return Cell((x * size / side).floor(), (y * size / side).floor());
  }
}
