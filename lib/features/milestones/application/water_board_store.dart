import '../domain/water_view_data.dart';
export '../domain/water_view_data.dart'
    show
        waterBoardSize,
        Cell,
        TileType,
        PlaceResult,
        PlacementCommit,
        BoardCommit,
        StationDeploymentResult,
        StationDeploymentFailure,
        StationSizeAvailability,
        StationFallback,
        WaterTile,
        WaterState,
        StationState,
        PlacedSelection;

abstract interface class WaterBoardStore {
  Future<WaterState> load();
  Future<void> add(TileType type);
  Future<PlaceResult> place(
    int column,
    int row,
    TileType type,
    int turns, {
    int? expectedRevision,
  });
  Future<bool> reclaim(List<WaterTile> expected);
  Future<Cell?> deploy(Cell? preview, {int? expectedRevision, int size = 1});
  Future<StationDeploymentResult> deployResult(
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
  });
  Future<void> setPerspective(bool perspective);
  Future<bool> reset(int expectedRevision);
  Future<void> markRewardShown();
}

abstract interface class RevisionedPlacementStore {
  Future<PlacementCommit> placeRevisioned(
    int column,
    int row,
    TileType type,
    int turns, {
    int? expectedRevision,
    WaterState? base,
  });
}

abstract interface class RevisionedBoardMutationStore {
  Future<StationDeploymentResult> deployRevisioned(
    String key,
    Cell? preview, {
    required WaterState base,
    required int size,
    TileType? previewType,
    int? previewTurns,
  });
  Future<BoardCommit> deleteRevisioned(
    PlacedSelection selection, {
    required WaterState base,
  });
  Future<BoardCommit> resetRevisioned({required WaterState base});
}

abstract interface class MultiStationWaterBoardStore
    implements WaterBoardStore {
  Future<Cell?> deployStation(
    String stationKey,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  });
  Future<StationDeploymentResult> deployStationResult(
    String stationKey,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  });
  Future<void> markNamedRewardShown(String? rewardKey);
  Future<bool> deletePlaced(
    PlacedSelection selection, {
    required int expectedRevision,
  });
  Future<void> setStationCardsVisible(bool visible);
  Future<void> setTileEngine(bool extended);
}
