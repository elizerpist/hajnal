enum TileType { straight, curve, tee }

enum PlaceResult { placed, occupied, empty, invalid }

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
