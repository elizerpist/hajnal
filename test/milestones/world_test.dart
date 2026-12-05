import 'historical_board_fixture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  test(
    'view transform maps all 64 origins and 49 cells to world coordinates',
    () {
      for (var y = 0; y <= 7; y++) {
        for (var x = 0; x <= 7; x++) {
          final origin = Cell(x, y);
          for (var row = 0; row < 7; row++) {
            for (var col = 0; col < 7; col++) {
              expect(
                WaterBoard.cellAt(
                  col * 10 + 5,
                  row * 10 + 5,
                  70,
                  origin: origin,
                ),
                Cell(x + col, y + row),
              );
            }
          }
        }
      }
    },
  );
  test(
    'the board has a fourteen-cell world and starts at the shifted lookout',
    () {
      expect(WaterBoard.size, 14);
      expect(historicalRoot.anchor, const Cell(4, 6));
      expect(
        PathRules.targets([], TileType.straight, stations: [historicalRoot]),
        {
          const Cell(5, 6): [0],
        },
      );
    },
  );
}
