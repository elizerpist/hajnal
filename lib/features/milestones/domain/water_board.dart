import 'water_view_data.dart';
export 'water_view_data.dart';

abstract final class WaterBoard {
  static const size = waterBoardSize;
  static const viewSize = 7;
  static Cell? cellAt(
    double x,
    double y,
    double side, {
    Cell origin = const Cell(0, 0),
  }) {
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
    return Cell(
      origin.column + (x * viewSize / side).floor(),
      origin.row + (y * viewSize / side).floor(),
    );
  }
}
