import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'board_test_helpers.dart';

// Synthetic phone-analogue: 22 roads, eight stations; no personal save.
WaterState v131DenseFixture() => WaterState(
  {for (final type in TileType.values) type: 10},
  [
    for (var i = 0; i < 22; i++)
      WaterTile(
        i < 8
            ? i + 3
            : i < 19
            ? i - 8
            : i - 19,
        i < 8
            ? 7
            : i < 19
            ? 8
            : 9,
        (i == 2 || i == 13) ? TileType.tee : TileType.straight,
        i == 13 ? 2 : 0,
        variantId: (i == 2 || i == 13) ? 'tee_glade' : 'straight_meadow',
        visualSeed: i,
      ),
  ],
  stations: const {
    'lookout': StationState('lookout', Cell(2, 7), 1, true),
    'garden_cinema': StationState('garden_cinema', Cell(4, 0), 3, true),
    'vampirkastely': StationState('vampirkastely', Cell(8, 0), 3, true),
    'holdsteg': StationState('holdsteg', Cell(8, 4), 2, true),
    'fenyszovo': StationState('fenyszovo', Cell(0, 4), 2, true),
    'leghajokikoto': StationState('leghajokikoto', Cell(0, 0), 3, true),
    'viharkertesz': StationState('viharkertesz', Cell(4, 4), 2, true),
    'kockavolgy': StationState('kockavolgy', Cell(12, 1), 2, true),
  },
  perspective: true,
  extended: true,
  boardSeed: 466,
  placementSerial: 8,
  revision: 42,
  showStationCards: true,
);

Future<void> loadDenseFixture(
  WidgetTester tester,
  HajnalDatabase db,
  WaterState fixture, {
  bool perspective = true,
  bool extended = true,
  bool cards = true,
}) => finishBoardWork(tester, () async {
  await db.customStatement('DELETE FROM water_tiles');
  await db.customStatement('DELETE FROM water_milestones');
  await db.customStatement('DELETE FROM water_rewards');
  await db.customStatement('DELETE FROM water_inventory');
  for (final tile in fixture.tiles) {
    await db.customStatement(
      'INSERT INTO water_tiles ("column","row",type,turns,variant_id,visual_seed,art_version) VALUES (?,?,?,?,?,?,?)',
      [
        tile.column,
        tile.row,
        tile.type.name,
        tile.turns,
        tile.variantId,
        tile.visualSeed,
        tile.artVersion,
      ],
    );
  }
  for (final station in fixture.stations.values) {
    await db.customStatement(
      'INSERT INTO water_milestones (key,"column","row",size,reached) VALUES (?,?,?,?,?)',
      [
        station.key,
        station.anchor.column,
        station.anchor.row,
        station.size,
        station.reached ? 1 : 0,
      ],
    );
  }
  for (final type in TileType.values) {
    await db.customStatement(
      'INSERT INTO water_inventory(type,count) VALUES (?,10)',
      [type.name],
    );
  }
  await db.customStatement(
    'UPDATE water_game SET revision=42,perspective=?,tile_engine=?,board_seed=466,placement_serial=8,show_station_cards=? WHERE id=1',
    [perspective ? 1 : 0, extended ? 'extended' : 'basic', cards ? 1 : 0],
  );
}());
