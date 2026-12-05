import 'water_board.dart';

class MilestoneDefinition {
  const MilestoneDefinition({
    required this.key,
    required this.width,
    required this.height,
    required this.entrances,
    required this.distance,
    required this.asset,
    required this.rewardKey,
    required this.rewardAsset,
  });
  final String key, asset, rewardKey, rewardAsset;
  final int width, height, entrances, distance;
}

const gardenCinema = MilestoneDefinition(
  key: 'garden_cinema',
  width: 1,
  height: 1,
  entrances: 15,
  distance: 3,
  asset: 'assets/artwork/milestones/sea/garden_cinema.svg',
  rewardKey: 'rambo_panda',
  rewardAsset: 'assets/artwork/milestones/rewards/rambo_panda.png',
);

/// The four gates connect to each other inside a single occupied island.
class CinemaFootprint {
  const CinemaFootprint(this.anchor, this.size)
    : assert(size == 1 || size == 2);

  final Cell anchor;
  final int size;

  Set<Cell> get cells => {
    for (var y = 0; y < size; y++)
      for (var x = 0; x < size; x++) Cell(anchor.column + x, anchor.row + y),
  };

  List<CinemaGate> get gates => [
    CinemaGate(anchor, 0),
    CinemaGate(Cell(anchor.column + size - 1, anchor.row), 1),
    CinemaGate(Cell(anchor.column + size - 1, anchor.row + size - 1), 2),
    CinemaGate(Cell(anchor.column, anchor.row + size - 1), 3),
  ];
}

class CinemaGate {
  const CinemaGate(this.cell, this.side);
  final Cell cell;
  final int side;
  Cell get neighbor => Cell(
    cell.column + const [0, 1, 0, -1][side],
    cell.row + const [-1, 0, 1, 0][side],
  );
}

/// Shared station geometry; legacy cinema names remain valid for old saves.
typedef StationFootprint = CinemaFootprint;
typedef StationGate = CinemaGate;

const moonDock = MilestoneDefinition(
  key: 'holdsteg',
  width: 1,
  height: 1,
  entrances: 15,
  distance: 3,
  asset: 'assets/artwork/milestones/forest/stations/holdsteg_1x1_ground.svg',
  rewardKey: 'holdsteg_nagy_fogas',
  rewardAsset: 'assets/artwork/milestones/rewards/holdsteg_nagy_fogas.png',
);
