import '../domain/water_view_data.dart';
import 'forest_catalog.dart';

const _assets = 'assets/artwork/milestones/sea';
const basicRoadAssets = {
  TileType.straight: '$_assets/road_straight.svg',
  TileType.curve: '$_assets/road_curve.svg',
  TileType.tee: '$_assets/road_tee.svg',
};

bool sameWorldInputs(WaterState? a, WaterState? b) {
  if (identical(a, b)) return true;
  if (a == null ||
      b == null ||
      a.revision != b.revision ||
      a.extended != b.extended ||
      a.tiles.length != b.tiles.length ||
      a.stations.length != b.stations.length) {
    return false;
  }
  for (var i = 0; i < a.tiles.length; i++) {
    final x = a.tiles[i], y = b.tiles[i];
    if ((
          x.column,
          x.row,
          x.type,
          x.turns,
          x.variantId,
          x.visualSeed,
          x.artVersion,
        ) !=
        (
          y.column,
          y.row,
          y.type,
          y.turns,
          y.variantId,
          y.visualSeed,
          y.artVersion,
        )) {
      return false;
    }
  }
  for (final entry in a.stations.entries) {
    final x = entry.value, y = b.stations[entry.key];
    if (y == null || x.anchor != y.anchor || x.size != y.size) return false;
  }
  return true;
}

/// Immutable resource requirements for one world revision. Visibility only
/// sets insertion priority; it never removes a world resource.
class WorldScene {
  WorldScene({
    required WaterState state,
    required ForestCatalog catalog,
    required String? preview,
    required Cell? selection,
    required TileType selected,
    required Set<Cell> initiallyVisible,
    required Map<String, List<String>> cardAssets,
  }) : revision = state.revision {
    initialVisible = Set.unmodifiable(initiallyVisible);
    bool visible(Cell cell, int extent) {
      for (var y = 0; y < extent; y++) {
        for (var x = 0; x < extent; x++) {
          if (initiallyVisible.contains(Cell(cell.column + x, cell.row + y))) {
            return true;
          }
        }
      }
      return false;
    }

    final artworkIds = <String>{};
    void addArtworks({required bool visibleOnly}) {
      if (state.extended) {
        for (final tile in state.tiles) {
          if ((!visibleOnly || visible(Cell(tile.column, tile.row), 1)) &&
              catalog.artworks.containsKey(tile.variantId)) {
            artworkIds.add(tile.variantId);
          }
        }
      }
      for (final station in state.stations.values) {
        final id = '${station.key}_${station.size}x${station.size}';
        if ((!visibleOnly || visible(station.anchor, station.size)) &&
            catalog.artworks.containsKey(id)) {
          artworkIds.add(id);
        }
      }
    }

    addArtworks(visibleOnly: true);
    final initialArtworks = {...artworkIds};
    bool inHalo(Cell cell, int extent) => initiallyVisible.any(
      (v) =>
          v.column >= cell.column - 2 &&
          v.column < cell.column + extent + 2 &&
          v.row >= cell.row - 2 &&
          v.row < cell.row + extent + 2,
    );
    if (state.extended) {
      for (final tile in state.tiles) {
        if (inHalo(Cell(tile.column, tile.row), 1) &&
            catalog.artworks.containsKey(tile.variantId)) {
          initialArtworks.add(tile.variantId);
        }
      }
    }
    for (final station in state.stations.values) {
      final id = '${station.key}_${station.size}x${station.size}';
      if (inHalo(station.anchor, station.size) &&
          catalog.artworks.containsKey(id)) {
        initialArtworks.add(id);
      }
    }
    addArtworks(visibleOnly: false);
    final geometryIds = {...artworkIds};
    if (state.extended &&
        preview != null &&
        catalog.artworks.containsKey(preview)) {
      geometryIds.add(preview);
      if (selection != null) artworkIds.add(preview);
      if (selection != null && inHalo(selection, 1)) {
        initialArtworks.add(preview);
      }
    }
    final roadAssets = <String>{
      if (!state.extended)
        for (final tile in state.tiles) basicRoadAssets[tile.type]!,
      if (!state.extended && preview != null && selection != null)
        basicRoadAssets[selected]!,
    };
    final cards = <String>{
      if (state.showStationCards)
        for (final station in state.stations.values)
          ...?cardAssets[station.key],
    };
    final cinema = <String>{
      if (state.cinema != null && state.cinemaSize <= 2)
        for (final part in ['ground', 'screen', 'foreground'])
          '$_assets/garden_cinema_${state.cinemaSize}x${state.cinemaSize}_$part.svg',
    };
    initialResources = (
      artworks: Set.unmodifiable(initialArtworks),
      geometry: Set.unmodifiable(initialArtworks),
      roads: Set.unmodifiable({
        if (!state.extended)
          for (final tile in state.tiles)
            if (inHalo(Cell(tile.column, tile.row), 1))
              basicRoadAssets[tile.type]!,
        if (!state.extended &&
            preview != null &&
            selection != null &&
            inHalo(selection, 1))
          basicRoadAssets[selected]!,
      }),
      cards: Set.unmodifiable({
        if (state.showStationCards)
          for (final station in state.stations.values)
            if (inHalo(station.anchor, station.size))
              ...?cardAssets[station.key],
      }),
      cinema: Set.unmodifiable(
        state.cinema != null && inHalo(state.cinema!, state.cinemaSize)
            ? cinema
            : <String>{},
      ),
    );
    resources = (
      artworks: Set.unmodifiable(artworkIds),
      geometry: Set.unmodifiable(geometryIds),
      roads: Set.unmodifiable(roadAssets),
      cards: Set.unmodifiable(cards),
      cinema: Set.unmodifiable(cinema),
    );
  }
  final int revision;
  late final Set<Cell> initialVisible;
  late final ForestPreparedScene resources;
  late final ForestPreparedScene initialResources;
}
