import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';

void main() {
  test('station ownership index covers each cell of a 3x3 footprint', () {
    final station = StationState('vampirkastely', const Cell(4, 5), 3, false);
    final state = WaterState({}, [], stations: {station.key: station});
    for (var y = 5; y < 8; y++) {
      for (var x = 4; x < 7; x++) {
        expect(state.stationOwners[Cell(x, y)], same(station));
      }
    }
    expect(state.stationOwners[const Cell(7, 7)], isNull);
  });
}
