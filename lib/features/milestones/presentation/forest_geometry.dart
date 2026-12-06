import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';

import '../../../core/theme/water_visual.dart';
import '../domain/water_view_data.dart';
import 'forest_catalog.dart';
import 'board_metrics.dart';

class ForestPiece {
  const ForestPiece(
    this.cell,
    this.artworkId, {
    this.turns = 0,
    this.seed = 0,
    this.artVersion = 1,
  });
  final Cell cell;
  final String artworkId;
  final int turns, seed, artVersion;
}

class ForestMark {
  const ForestMark(
    this.sprite,
    this.worldPin,
    this.scale,
    this.rotation,
    this.shore,
  );
  final ForestSprite sprite;
  final Offset worldPin;
  final double scale, rotation;
  final bool shore;
}

class _UiPath extends PathProxy {
  final path = Path();
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void close() => path.close();
}

Path _parse(String value) {
  final output = _UiPath();
  final normalizer = SvgPathNormalizer();
  for (final segment in SvgPathStringSource(value).parseSegments()) {
    normalizer.emitSegment(segment, output);
  }
  return output.path;
}

const _dirs = ['N', 'E', 'S', 'W'];
const _delta = [Cell(0, -1), Cell(1, 0), Cell(0, 1), Cell(-1, 0)];
Cell _add(Cell a, Cell b) => Cell(a.column + b.column, a.row + b.row);

class ForestBoundaryEdge {
  const ForestBoundaryEdge(this.a, this.b, this.outward);
  final Offset a, b, outward;
}

/// Retains world geometry across camera movement, rebuilding on any visual input change.
class ForestGeometryCache {
  ForestCatalog? _catalog;
  String? _signature;
  ForestGeometry? _geometry;

  ForestGeometry resolve(
    ForestCatalog catalog,
    List<ForestPiece> pieces, {
    Set<Cell> occupied = const {},
  }) {
    final pieceKeys = [
      for (final p in pieces)
        '${p.cell.column},${p.cell.row},${p.artworkId},${p.turns},${p.seed},${p.artVersion}',
    ]..sort();
    final occupiedKeys = [for (final c in occupied) '${c.column},${c.row}']
      ..sort();
    final signature = '${pieceKeys.join(';')}|${occupiedKeys.join(';')}';
    if (identical(_catalog, catalog) && _signature == signature) {
      return _geometry!;
    }
    if (BoardMetrics.enabled) BoardMetrics.worldBuilds++;
    final geometry = ForestGeometry(catalog, pieces, occupied: occupied);
    _catalog = catalog;
    _signature = signature;
    _geometry = geometry;
    return geometry;
  }
}

/// Whole-world terrain in 128-unit coordinates; camera movement does not alter it.
class ForestGeometry {
  ForestGeometry(
    this.catalog,
    List<ForestPiece> pieces, {
    Set<Cell> occupied = const {},
  }) : pieces = List.unmodifiable(pieces) {
    final owners = <Cell, ForestPiece>{};
    for (final piece in pieces) {
      final art = catalog.artworks[piece.artworkId]!;
      for (var y = 0; y < art.extent; y++) {
        for (var x = 0; x < art.extent; x++) {
          owners[Cell(piece.cell.column + x, piece.cell.row + y)] = piece;
        }
      }
    }
    final cells = {...occupied, ...owners.keys};
    var merged = Path();
    var cuts = Path();
    final pieceLand = <ForestPiece, Path>{};
    Path unite(Path a, Path b) => Path.combine(PathOperation.union, a, b);
    for (final piece in pieces) {
      final art = catalog.artworks[piece.artworkId]!;
      final matrix = _matrix(piece, art.extent);
      final shape = _parse(art.land).transform(matrix.storage);
      pieceLand[piece] = shape;
      merged = unite(merged, shape);
      for (final cut in art.waterCuts) {
        cuts = unite(cuts, _parse(cut).transform(matrix.storage));
      }
      for (final entry in art.openWaterCuts.entries) {
        final localDirection = _dirs.indexOf(entry.key);
        final worldDirection = (localDirection + piece.turns) % 4;
        if (!cells.contains(_add(piece.cell, _delta[worldDirection]))) {
          cuts = unite(cuts, _parse(entry.value).transform(matrix.storage));
        }
      }
      final actor = art.actor;
      if (actor != null) {
        marks.add(
          ForestMark(
            actor.sprite,
            MatrixUtils.transformPoint(matrix, actor.worldPin),
            actor.scale,
            0,
            false,
          ),
        );
      }
      for (final pair in [(art.props, false), (art.shoreSlots, true)]) {
        for (final mark in pair.$1) {
          if (pair.$2 && !_open(piece, art, mark, cells)) continue;
          final point = MatrixUtils.transformPoint(matrix, mark.point);
          marks.add(
            ForestMark(
              catalog.sprites[mark.sprite]!,
              point,
              mark.scale,
              mark.rotation + 90 * piece.turns,
              pair.$2,
            ),
          );
        }
      }
    }
    for (final cell in cells) {
      for (final direction in [1, 2]) {
        final neighbor = _add(cell, _delta[direction]);
        if (!cells.contains(neighbor)) continue;
        final left = owners[cell], right = owners[neighbor];
        if (left == null && right == null ||
            identical(left, right) && left != null) {
          continue;
        }
        bool touchesLand(ForestPiece? piece, Cell edge, int side) {
          if (piece == null || !piece.artworkId.startsWith('holdsteg_')) {
            return true;
          }
          final extent = catalog.artworks[piece.artworkId]!.extent;
          final x = edge.column - piece.cell.column;
          final y = edge.row - piece.cell.row;
          return switch (side) {
            0 => x == 0 && y == 0,
            1 => false, // The east gate is a dock above open water.
            2 => x == extent - 1 && y == extent - 1,
            _ => x == 0 && y == extent - 1,
          };
        }

        if (!touchesLand(left, cell, direction) ||
            !touchesLand(right, neighbor, (direction + 2) % 4)) {
          continue;
        }
        final shape = Path()
          ..addPolygon(const [
            Offset(78, 36),
            Offset(128, 22),
            Offset(177, 36),
            Offset(177, 93),
            Offset(128, 106),
            Offset(78, 93),
          ], true);
        final matrix = Matrix4.identity()
          ..translateByDouble(cell.column * 128.0, cell.row * 128.0, 0, 1);
        if (direction == 2) {
          matrix
            ..translateByDouble(64, 64, 0, 1)
            ..rotateZ(math.pi / 2)
            ..translateByDouble(-64, -64, 0, 1);
        }
        merged = unite(merged, shape.transform(matrix.storage));
      }
    }
    for (final cell in cells) {
      if (cells.contains(Cell(cell.column + 1, cell.row)) &&
          cells.contains(Cell(cell.column, cell.row + 1)) &&
          cells.contains(Cell(cell.column + 1, cell.row + 1))) {
        final cornerOwners = [
          owners[cell],
          owners[Cell(cell.column + 1, cell.row)],
          owners[Cell(cell.column, cell.row + 1)],
          owners[Cell(cell.column + 1, cell.row + 1)],
        ];
        final corner = Offset(
          (cell.column + 1) * 128.0,
          (cell.row + 1) * 128.0,
        );
        const insets = [
          Offset(-26, -26),
          Offset(26, -26),
          Offset(-26, 26),
          Offset(26, 26),
        ];
        var allDry = true;
        for (var index = 0; index < cornerOwners.length; index++) {
          final owner = cornerOwners[index];
          if (owner == null ||
              !pieceLand[owner]!.contains(corner + insets[index])) {
            allDry = false;
            break;
          }
        }
        if (!allDry) continue;
        merged = unite(
          merged,
          Path()..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(
                  (cell.column + 1) * 128.0,
                  (cell.row + 1) * 128.0,
                ),
                width: 42,
                height: 42,
              ),
              WaterVisual.forestDryCorner,
            ),
          ),
        );
      }
    }
    final exposed = Path.combine(PathOperation.difference, merged, cuts);
    land = _wavy(exposed, cuts, owners);
    boundary = _boundary(land);
  }
  final ForestCatalog catalog;
  final List<ForestPiece> pieces;
  late final Path land;
  late final List<ForestBoundaryEdge> boundary;
  final List<ForestMark> marks = [];

  static List<ForestBoundaryEdge> _boundary(Path land) {
    final result = <ForestBoundaryEdge>[];
    for (final metric in land.computeMetrics()) {
      var previous = metric.getTangentForOffset(0)!.position;
      for (var distance = 5.0; distance <= metric.length + 5; distance += 5) {
        final next = metric
            .getTangentForOffset(math.min(distance, metric.length))!
            .position;
        final tangent = next - previous;
        if (tangent.distance > 0) {
          final midpoint = (previous + next) / 2;
          var normal = Offset(-tangent.dy, tangent.dx) / tangent.distance;
          if (land.contains(midpoint + normal)) normal = -normal;
          result.add(ForestBoundaryEdge(previous, next, normal));
        }
        previous = next;
      }
    }
    return List.unmodifiable(result);
  }

  static Path _wavy(Path exposed, Path cuts, Map<Cell, ForestPiece> owners) {
    final result = Path()..fillType = exposed.fillType;
    final cutBounds = cuts.getBounds().inflate(4);
    for (final metric in exposed.computeMetrics()) {
      var first = true;
      for (var distance = 0.0; distance < metric.length; distance += 3) {
        final tangent = metric.getTangentForOffset(distance)!;
        final point = tangent.position;
        final cell = Cell((point.dx / 128).floor(), (point.dy / 128).floor());
        final piece =
            owners[cell] ??
            owners[Cell(cell.column - 1, cell.row)] ??
            owners[Cell(cell.column, cell.row - 1)];
        final dx = point.dx - cell.column * 128;
        final dy = point.dy - cell.row * 128;
        final vertical = math.min(dx, 128 - dx) < math.min(dy, 128 - dy);
        final progress = vertical ? dy : dx;
        final edgeX = vertical ? cell.column + (dx > 64 ? 1 : 0) : cell.column;
        final edgeY = vertical ? cell.row : cell.row + (dy > 64 ? 1 : 0);
        final edgeKey =
            ((edgeX * 73856093) ^
                (edgeY * 19349663) ^
                (vertical ? 83492791 : 0) ^
                (piece?.seed ?? 0)) &
            0xffffffff;
        if (tangent.vector.distance == 0) continue;
        final normal =
            Offset(-tangent.vector.dy, tangent.vector.dx) /
            tangent.vector.distance;
        final nearPort = (progress - 64).abs() <= 14;
        final isCut =
            cutBounds.contains(point) &&
            (cuts.contains(point + normal * 3) ||
                cuts.contains(point - normal * 3));
        final amplitude = 1.0 + edgeKey % 3;
        final offset = nearPort || isCut
            ? 0.0
            : amplitude *
                  math.sin(math.pi * progress / 128) *
                  math.sin(
                    2 * math.pi * progress / 128 +
                        (edgeKey % 31) / 31 * math.pi,
                  );
        final shifted = point + normal * offset;
        if (first) {
          result.moveTo(shifted.dx, shifted.dy);
          first = false;
        } else {
          result.lineTo(shifted.dx, shifted.dy);
        }
      }
      if (metric.isClosed) result.close();
    }
    return result;
  }

  static Matrix4 _matrix(ForestPiece p, int extent) {
    final center = 64.0 * extent;
    return Matrix4.identity()
      ..translateByDouble(
        p.cell.column * 128.0 + center,
        p.cell.row * 128.0 + center,
        0,
        1,
      )
      ..rotateZ((p.turns % 4) * math.pi / 2)
      ..translateByDouble(-center, -center, 0, 1);
  }

  static bool _open(
    ForestPiece p,
    ForestArtwork art,
    ForestDecoration mark,
    Set<Cell> occupied,
  ) {
    for (final side in mark.requiresOpen) {
      final local = _dirs.indexOf(side);
      final direction = (local + p.turns) % 4;
      final px = (mark.point.dx / 128).floor().clamp(0, art.extent - 1);
      final py = (mark.point.dy / 128).floor().clamp(0, art.extent - 1);
      final localEdge = switch (local) {
        0 => Cell(px, 0),
        1 => Cell(art.extent - 1, py),
        2 => Cell(px, art.extent - 1),
        _ => Cell(0, py),
      };
      final transformed = MatrixUtils.transformPoint(
        _matrix(p, art.extent),
        Offset((localEdge.column + .5) * 128, (localEdge.row + .5) * 128),
      );
      final edge = Cell(
        (transformed.dx / 128).floor(),
        (transformed.dy / 128).floor(),
      );
      if (occupied.contains(_add(edge, _delta[direction]))) return false;
    }
    return true;
  }
}
