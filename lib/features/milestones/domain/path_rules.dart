import 'milestone_definition.dart';
import 'water_board.dart';

class _Network {
  _Network(this.roads, this.stations);
  final Set<Cell> roads;
  final Set<int> stations;
}

abstract final class PathRules {
  static const _dx = [0, 1, 0, -1];
  static const _dy = [-1, 0, 1, 0];

  static int mask(TileType type, int turns) {
    var value = switch (type) {
      TileType.straight => 10,
      TileType.curve => 9,
      TileType.tee => 14,
    };
    for (var i = 0; i < turns; i++) {
      value = ((value << 1) & 15) | (value >> 3);
    }
    return value;
  }

  static bool _inside(Cell c) =>
      c.column >= 0 &&
      c.column < WaterBoard.size &&
      c.row >= 0 &&
      c.row < WaterBoard.size;
  static Cell _neighbor(Cell c, int side) =>
      Cell(c.column + _dx[side], c.row + _dy[side]);
  static Map<Cell, int> _grid(
    List<WaterTile> tiles, [
    List<CinemaFootprint> stations = const [],
  ]) => {
    for (final station in stations)
      for (final cell in station.cells)
        cell: station.gates
            .where((gate) => gate.cell == cell)
            .fold(0, (mask, gate) => mask | (1 << gate.side)),
    for (final t in tiles) Cell(t.column, t.row): mask(t.type, t.turns),
  };

  static List<CinemaFootprint> _stations(
    Iterable<CinemaFootprint> stations,
    Cell? cinema,
    int cinemaSize,
  ) {
    final result = stations.toList();
    if (cinema != null &&
        !result.any((s) => s.anchor == cinema && s.size == cinemaSize)) {
      result.add(CinemaFootprint(cinema, cinemaSize));
    }
    return result;
  }

  static _Network _reachable(
    Map<Cell, int> grid, [
    List<CinemaFootprint> stations = const [],
    bool legacy = false,
  ]) {
    final owners = <Cell, int>{
      for (var index = 0; index < stations.length; index++)
        for (final cell in stations[index].cells) cell: index,
    };
    final root = stations.indexWhere(
      (s) => stationDefinitions[s.key]?.role == StationRole.root,
    );
    if (root < 0) return _Network({}, {});
    final visited = <Cell>{};
    final roads = <Cell>{};
    final reached = <int>{};
    final queue = <Cell>[stations[root].anchor];
    for (var i = 0; i < queue.length; i++) {
      final current = queue[i];
      if (!visited.add(current)) continue;
      final owner = owners[current];
      if (owner == null) {
        roads.add(current);
      } else if (reached.add(owner)) {
        queue.addAll(stations[owner].cells);
      }
      for (var side = 0; side < 4; side++) {
        final next = _neighbor(current, side);
        if (legacy && owner != null && owners[next] != null) continue;
        if (((grid[current] ?? 0) & (1 << side)) != 0 &&
            ((grid[next] ?? 0) & (1 << ((side + 2) % 4))) != 0) {
          queue.add(next);
        }
      }
    }
    return _Network(roads, reached);
  }

  static PathNetwork network(
    List<WaterTile> tiles, {
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final all = stations.toList();
    final grid = _grid(tiles, all);
    final reached = _reachable(grid, all);
    return PathNetwork(reached.roads, {
      for (final index in reached.stations) all[index].key,
    }, _frontier(grid, reached, all, {for (final s in all) ...s.cells}));
  }

  static bool _matches(Map<Cell, int> grid, Cell cell, int value) {
    for (var side = 0; side < 4; side++) {
      final other = grid[_neighbor(cell, side)];
      if (other != null &&
          ((value >> side) & 1) != ((other >> ((side + 2) % 4)) & 1)) {
        return false;
      }
    }
    return true;
  }

  static bool compatible(
    List<WaterTile> tiles, {
    Cell? cinema,
    int cinemaSize = 1,
    Iterable<CinemaFootprint> stations = const [],
  }) => geometryValid(tiles, stations: _stations(stations, cinema, cinemaSize));

  static bool geometryValid(
    List<WaterTile> tiles, {
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final all = stations.toList();
    final seen = <Cell>{};
    final keys = <String>{};
    for (final tile in tiles) {
      final cell = Cell(tile.column, tile.row);
      if (!_inside(cell) ||
          tile.turns < 0 ||
          tile.turns > 3 ||
          !seen.add(cell)) {
        return false;
      }
    }
    final owners = <Cell, int>{};
    for (var index = 0; index < all.length; index++) {
      final station = all[index];
      final definition = stationDefinitions[station.key];
      if (definition == null ||
          !definition.allowedSizes.contains(station.size) ||
          !keys.add(station.key)) {
        return false;
      }
      for (final cell in station.cells) {
        if (!_inside(cell) || !seen.add(cell)) return false;
        owners[cell] = index;
      }
    }
    final grid = _grid(tiles, all);
    for (final entry in grid.entries) {
      for (var side = 0; side < 4; side++) {
        final otherCell = _neighbor(entry.key, side);
        if (owners.containsKey(entry.key) &&
            owners[entry.key] == owners[otherCell]) {
          continue;
        }
        final other = grid[otherCell];
        if (other != null &&
            ((entry.value >> side) & 1) != ((other >> ((side + 2) % 4)) & 1)) {
          return false;
        }
      }
    }
    return true;
  }

  /// Historical V4 validation, used only while upgrading an old database.
  static bool legacyCompatible(
    List<({int column, int row, TileType type, int turns})> rows, {
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final tiles = [
      for (final row in rows)
        WaterTile(row.column, row.row, row.type, row.turns),
    ];
    const oldRoot = Cell(4, 6);
    final all = stations.toList();
    final seen = <Cell>{oldRoot};
    for (final tile in tiles) {
      if (!_inside(Cell(tile.column, tile.row)) ||
          tile.turns < 0 ||
          tile.turns > 3 ||
          !seen.add(Cell(tile.column, tile.row))) {
        return false;
      }
    }
    for (final station in all) {
      for (final cell in station.cells) {
        if (!_inside(cell) || !seen.add(cell)) return false;
      }
    }
    final roadGrid = {oldRoot: 2, ..._grid(tiles)};
    if (roadGrid.entries.any((e) => !_matches(roadGrid, e.key, e.value))) {
      return false;
    }
    final withRoot = [
      const CinemaFootprint(oldRoot, 1, key: 'lookout'),
      ...all,
    ];
    return _reachable(_grid(tiles, withRoot), withRoot, true).roads.length ==
        tiles.length;
  }

  static bool legacyFitsCurrent(
    List<({int column, int row, TileType type, int turns})> rows, {
    Iterable<CinemaFootprint> stations = const [],
  }) => geometryValid(
    [
      for (final row in rows)
        WaterTile(row.column, row.row, row.type, row.turns),
    ],
    stations: [
      const CinemaFootprint(Cell(4, 6), 1, key: 'lookout'),
      ...stations,
    ],
  );

  static bool legacyUpgradeable(
    List<({int column, int row, TileType type, int turns})> rows, {
    Iterable<CinemaFootprint> stations = const [],
  }) =>
      legacyCompatible(rows, stations: stations) &&
      legacyFitsCurrent(rows, stations: stations);

  static List<Cell> rootCandidates(
    List<WaterTile> tiles, {
    int size = 1,
    Iterable<CinemaFootprint> stations = const [],
  }) => stationCandidates(
    tiles,
    size: size,
    milestone: lookoutStation,
    stations: stations,
  ).exact;

  static Set<Cell> _frontier(
    Map<Cell, int> grid,
    _Network network,
    List<CinemaFootprint> stations,
    Set<Cell> blocked,
  ) {
    final candidates = <Cell>{};
    for (final c in network.roads) {
      for (var side = 0; side < 4; side++) {
        final next = _neighbor(c, side);
        if ((grid[c]! & (1 << side)) != 0 &&
            _inside(next) &&
            !grid.containsKey(next) &&
            !blocked.contains(next)) {
          candidates.add(next);
        }
      }
    }
    for (final index in network.stations) {
      for (final gate in stations[index].gates) {
        final next = gate.neighbor;
        if (_inside(next) &&
            !grid.containsKey(next) &&
            !blocked.contains(next)) {
          candidates.add(next);
        }
      }
    }
    return candidates;
  }

  static bool _connected(
    Map<Cell, int> grid,
    _Network network,
    List<CinemaFootprint> stations,
    Cell cell,
    int value,
  ) {
    for (var side = 0; side < 4; side++) {
      final other = _neighbor(cell, side);
      if (network.roads.contains(other) &&
          (value & (1 << side)) != 0 &&
          (grid[other]! & (1 << ((side + 2) % 4))) != 0) {
        return true;
      }
    }
    return network.stations.any(
      (index) => stations[index].gates.any(
        (gate) =>
            gate.neighbor == cell &&
            (value & (1 << ((gate.side + 2) % 4))) != 0,
      ),
    );
  }

  static Map<Cell, List<int>> targets(
    List<WaterTile> tiles,
    TileType type, {
    Cell? cinema,
    int cinemaSize = 1,
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final all = allTargets(
      tiles,
      cinema: cinema,
      cinemaSize: cinemaSize,
      stations: stations,
    );
    return {
      for (final entry in all.entries)
        if (entry.value.containsKey(type)) entry.key: entry.value[type]!,
    };
  }

  /// Legal rotations for every tile type, computed from one reachable network.
  static Map<Cell, Map<TileType, List<int>>> allTargets(
    List<WaterTile> tiles, {
    Cell? cinema,
    int cinemaSize = 1,
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final footprints = _stations(stations, cinema, cinemaSize);
    if (!compatible(tiles, stations: footprints)) return {};
    final blocked = <Cell>{for (final station in footprints) ...station.cells};
    final grid = _grid(tiles, footprints);
    final network = _reachable(grid, footprints);
    final candidates = _frontier(grid, network, footprints, blocked);
    final result = <Cell, Map<TileType, List<int>>>{};
    for (final c in candidates) {
      final types = <TileType, List<int>>{};
      for (final type in TileType.values) {
        final rotations = <int>[];
        final masks = <int>{};
        for (var turns = 0; turns < 4; turns++) {
          final value = mask(type, turns);
          if (!masks.add(value) || !_matches(grid, c, value)) continue;
          if (_connected(grid, network, footprints, c, value)) {
            rotations.add(turns);
          }
        }
        if (rotations.isNotEmpty) types[type] = rotations;
      }
      if (types.isNotEmpty) result[c] = types;
    }
    return result;
  }

  static Map<Cell, int> cinemaDistances(
    List<WaterTile> tiles, {
    MilestoneDefinition milestone = gardenCinema,
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final footprints = stations.toList();
    if (!compatible(tiles, stations: footprints)) return {};
    final grid = _grid(tiles, footprints);
    final blocked = <Cell>{for (final station in footprints) ...station.cells};
    final distances = <Cell, int>{};
    final orientations = <int>{
      for (final type in TileType.values)
        for (var turn = 0; turn < 4; turn++) mask(type, turn),
    };
    void visit(int cost) {
      final network = _reachable(grid, footprints);
      for (final cell in _frontier(grid, network, footprints, blocked)) {
        final previous = distances[cell];
        if (previous == null || cost < previous) distances[cell] = cost;
        if (cost == milestone.distance) continue;
        for (final value in orientations) {
          if (!_matches(grid, cell, value) ||
              !_connected(grid, network, footprints, cell, value)) {
            continue;
          }
          grid[cell] = value;
          visit(cost + 1);
          grid.remove(cell);
        }
      }
    }

    visit(0);
    return distances;
  }

  static List<Cell> cinemaCandidates(
    List<WaterTile> tiles, {
    Cell? preview,
    int size = 1,
    MilestoneDefinition milestone = gardenCinema,
    Iterable<CinemaFootprint> stations = const [],
  }) => stationCandidates(
    tiles,
    preview: preview,
    size: size,
    milestone: milestone,
    stations: stations,
  ).exact;

  static Map<int, StationSizeAvailability> stationAvailability(
    List<WaterTile> tiles, {
    MilestoneDefinition milestone = gardenCinema,
    Iterable<CinemaFootprint> stations = const [],
  }) => _stationGeometry(
    tiles,
    stations.toList(),
    milestone,
    milestone.allowedSizes,
  ).availability;

  static ({
    Map<int, List<Cell>> candidates,
    Map<int, StationSizeAvailability> availability,
  })
  _stationGeometry(
    List<WaterTile> tiles,
    List<CinemaFootprint> existing,
    MilestoneDefinition milestone,
    List<int> sizes,
  ) {
    final occupied = <Cell>{
      for (final t in tiles) Cell(t.column, t.row),
      for (final s in existing) ...s.cells,
    };
    final freeCells =
        WaterBoard.size * WaterBoard.size - occupied.where(_inside).length;
    final candidates = {for (final size in sizes) size: <Cell>[]};
    final free = {for (final size in sizes) size: 0};
    final ports = {for (final size in sizes) size: 0};
    final failure = !geometryValid(tiles, stations: existing)
        ? StationDeploymentFailure.invalidGeometry
        : milestone.role != StationRole.root &&
              !existing.any((s) => s.key == lookoutStation.key)
        ? StationDeploymentFailure.missingRoot
        : null;
    if (failure == null) {
      for (var y = 0; y < WaterBoard.size; y++) {
        for (var x = 0; x < WaterBoard.size; x++) {
          for (final size in sizes) {
            if (!milestone.allowedSizes.contains(size) ||
                x + size > WaterBoard.size ||
                y + size > WaterBoard.size) {
              continue;
            }
            final candidate = CinemaFootprint(
              Cell(x, y),
              size,
              key: milestone.key,
            );
            if (candidate.cells.any(occupied.contains)) continue;
            free[size] = free[size]! + 1;
            final inBoard = candidate.gates
                .where((g) => _inside(g.neighbor))
                .length;
            ports[size] = ports[size]! + inBoard;
            if (inBoard == 0 ||
                !geometryValid(tiles, stations: [...existing, candidate])) {
              continue;
            }
            candidates[size]!.add(candidate.anchor);
          }
        }
      }
    }
    return (
      candidates: candidates,
      availability: Map.unmodifiable({
        for (final size in sizes)
          size: StationSizeAvailability(
            size: size,
            freeCells: freeCells,
            freeFootprints: free[size]!,
            inBoardPorts: ports[size]!,
            geometryCompatible: candidates[size]!.length,
            failure: !milestone.allowedSizes.contains(size)
                ? StationDeploymentFailure.invalidSize
                : failure ??
                      (freeCells == 0
                          ? StationDeploymentFailure.boardFull
                          : free[size] == 0
                          ? StationDeploymentFailure.noFootprint
                          : candidates[size]!.isEmpty
                          ? StationDeploymentFailure.noCompatiblePort
                          : null),
          ),
      }),
    );
  }

  static StationCandidates stationCandidates(
    List<WaterTile> tiles, {
    Cell? preview,
    int size = 1,
    MilestoneDefinition milestone = gardenCinema,
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final existing = stations.toList();
    final geometry = _stationGeometry(tiles, existing, milestone, [size]);
    final availability = geometry.availability[size]!;
    final exact = <Cell>[], connected = <Cell>[], compatible = <Cell>[];
    final previewExact = <Cell>[],
        previewConnected = <Cell>[],
        previewCompatible = <Cell>[];
    if (!availability.fits) {
      return StationCandidates(
        exact,
        connected,
        compatible,
        previewExact,
        previewConnected,
        previewCompatible,
        availability,
      );
    }
    if (milestone.role == StationRole.root) {
      return StationCandidates(
        geometry.candidates[size]!,
        [],
        [],
        [],
        [],
        [],
        availability,
      );
    }
    final grid = _grid(tiles, existing);
    final connectedRoads = _reachable(grid, existing).roads;
    final detachedRoads = [
      for (final tile in tiles)
        if (!connectedRoads.contains(Cell(tile.column, tile.row)))
          Cell(tile.column, tile.row),
    ];
    final oldGates = <Cell>{
      for (final station in existing)
        for (final gate in station.gates)
          if (_inside(gate.neighbor)) gate.neighbor,
    };
    int distance(Cell a, Cell b) =>
        (a.column - b.column).abs() + (a.row - b.row).abs();
    int toDetached(Cell c) => detachedRoads
        .map((road) => (distance(c, road) - 1).clamp(0, WaterBoard.size * 2))
        .reduce((a, b) => a < b ? a : b);
    // Relax all old station gates into one free hub. This includes adjacent
    // stations, even if they connect directly without any road between them.
    final gateToDetached = detachedRoads.isEmpty || oldGates.isEmpty
        ? null
        : oldGates.map(toDetached).reduce((a, b) => a < b ? a : b);
    final detachedBounds = <Cell, int>{
      if (detachedRoads.isNotEmpty)
        for (var y = 0; y < WaterBoard.size; y++)
          for (var x = 0; x < WaterBoard.size; x++)
            Cell(x, y): [
              toDetached(Cell(x, y)),
              if (gateToDetached != null)
                for (final gate in oldGates)
                  (distance(Cell(x, y), gate) - 1).clamp(
                        0,
                        WaterBoard.size * 2,
                      ) +
                      gateToDetached,
            ].reduce((a, b) => a < b ? a : b),
    };
    final orientations = <int>{
      for (final type in TileType.values)
        for (var turn = 0; turn < 4; turn++) mask(type, turn),
    };
    for (final anchor in geometry.candidates[size]!) {
      final candidate = CinemaFootprint(anchor, size, key: milestone.key);
      final overlapsPreview = candidate.cells.contains(preview);
      (overlapsPreview ? previewCompatible : compatible).add(anchor);
      final gates = candidate.gates
          .where((gate) => _inside(gate.neighbor))
          .toList();
      final all = [...existing, candidate];
      final candidateGrid = _grid([], [candidate]);
      grid.addAll(candidateGrid);
      final blocked = <Cell>{for (final station in all) ...station.cells};
      // Optimistic distances permit teleportation through every existing station.
      // They only prune paths that cannot possibly reach a gate in time.
      final gatePoints = <Cell>{
        for (final gate in gates) gate.neighbor,
        for (final station in existing)
          for (final gate in station.gates)
            if (_inside(gate.neighbor)) gate.neighbor,
      };
      final lower = <Cell, int>{
        for (final point in gatePoints)
          point: gates
              .map(
                (g) =>
                    (g.neighbor.column - point.column).abs() +
                    (g.neighbor.row - point.row).abs(),
              )
              .reduce((a, b) => a < b ? a : b),
      };
      for (var pass = 0; pass <= existing.length; pass++) {
        for (final station in existing) {
          final points = station.gates
              .map((g) => g.neighbor)
              .where(lower.containsKey)
              .toList();
          if (points.isEmpty) continue;
          final best = points
              .map((p) => lower[p]!)
              .reduce((a, b) => a < b ? a : b);
          for (final p in points) {
            if (best < lower[p]!) lower[p] = best;
          }
        }
        for (final p in gatePoints) {
          for (final q in gatePoints) {
            final d =
                (p.column - q.column).abs() + (p.row - q.row).abs() + lower[q]!;
            if (d < lower[p]!) lower[p] = d;
          }
        }
      }
      int directBound(Cell c) => gatePoints
          .map((p) => distance(p, c) + lower[p]!)
          .reduce((a, b) => a < b ? a : b);
      // After the first detached road, relax all old roads and station gates
      // into one free hub. The final step may itself be an occupied cell.
      final shortcutToTarget = detachedRoads.isEmpty
          ? 0
          : [for (final tile in tiles) Cell(tile.column, tile.row), ...oldGates]
                .expand(
                  (point) => gates.map(
                    (gate) => (distance(point, gate.neighbor) - 1).clamp(
                      0,
                      WaterBoard.size * 2,
                    ),
                  ),
                )
                .reduce((a, b) => a < b ? a : b);
      int optimistic(Cell c) {
        var best = directBound(c);
        final detached = detachedBounds[c];
        if (detached != null && detached + shortcutToTarget < best) {
          best = detached + shortcutToTarget;
        }
        return best;
      }

      int? search(int cost) {
        final network = _reachable(grid, all);
        if (network.stations.contains(all.length - 1)) return cost;
        if (cost == milestone.distance) return null;
        final frontier = _frontier(grid, network, all, blocked);
        int? best;
        for (final cell in frontier) {
          if (optimistic(cell) > milestone.distance - cost - 1) continue;
          for (final value in orientations) {
            if (!_matches(grid, cell, value) ||
                !_connected(grid, network, all, cell, value)) {
              continue;
            }
            grid[cell] = value;
            final found = search(cost + 1);
            grid.remove(cell);
            if (found != null && (best == null || found < best)) best = found;
            if (best == cost + 1) return best;
          }
        }
        return best;
      }

      final minimum = search(0);
      if (minimum != null) {
        (overlapsPreview ? previewConnected : connected).add(anchor);
      }
      if (minimum == milestone.distance) {
        (overlapsPreview ? previewExact : exact).add(anchor);
      }
      for (final cell in candidateGrid.keys) {
        grid.remove(cell);
      }
    }
    return StationCandidates(
      exact,
      connected,
      compatible,
      previewExact,
      previewConnected,
      previewCompatible,
      availability,
    );
  }

  static bool arrives(
    List<WaterTile> tiles,
    Cell cinema, {
    int cinemaSize = 1,
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final footprints = _stations(stations, cinema, cinemaSize);
    if (!geometryValid(tiles, stations: footprints)) return false;
    final index = footprints.indexWhere(
      (s) => s.anchor == cinema && s.size == cinemaSize,
    );
    return _reachable(
      _grid(tiles, footprints),
      footprints,
    ).stations.contains(index);
  }

  static bool closes(
    List<WaterTile> tiles,
    WaterTile preview, {
    Cell? cinema,
    int cinemaSize = 1,
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final after = [...tiles, preview];
    return allTargets(
      after,
      cinema: cinema,
      cinemaSize: cinemaSize,
      stations: stations,
    ).isEmpty;
  }
}

class PathNetwork {
  PathNetwork(Set<Cell> roads, Set<String> stations, Set<Cell> frontier)
    : reachableRoads = Set.unmodifiable(roads),
      reachedStationKeys = Set.unmodifiable(stations),
      frontier = Set.unmodifiable(frontier);
  final Set<Cell> reachableRoads, frontier;
  final Set<String> reachedStationKeys;
}

/// One bounded scan; preview is sacrificed only when no other footprint fits.
class StationCandidates {
  StationCandidates(
    List<Cell> exact,
    List<Cell> connected,
    List<Cell> compatible,
    List<Cell> previewExact,
    List<Cell> previewConnected,
    List<Cell> previewCompatible,
    this.availability,
  ) : exact = List.unmodifiable(exact) {
    final preserving =
        exact.isNotEmpty || connected.isNotEmpty || compatible.isNotEmpty;
    final e = preserving ? exact : previewExact;
    final c = preserving ? connected : previewConnected;
    final f = preserving ? compatible : previewCompatible;
    options = List.unmodifiable(
      e.isNotEmpty
          ? e
          : c.isNotEmpty
          ? c
          : f,
    );
    fallback = e.isNotEmpty
        ? StationFallback.none
        : c.isNotEmpty
        ? StationFallback.connectable
        : StationFallback.freePort;
    discardPreview = !preserving && options.isNotEmpty;
  }
  final List<Cell> exact;
  late final List<Cell> options;
  final StationSizeAvailability availability;
  late final StationFallback fallback;
  late final bool discardPreview;
}
