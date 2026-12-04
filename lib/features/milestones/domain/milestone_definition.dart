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
