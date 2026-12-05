import 'water_board.dart';

enum StationRole { root, reward }

class MilestoneDefinition {
  const MilestoneDefinition({
    required this.key,
    required this.label,
    required this.width,
    required this.height,
    required this.entrances,
    required this.distance,
    required this.asset,
    required this.rewardKey,
    required this.rewardAsset,
    this.role = StationRole.reward,
    this.allowedSizes = const [1, 2],
  });
  final String key, label, asset, rewardAsset;
  final String? rewardKey;
  final StationRole role;
  final List<int> allowedSizes;
  final int width, height, entrances, distance;
}

const gardenCinema = MilestoneDefinition(
  key: 'garden_cinema',
  label: 'Kertmozi',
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
  const CinemaFootprint(this.anchor, this.size, {this.key = 'garden_cinema'})
    : assert(size == 1 || size == 2);

  final Cell anchor;
  final String key;
  final int size;

  Set<Cell> get cells => {
    for (var y = 0; y < size; y++)
      for (var x = 0; x < size; x++) Cell(anchor.column + x, anchor.row + y),
  };

  List<CinemaGate> get gates => [
    for (final gate in [
      CinemaGate(anchor, 0),
      CinemaGate(Cell(anchor.column + size - 1, anchor.row), 1),
      CinemaGate(Cell(anchor.column + size - 1, anchor.row + size - 1), 2),
      CinemaGate(Cell(anchor.column, anchor.row + size - 1), 3),
    ])
      if (((stationDefinitions[key]?.entrances ?? 0) & (1 << gate.side)) != 0)
        gate,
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
  label: 'Holdstég',
  width: 1,
  height: 1,
  entrances: 15,
  distance: 3,
  asset: 'assets/artwork/milestones/forest/stations/holdsteg_1x1_ground.svg',
  rewardKey: 'holdsteg_nagy_fogas',
  rewardAsset: 'assets/artwork/milestones/rewards/holdsteg_nagy_fogas.png',
);

const lookoutStation = MilestoneDefinition(
  key: 'lookout',
  label: 'Kilátó',
  width: 1,
  height: 1,
  entrances: 2,
  distance: 0,
  role: StationRole.root,
  asset: 'assets/artwork/milestones/forest/stations/lookout_1x1_ground.svg',
  rewardKey: null,
  rewardAsset: 'assets/artwork/milestones/rewards/kilato_hajnal.png',
);
const auroraWeaver = MilestoneDefinition(
  key: 'fenyszovo',
  label: 'Fényszövő',
  width: 1,
  height: 1,
  entrances: 15,
  distance: 3,
  asset: 'assets/artwork/milestones/forest/stations/fenyszovo_1x1_ground.svg',
  rewardKey: 'fenyszovo_aurora',
  rewardAsset: 'assets/artwork/milestones/rewards/fenyszovo_aurora.png',
);
const stationDefinitions = <String, MilestoneDefinition>{
  'lookout': lookoutStation,
  'garden_cinema': gardenCinema,
  'holdsteg': moonDock,
  'fenyszovo': auroraWeaver,
};
