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
  static Set<Cell> _reachable(Map<Cell, int> grid) {
    final visited = <Cell>{lookout};
    final queue = <Cell>[lookout];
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
    }
    return visited;
  }

  static bool compatible(List<WaterTile> tiles) {
    final seen = <Cell>{lookout};
    for (final t in tiles) {
      final c = Cell(t.column, t.row);
      if (!_inside(c) || t.turns < 0 || t.turns > 3 || !seen.add(c)) {
        return false;
      }
    }
    final grid = _grid(tiles);
    for (final entry in grid.entries) {
      for (var side = 0; side < 4; side++) {
        final other = grid[_neighbor(entry.key, side)];
        if (other != null &&
            ((entry.value >> side) & 1) != ((other >> ((side + 2) % 4)) & 1)) {
          return false;
        }
      }
    }
    return _reachable(grid).length == grid.length;
  }

  static Map<Cell, List<int>> targets(
    List<WaterTile> tiles,
    TileType type, {
    Cell? cinema,
  }) {
    if (!compatible(tiles)) return {};
    final grid = _grid(tiles);
    final candidates = <Cell>{};
    for (final c in _reachable(grid)) {
      for (var side = 0; side < 4; side++) {
        final next = _neighbor(c, side);
        if ((grid[c]! & (1 << side)) != 0 &&
            _inside(next) &&
            !grid.containsKey(next) &&
            next != cinema) {
          candidates.add(next);
        }
      }
    }
    final result = <Cell, List<int>>{};
    for (final c in candidates) {
      final rotations = <int>[];
      final masks = <int>{};
      for (var turns = 0; turns < 4; turns++) {
        final value = mask(type, turns);
        if (!masks.add(value)) continue;
        var matches = true;
        for (var side = 0; side < 4; side++) {
          final other = grid[_neighbor(c, side)];
          if (other != null &&
              ((value >> side) & 1) != ((other >> ((side + 2) % 4)) & 1)) {
            matches = false;
            break;
          }
        }
        if (matches) rotations.add(turns);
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
    MilestoneDefinition milestone = gardenCinema,
  }) {
    final occupied = _grid(tiles).keys.toSet();
    final distances = cinemaDistances(tiles, milestone: milestone);
    final result = distances.entries
        .where(
          (entry) =>
              entry.value == milestone.distance &&
              entry.key != preview &&
              List.generate(
                4,
                (side) => _neighbor(entry.key, side),
              ).every((cell) => !occupied.contains(cell)),
        )
        .map((entry) => entry.key)
        .toList();
    result.sort(
      (a, b) => a.row != b.row
          ? a.row.compareTo(b.row)
          : a.column.compareTo(b.column),
    );
    return result;
  }

  static bool arrives(List<WaterTile> tiles, Cell cinema) {
    final grid = _grid(tiles);
    for (final cell in _reachable(grid)) {
      if (cell == lookout) continue;
      for (var side = 0; side < 4; side++) {
        if (_neighbor(cell, side) == cinema &&
            (gardenCinema.entrances & (1 << ((side + 2) % 4))) != 0 &&
            (grid[cell]! & (1 << side)) != 0) {
          return true;
        }
      }
    }
    return false;
  }

  static bool closes(List<WaterTile> tiles, WaterTile preview, {Cell? cinema}) {
    final after = [...tiles, preview];
    return TileType.values.every(
      (type) => targets(after, type, cinema: cinema).isEmpty,
    );
  }
}
