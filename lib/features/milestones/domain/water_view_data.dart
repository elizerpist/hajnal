/// The playable world extent in cells, shared by domain and presentation.
const waterBoardSize = 16;

class MilestoneMedia {
  const MilestoneMedia({
    required this.key,
    required this.label,
    required this.asset,
    required this.cardAsset,
  });
  final String? key;
  final String label, asset, cardAsset;
}

/// Immutable geometry already resolved by the controller for camera focus.
class StationGateView {
  const StationGateView(this.cell, this.neighbor, this.side);
  final Cell cell;
  final Cell neighbor;
  final int side;
}

class StationFocusData {
  StationFocusData(
    this.anchor,
    this.size,
    Iterable<StationGateView> gates, {
    Iterable<Cell> nearbyEndpoints = const [],
  }) : gates = List.unmodifiable(gates),
       nearbyEndpoints = List.unmodifiable(nearbyEndpoints);
  final Cell anchor;
  final int size;
  final List<StationGateView> gates;
  final List<Cell> nearbyEndpoints;
}

enum TileType { straight, curve, tee }

enum PlaceResult { placed, occupied, empty, invalid }

/// A committed placement is valid only for the revision it was based on.
class PlacementCommit {
  const PlacementCommit(this.result, this.previousRevision, this.state);
  final PlaceResult result;
  final int previousRevision;
  final WaterState? state;
}

class BoardCommit {
  const BoardCommit(
    this.applied,
    this.previousRevision,
    this.state, {
    this.cell,
  });
  final bool applied;
  final int previousRevision;
  final WaterState? state;
  final Cell? cell;
}

enum StationDeploymentFailure {
  boardFull,
  noFootprint,
  noCompatiblePort,
  missingRoot,
  recoveryRequired,
  invalidGeometry,
  staleRevision,
  invalidSize,
  unknownStation,
  busy,
}

enum StationFallback { none, connectable, freePort }

class StationSizeAvailability {
  const StationSizeAvailability({
    required this.size,
    required this.freeCells,
    this.freeFootprints = 0,
    this.inBoardPorts = 0,
    this.geometryCompatible = 0,
    this.failure,
  });
  final int size, freeCells, freeFootprints, inBoardPorts, geometryCompatible;
  final StationDeploymentFailure? failure;
  bool get fits => failure == null;
}

class StationDeploymentResult extends BoardCommit {
  const StationDeploymentResult(
    super.applied,
    super.previousRevision,
    super.state, {
    super.cell,
    this.failure,
    this.availability,
    this.fallback = StationFallback.none,
    this.discardPreview = false,
  });
  final StationDeploymentFailure? failure;
  final StationSizeAvailability? availability;
  final StationFallback fallback;
  final bool discardPreview;
}

class WaterTile {
  const WaterTile(
    this.column,
    this.row,
    this.type,
    this.turns, {
    this.variantId = '',
    this.visualSeed = 0,
    this.artVersion = 1,
  });
  final int column, row, turns;
  final TileType type;
  final String variantId;
  final int visualSeed, artVersion;
}

class StationState {
  const StationState(this.key, this.anchor, this.size, this.reached);
  final String key;
  final Cell anchor;
  final int size;
  final bool reached;
}

class WaterState {
  WaterState(
    Map<TileType, int> counts,
    List<WaterTile> tiles, {
    Cell? cinema,
    int cinemaSize = 1,
    this.perspective = false,
    bool reached = false,
    bool rewardEarned = false,
    bool rewardShown = false,
    Map<String, StationState>? stations,
    Set<String>? earnedRewards,
    Set<String>? shownRewards,
    this.extended = false,
    this.boardSeed = 0,
    this.placementSerial = 0,
    this.revision = 0,
    this.showStationCards = true,
    this.legacyRecoveryRequired = false,
  }) : counts = Map.unmodifiable(counts),
       tiles = List.unmodifiable(tiles),
       stations = Map.unmodifiable(
         stations ??
             {
               if (cinema != null)
                 'garden_cinema': StationState(
                   'garden_cinema',
                   cinema,
                   cinemaSize,
                   reached,
                 ),
             },
       ),
       earnedRewards = Set.unmodifiable(
         earnedRewards ?? {if (rewardEarned) 'rambo_panda'},
       ),
       shownRewards = Set.unmodifiable(
         shownRewards ?? {if (rewardShown) 'rambo_panda'},
       );
  final Map<TileType, int> counts;
  final List<WaterTile> tiles;
  final Map<String, StationState> stations;
  late final Map<Cell, StationState> stationOwners = Map.unmodifiable({
    for (final station in stations.values)
      for (var y = 0; y < station.size; y++)
        for (var x = 0; x < station.size; x++)
          Cell(station.anchor.column + x, station.anchor.row + y): station,
  });
  late final Map<Cell, WaterTile> roadOwners = Map.unmodifiable({
    for (final tile in tiles) Cell(tile.column, tile.row): tile,
  });
  final Set<String> earnedRewards, shownRewards;
  StationState? get lookout => stations['lookout'];
  final bool showStationCards, legacyRecoveryRequired;
  Cell? get cinema => stations['garden_cinema']?.anchor;
  int get cinemaSize => stations['garden_cinema']?.size ?? 1;
  bool get reached => stations['garden_cinema']?.reached ?? false;
  bool get rewardEarned => earnedRewards.contains('rambo_panda');
  bool get rewardShown => shownRewards.contains('rambo_panda');
  final bool perspective;
  final bool extended;
  final int revision, boardSeed, placementSerial;

  WaterState copyWith({
    Map<TileType, int>? counts,
    List<WaterTile>? tiles,
    Map<String, StationState>? stations,
    Set<String>? earnedRewards,
    Set<String>? shownRewards,
    bool? perspective,
    bool? extended,
    int? revision,
    int? placementSerial,
    bool? showStationCards,
    bool? legacyRecoveryRequired,
  }) => WaterState(
    counts ?? this.counts,
    tiles ?? this.tiles,
    stations: stations ?? this.stations,
    earnedRewards: earnedRewards ?? this.earnedRewards,
    shownRewards: shownRewards ?? this.shownRewards,
    perspective: perspective ?? this.perspective,
    extended: extended ?? this.extended,
    boardSeed: boardSeed,
    placementSerial: placementSerial ?? this.placementSerial,
    revision: revision ?? this.revision,
    showStationCards: showStationCards ?? this.showStationCards,
    legacyRecoveryRequired:
        legacyRecoveryRequired ?? this.legacyRecoveryRequired,
  );
}

class Cell {
  const Cell(this.column, this.row);
  final int column;
  final int row;
  @override
  bool operator ==(Object other) =>
      other is Cell && other.column == column && other.row == row;
  @override
  int get hashCode => Object.hash(column, row);
}

/// A selection is bound to the board revision by the controller command.
class PlacedSelection {
  const PlacedSelection.road(WaterTile tile) : road = tile, station = null;
  const PlacedSelection.station(StationState value)
    : station = value,
      road = null;
  final WaterTile? road;
  final StationState? station;
  Cell get cell => station?.anchor ?? Cell(road!.column, road!.row);
  int get size => station?.size ?? 1;
}
