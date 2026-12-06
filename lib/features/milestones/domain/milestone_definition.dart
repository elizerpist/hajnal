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
    required this.media,
    this.role = StationRole.reward,
    this.allowedSizes = const [1, 2, 3],
  });
  final String key, label, asset;
  final List<MilestoneMedia> media;
  List<String> get rewardKeys =>
      List.unmodifiable(media.map((item) => item.key).whereType<String>());
  String? get rewardKey => rewardKeys.firstOrNull;
  String get rewardAsset => media.first.asset;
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
  media: [
    MilestoneMedia(
      key: 'rambo_panda',
      label: 'Rambópanda',
      asset: 'assets/artwork/milestones/rewards/rambo_panda.png',
      cardAsset: 'assets/artwork/milestones/rewards/rambo_panda_card.png',
    ),
  ],
);

/// The four gates connect to each other inside a single occupied island.
class CinemaFootprint {
  const CinemaFootprint(this.anchor, this.size, {this.key = 'garden_cinema'})
    : assert(size >= 1 && size <= 3);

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
  media: [
    MilestoneMedia(
      key: 'holdsteg_nagy_fogas',
      label: 'A nagy fogás',
      asset: 'assets/artwork/milestones/rewards/holdsteg_nagy_fogas.png',
      cardAsset: 'assets/artwork/milestones/rewards/holdsteg_card.png',
    ),
  ],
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
  media: [
    MilestoneMedia(
      key: null,
      label: 'Kilátó',
      asset: 'assets/artwork/milestones/rewards/kilato_hajnal.png',
      cardAsset: 'assets/artwork/milestones/rewards/kilato_hajnal_card.png',
    ),
  ],
);
const auroraWeaver = MilestoneDefinition(
  key: 'fenyszovo',
  label: 'Fényszövő',
  width: 1,
  height: 1,
  entrances: 15,
  distance: 3,
  asset: 'assets/artwork/milestones/forest/stations/fenyszovo_1x1_ground.svg',
  media: [
    MilestoneMedia(
      key: 'fenyszovo_aurora',
      label: 'Fényszövő',
      asset: 'assets/artwork/milestones/rewards/fenyszovo_aurora.png',
      cardAsset: 'assets/artwork/milestones/rewards/fenyszovo_aurora_card.png',
    ),
  ],
);
const vampireCastle = MilestoneDefinition(
  key: 'vampirkastely',
  label: 'Vámpírkastély',
  width: 1,
  height: 1,
  entrances: 15,
  distance: 3,
  asset:
      'assets/artwork/milestones/forest/stations/vampirkastely_1x1_ground.svg',
  media: [
    MilestoneMedia(
      key: 'vampir_tukor',
      label: 'A gróf tükre',
      asset: 'assets/artwork/milestones/rewards/vampir_tukor.png',
      cardAsset: 'assets/artwork/milestones/rewards/vampir_tukor_card.png',
    ),
    MilestoneMedia(
      key: 'vampir_hajnal',
      label: 'Befőzött hajnal',
      asset: 'assets/artwork/milestones/rewards/vampir_hajnal.png',
      cardAsset: 'assets/artwork/milestones/rewards/vampir_hajnal_card.png',
    ),
    MilestoneMedia(
      key: 'vampir_bastya',
      label: 'Bástyalépés',
      asset: 'assets/artwork/milestones/rewards/vampir_bastya.png',
      cardAsset: 'assets/artwork/milestones/rewards/vampir_bastya_card.png',
    ),
  ],
);
const airshipHarbor = MilestoneDefinition(
  key: 'leghajokikoto',
  label: 'Léghajókikötő',
  width: 1,
  height: 1,
  entrances: 15,
  distance: 3,
  asset:
      'assets/artwork/milestones/forest/stations/leghajokikoto_1x1_ground.svg',
  media: [
    MilestoneMedia(
      key: 'leghajo_kikotes',
      label: 'Kikötés a fenyők fölött',
      asset: 'assets/artwork/milestones/rewards/leghajo_kikotes.png',
      cardAsset: 'assets/artwork/milestones/rewards/leghajo_kikotes_card.png',
    ),
    MilestoneMedia(
      key: 'leghajo_gephaz',
      label: 'A gépház iránytűje',
      asset: 'assets/artwork/milestones/rewards/leghajo_gephaz.png',
      cardAsset: 'assets/artwork/milestones/rewards/leghajo_gephaz_card.png',
    ),
    MilestoneMedia(
      key: 'leghajo_felhotenger',
      label: 'Árnyék a felhőtengeren',
      asset: 'assets/artwork/milestones/rewards/leghajo_felhotenger.png',
      cardAsset:
          'assets/artwork/milestones/rewards/leghajo_felhotenger_card.png',
    ),
  ],
);
const stormGardener = MilestoneDefinition(
  key: 'viharkertesz',
  label: 'Viharkertész',
  width: 1,
  height: 1,
  entrances: 15,
  distance: 3,
  asset:
      'assets/artwork/milestones/forest/stations/viharkertesz_1x1_ground.svg',
  media: [
    MilestoneMedia(
      key: 'vihar_bura',
      label: 'Zivatar a búra alatt',
      asset: 'assets/artwork/milestones/rewards/vihar_bura.png',
      cardAsset: 'assets/artwork/milestones/rewards/vihar_bura_card.png',
    ),
    MilestoneMedia(
      key: 'vihar_ultetes',
      label: 'A villámpalánta',
      asset: 'assets/artwork/milestones/rewards/vihar_ultetes.png',
      cardAsset: 'assets/artwork/milestones/rewards/vihar_ultetes_card.png',
    ),
    MilestoneMedia(
      key: 'vihar_szuret',
      label: 'Felhőszüret',
      asset: 'assets/artwork/milestones/rewards/vihar_szuret.png',
      cardAsset: 'assets/artwork/milestones/rewards/vihar_szuret_card.png',
    ),
  ],
);
const cubeValley = MilestoneDefinition(
  key: 'kockavolgy',
  label: 'Kockavölgy',
  width: 1,
  height: 1,
  entrances: 15,
  distance: 3,
  asset: 'assets/artwork/milestones/forest/stations/kockavolgy_1x1_ground.svg',
  media: [
    MilestoneMedia(
      key: 'kocka_zaroko',
      label: 'A híd záróköve',
      asset: 'assets/artwork/milestones/rewards/kocka_zaroko.png',
      cardAsset: 'assets/artwork/milestones/rewards/kocka_zaroko_card.png',
    ),
    MilestoneMedia(
      key: 'kocka_geoda',
      label: 'Lámpás a mélyben',
      asset: 'assets/artwork/milestones/rewards/kocka_geoda.png',
      cardAsset: 'assets/artwork/milestones/rewards/kocka_geoda_card.png',
    ),
    MilestoneMedia(
      key: 'kocka_atjaro',
      label: 'Az ibolyakapu',
      asset: 'assets/artwork/milestones/rewards/kocka_atjaro.png',
      cardAsset: 'assets/artwork/milestones/rewards/kocka_atjaro_card.png',
    ),
  ],
);
const stationDefinitions = <String, MilestoneDefinition>{
  'lookout': lookoutStation,
  'garden_cinema': gardenCinema,
  'holdsteg': moonDock,
  'fenyszovo': auroraWeaver,
  'vampirkastely': vampireCastle,
  'leghajokikoto': airshipHarbor,
  'viharkertesz': stormGardener,
  'kockavolgy': cubeValley,
};
