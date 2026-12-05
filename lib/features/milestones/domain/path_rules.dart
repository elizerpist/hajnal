import 'water_board.dart';
import 'milestone_definition.dart';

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
  static Set<Cell> _reachable(Map<Cell, int> grid, [CinemaFootprint? cinema]) {
    final visited = <Cell>{lookout};
    final queue = <Cell>[lookout];
    var cinemaReached = false;
    for (var i = 0; i < queue.length; i++) {
      final current = queue[i];
      for (var side = 0; side < 4; side++) {
        final next = _neighbor(current, side);
        final neighbor = grid[next];
        if ((grid[current]! & (1 << side)) != 0 &&
            neighbor != null &&
            (neighbor & (1 << ((side + 2) % 4))) != 0 &&
            visited.add(next)) {
          queue.add(next);
        }
      }
      if (!cinemaReached &&
          current != lookout &&
          cinema != null &&
          cinema.gates.any(
            (gate) =>
                gate.neighbor == current &&
                (grid[current]! & (1 << ((gate.side + 2) % 4))) != 0,
          )) {
        cinemaReached = true;
        for (final gate in cinema.gates) {
          final road = grid[gate.neighbor];
          if (road != null &&
              (road & (1 << ((gate.side + 2) % 4))) != 0 &&
              visited.add(gate.neighbor)) {
            queue.add(gate.neighbor);
          }
        }
      }
    }
    return visited;
  }

  static bool _arrives(
    Map<Cell, int> grid,
    Set<Cell> reachable,
    CinemaFootprint cinema,
  ) => cinema.gates.any(
    (gate) =>
        gate.neighbor != lookout &&
        reachable.contains(gate.neighbor) &&
        ((grid[gate.neighbor] ?? 0) & (1 << ((gate.side + 2) % 4))) != 0,
  );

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
  }) {
    final footprint = cinema == null
        ? null
        : CinemaFootprint(cinema, cinemaSize);
    if (footprint != null && footprint.cells.any((c) => !_inside(c))) {
      return false;
    }
    final seen = <Cell>{lookout};
    for (final t in tiles) {
      final c = Cell(t.column, t.row);
      if (!_inside(c) || t.turns < 0 || t.turns > 3 || !seen.add(c)) {
        return false;
      }
    }
    if (footprint != null && footprint.cells.any(seen.contains)) return false;
    final grid = _grid(tiles);
    if (grid.entries.any((e) => !_matches(grid, e.key, e.value))) return false;
    return _reachable(grid, footprint).length == grid.length;
  }

  static Map<Cell, List<int>> targets(
    List<WaterTile> tiles,
    TileType type, {
    Cell? cinema,
    int cinemaSize = 1,
  }) {
    if (!compatible(tiles, cinema: cinema, cinemaSize: cinemaSize)) return {};
    final footprint = cinema == null
        ? null
        : CinemaFootprint(cinema, cinemaSize);
    final blocked = footprint?.cells ?? <Cell>{};
    final grid = _grid(tiles);
    final reachable = _reachable(grid, footprint);
    final cinemaReached =
        footprint != null && _arrives(grid, reachable, footprint);
    final candidates = <Cell>{};
    for (final c in reachable) {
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
    if (cinemaReached) {
      for (final gate in footprint.gates) {
        if (_inside(gate.neighbor) && !grid.containsKey(gate.neighbor)) {
          candidates.add(gate.neighbor);
        }
      }
    }
    final result = <Cell, List<int>>{};
    for (final c in candidates) {
      final rotations = <int>[];
      final masks = <int>{};
      for (var turns = 0; turns < 4; turns++) {
        final value = mask(type, turns);
        if (!masks.add(value) || !_matches(grid, c, value)) continue;
        final connectedRoad = List.generate(4, (side) => side).any((side) {
          final other = _neighbor(c, side);
          return reachable.contains(other) &&
              (value & (1 << side)) != 0 &&
              (grid[other]! & (1 << ((side + 2) % 4))) != 0;
        });
        final connectedCinema =
            cinemaReached &&
            footprint.gates.any(
              (gate) =>
                  gate.neighbor == c &&
                  (value & (1 << ((gate.side + 2) % 4))) != 0,
            );
        if (connectedRoad || connectedCinema) rotations.add(turns);
      }
      if (rotations.isNotEmpty) result[c] = rotations;
    }
    return result;
  }

  static Map<Cell, int> cinemaDistances(
    List<WaterTile> tiles, {
    MilestoneDefinition milestone = gardenCinema,
  }) {
    if (!compatible(tiles)) return {};
    final grid = _grid(tiles);
    final distances = <Cell, int>{};
    final orientations = <int>{
      for (final type in TileType.values)
        for (var turn = 0; turn < 4; turn++) mask(type, turn),
    };
    void visit(int cost, Cell? last) {
      final frontier = <Cell>{};
      final sources = last == null ? _reachable(grid) : <Cell>{last};
      for (final source in sources) {
        final sourceMask = grid[source]!;
        for (var side = 0; side < 4; side++) {
          final next = _neighbor(source, side);
          if ((sourceMask & (1 << side)) != 0 &&
              _inside(next) &&
              !grid.containsKey(next)) {
            frontier.add(next);
          }
        }
      }
      for (final cell in frontier) {
        final previous = distances[cell];
        if (previous == null || cost < previous) distances[cell] = cost;
        if (cost == milestone.distance) continue;
        for (final value in orientations) {
          var valid = true;
          for (var side = 0; side < 4; side++) {
            final other = grid[_neighbor(cell, side)];
            if (other != null &&
                ((value >> side) & 1) != ((other >> ((side + 2) % 4)) & 1)) {
              valid = false;
              break;
            }
          }
          if (!valid) continue;
          grid[cell] = value;
          visit(cost + 1, cell);
          grid.remove(cell);
        }
      }
    }

    visit(0, null);
    return distances;
  }

  static List<Cell> cinemaCandidates(
    List<WaterTile> tiles, {
    Cell? preview,
    int size = 1,
    MilestoneDefinition milestone = gardenCinema,
  }) {
    if (!compatible(tiles)) return [];
    final grid = _grid(tiles);
    final occupied = grid.keys.toSet();
    final initial = _reachable(grid);
    final orientations = <int>{
      for (final type in TileType.values)
        for (var turn = 0; turn < 4; turn++) mask(type, turn),
    };
    final result = <Cell>[];
    for (var y = 0; y <= WaterBoard.size - size; y++) {
      for (var x = 0; x <= WaterBoard.size - size; x++) {
        final anchor = Cell(x, y);
        final cinema = CinemaFootprint(anchor, size);
        final footprint = cinema.cells;
        if (footprint.contains(preview) ||
            footprint.any(occupied.contains) ||
            footprint.any(
              (c) => List.generate(
                4,
                (side) => _neighbor(c, side),
              ).any(occupied.contains),
            )) {
          continue;
        }
        final gates = cinema.gates
            .where((gate) => _inside(gate.neighbor))
            .toList();
        if (gates.isEmpty) continue;

        int? search(int cost, Cell? last) {
          final frontier = <Cell>{};
          for (final source in last == null ? initial : <Cell>{last}) {
            for (var side = 0; side < 4; side++) {
              final next = _neighbor(source, side);
              if ((grid[source]! & (1 << side)) != 0 &&
                  _inside(next) &&
                  !grid.containsKey(next) &&
                  !footprint.contains(next)) {
                frontier.add(next);
              }
            }
          }
          int? best;
          for (final cell in frontier) {
            if (!gates.any(
              (gate) =>
                  (gate.neighbor.column - cell.column).abs() +
                      (gate.neighbor.row - cell.row).abs() <=
                  milestone.distance - cost - 1,
            )) {
              continue;
            }
            for (final value in orientations) {
              if (!_matches(grid, cell, value)) continue;
              final newCost = cost + 1;
              if (gates.any(
                (gate) =>
                    gate.neighbor == cell &&
                    (value & (1 << ((gate.side + 2) % 4))) != 0,
              )) {
                return newCost;
              }
              if (newCost >= milestone.distance) continue;
              grid[cell] = value;
              final found = search(newCost, cell);
              grid.remove(cell);
              if (found != null && (best == null || found < best)) best = found;
            }
          }
          return best;
        }

        if (search(0, null) == milestone.distance) result.add(anchor);
      }
    }
    return result;
  }

  static bool arrives(
    List<WaterTile> tiles,
    Cell cinema, {
    int cinemaSize = 1,
  }) {
    final footprint = CinemaFootprint(cinema, cinemaSize);
    final grid = _grid(tiles);
    return _arrives(grid, _reachable(grid, footprint), footprint);
  }

  static bool closes(
    List<WaterTile> tiles,
    WaterTile preview, {
    Cell? cinema,
    int cinemaSize = 1,
  }) {
    final after = [...tiles, preview];
    return TileType.values.every(
      (type) =>
          targets(after, type, cinema: cinema, cinemaSize: cinemaSize).isEmpty,
    );
  }
}
