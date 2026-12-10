import 'package:hajnal/features/milestones/application/water_board_store.dart';

WaterState osvenyFixture(int roads) => WaterState(
  {for (final type in TileType.values) type: 10},
  [
    for (var i = 0; i < roads; i++)
      WaterTile(
        i < 8 ? i + 3 : (i - 8) % 14,
        i < 8 ? 7 : 10 + (i - 8) ~/ 14,
        TileType.straight,
        0,
        variantId: 'straight_meadow',
        visualSeed: i,
      ),
  ],
  stations: const {
    'lookout': StationState('lookout', Cell(2, 7), 1, true),
    'holdsteg': StationState('holdsteg', Cell(3, 2), 1, true),
    'fenyszovo': StationState('fenyszovo', Cell(7, 2), 1, true),
    'leghajokikoto': StationState('leghajokikoto', Cell(11, 2), 1, true),
  },
  perspective: true,
  extended: true,
  boardSeed: 466,
  placementSerial: 8,
  showStationCards: false,
);

class OsvenyMemoryStore implements WaterBoardStore {
  OsvenyMemoryStore(this.state);
  final WaterState state;
  @override
  Future<WaterState> load() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The same loaded board, reserving Fenyszovo for repeatable deployment.
WaterState osvenyStationFixture(int roads) {
  final base = osvenyFixture(roads);
  return base.copyWith(
    stations: {
      for (final entry in base.stations.entries)
        if (entry.key != 'fenyszovo') entry.key: entry.value,
      'viharkertesz': const StationState('viharkertesz', Cell(7, 2), 1, true),
    },
  );
}
