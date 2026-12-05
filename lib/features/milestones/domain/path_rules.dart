import 'milestone_definition.dart';
import 'water_board.dart';

class _Network {
  _Network(this.roads, this.stations);
  final Set<Cell> roads;
  final Set<int> stations;
}

abstract final class PathRules {
  static const lookout = Cell(4, 6);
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
  static Map<Cell, int> _grid(List<WaterTile> tiles) => {
    lookout: 2,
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
  ]) {
    final roads = <Cell>{lookout};
    final reached = <int>{};
    final queue = <Cell>[lookout];
    for (var i = 0; i < queue.length; i++) {
      final current = queue[i];
      for (var side = 0; side < 4; side++) {
        final next = _neighbor(current, side);
        final neighbor = grid[next];
        if ((grid[current]! & (1 << side)) != 0 &&
            neighbor != null &&
            (neighbor & (1 << ((side + 2) % 4))) != 0 &&
            roads.add(next)) {
          queue.add(next);
        }
      }
      if (current == lookout) continue;
      for (var index = 0; index < stations.length; index++) {
        if (reached.contains(index)) continue;
        final station = stations[index];
        if (!station.gates.any(
          (gate) =>
              gate.neighbor == current &&
              (grid[current]! & (1 << ((gate.side + 2) % 4))) != 0,
        )) {
          continue;
        }
        reached.add(index);
        for (final gate in station.gates) {
          final road = grid[gate.neighbor];
          if (road != null &&
              (road & (1 << ((gate.side + 2) % 4))) != 0 &&
              roads.add(gate.neighbor)) {
            queue.add(gate.neighbor);
          }
        }
      }
    }
    return _Network(roads, reached);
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
  }) {
    final footprints = _stations(stations, cinema, cinemaSize);
    final seen = <Cell>{lookout};
    for (final t in tiles) {
      final c = Cell(t.column, t.row);
      if (!_inside(c) || t.turns < 0 || t.turns > 3 || !seen.add(c)) {
        return false;
      }
    }
    for (final station in footprints) {
      for (final c in station.cells) {
        if (!_inside(c) || !seen.add(c)) return false;
      }
    }
    final grid = _grid(tiles);
    if (grid.entries.any((e) => !_matches(grid, e.key, e.value))) return false;
    return _reachable(grid, footprints).roads.length == grid.length;
  }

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
    final footprints = _stations(stations, cinema, cinemaSize);
    if (!compatible(tiles, stations: footprints)) return {};
    final blocked = <Cell>{for (final station in footprints) ...station.cells};
    final grid = _grid(tiles);
    final network = _reachable(grid, footprints);
    final candidates = _frontier(grid, network, footprints, blocked);
    final result = <Cell, List<int>>{};
    for (final c in candidates) {
      final rotations = <int>[];
      final masks = <int>{};
      for (var turns = 0; turns < 4; turns++) {
        final value = mask(type, turns);
        if (!masks.add(value) || !_matches(grid, c, value)) continue;
        if (_connected(grid, network, footprints, c, value)) {
          rotations.add(turns);
        }
      }
      if (rotations.isNotEmpty) result[c] = rotations;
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
    final grid = _grid(tiles);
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
  }) {
    final existing = stations.toList();
    if ((size != 1 && size != 2) || !compatible(tiles, stations: existing)) {
      return [];
    }
    final grid = _grid(tiles);
    final occupied = <Cell>{
      ...grid.keys,
      for (final station in existing) ...station.cells,
    };
    final orientations = <int>{
      for (final type in TileType.values)
        for (var turn = 0; turn < 4; turn++) mask(type, turn),
    };
    final result = <Cell>[];
    for (var y = 0; y <= WaterBoard.size - size; y++) {
      for (var x = 0; x <= WaterBoard.size - size; x++) {
        final anchor = Cell(x, y);
        final candidate = CinemaFootprint(anchor, size);
        if (candidate.cells.contains(preview) ||
            candidate.cells.any(occupied.contains)) {
          continue;
        }
        final gates = candidate.gates
            .where((gate) => _inside(gate.neighbor))
            .toList();
        if (gates.isEmpty) continue;
        final all = [...existing, candidate];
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
                  (p.column - q.column).abs() +
                  (p.row - q.row).abs() +
                  lower[q]!;
              if (d < lower[p]!) lower[p] = d;
            }
          }
        }
        int optimistic(Cell c) => gatePoints
            .map(
              (p) =>
                  (p.column - c.column).abs() +
                  (p.row - c.row).abs() +
                  lower[p]!,
            )
            .reduce((a, b) => a < b ? a : b);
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

        if (search(0) == milestone.distance) result.add(anchor);
      }
    }
    return result;
  }

  static bool arrives(
    List<WaterTile> tiles,
    Cell cinema, {
    int cinemaSize = 1,
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final footprints = _stations(stations, cinema, cinemaSize);
    final index = footprints.indexWhere(
      (s) => s.anchor == cinema && s.size == cinemaSize,
    );
    return _reachable(_grid(tiles), footprints).stations.contains(index);
  }

  static bool closes(
    List<WaterTile> tiles,
    WaterTile preview, {
    Cell? cinema,
    int cinemaSize = 1,
    Iterable<CinemaFootprint> stations = const [],
  }) {
    final after = [...tiles, preview];
    return TileType.values.every(
      (type) => targets(
        after,
        type,
        cinema: cinema,
        cinemaSize: cinemaSize,
        stations: stations,
      ).isEmpty,
    );
  }
}
