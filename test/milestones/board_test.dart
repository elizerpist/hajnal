import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  test('coordinates use half-open edges and the shared seven-cell size', () {
    for (final side in [70.0, 317.0, 412.0]) {
      expect(WaterBoard.cellAt(0, 0, side), const Cell(0, 0));
      expect(
        WaterBoard.cellAt(side - .001, side - .001, side),
        const Cell(6, 6),
      );
      expect(WaterBoard.cellAt(side / 7, side / 7, side), const Cell(1, 1));
      expect(
        WaterBoard.cellAt(side / 7 - .001, side / 7 - .001, side),
        const Cell(0, 0),
      );
      expect(WaterBoard.cellAt(side, 0, side), isNull);
      expect(WaterBoard.cellAt(0, side, side), isNull);
      expect(WaterBoard.cellAt(-.01, 0, side), isNull);
    }
  });
}
