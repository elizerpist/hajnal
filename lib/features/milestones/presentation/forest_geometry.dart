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
    this.owner,
  );
  final ForestPiece? owner;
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

final _preparedPaths = Expando<Map<String, Path>>('forest-paths');
Path _prepared(ForestCatalog catalog, ForestPiece piece, String source) {
  final cache = _preparedPaths[catalog] ??= {};
  return cache.putIfAbsent('${piece.artVersion}:$source', () => _parse(source));
}

const _dirs = ['N', 'E', 'S', 'W'];
const _delta = [Cell(0, -1), Cell(1, 0), Cell(0, 1), Cell(-1, 0)];
Cell _add(Cell a, Cell b) => Cell(a.column + b.column, a.row + b.row);

class ForestBoundaryEdge {
  const ForestBoundaryEdge(this.a, this.b, this.outward);
  final Offset a, b, outward;
}

/// A retained four-cell block. The halo is used to calculate shared edges;
/// clipping affects drawing only, never the edge or shoreline calculation.
class ForestBlock {
  ForestBlock(this.column, this.row, this.geometry);
  final int column, row;
  final ForestGeometry geometry;
  Rect get bounds => Rect.fromLTWH(column * 512.0, row * 512.0, 512, 512);
  bool contains(Cell cell) =>
      cell.column >= column * 4 &&
      cell.column < (column + 1) * 4 &&
      cell.row >= row * 4 &&
      cell.row < (row + 1) * 4;
}

/// The stored and transient worlds share exactly the same local generator.
class ForestBlockCache {
  ForestCatalog? _catalog;
  final Map<(int, int), (String, ForestBlock)> _blocks = {};
  String? _signature;
  ForestGeometry? _world;
  String? _previewSignature;
  ForestGeometry? _preview;

  String _pieceKey(ForestPiece p) =>
      '${p.cell.column},${p.cell.row},${p.artworkId},${p.turns},${p.seed},${p.artVersion}';

  ForestGeometry resolve(
    ForestCatalog catalog,
    List<ForestPiece> pieces, {
    Set<Cell> occupied = const {},
    ForestPiece? preview,
  }) {
    if (!identical(_catalog, catalog)) {
      _catalog = catalog;
      _blocks.clear();
      _signature = null;
      _previewSignature = null;
      if (BoardMetrics.enabled) BoardMetrics.worldBuilds++;
    }
    final entries = [for (final p in pieces) _pieceKey(p)]..sort();
    final cells = [for (final c in occupied) '${c.column},${c.row}']..sort();
    final signature = '${entries.join(';')}|${cells.join(';')}';
    if (_signature != signature) {
      final next = <ForestBlock>[];
      for (var y = 0; y < 4; y++) {
        for (var x = 0; x < 4; x++) {
          next.add(_resolveBlock(catalog, pieces, occupied, x, y));
        }
      }
      _world = ForestGeometry._composite(catalog, pieces, next);
      _signature = signature;
      _previewSignature = null;
    }
    if (preview == null) return _world!;
    final key = '$signature|${_pieceKey(preview)}';
    if (_previewSignature == key) return _preview!;
    final withPreview = [...pieces, preview];
    final blocks = <ForestBlock>[];
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 4; x++) {
        final original = _blocks[(x, y)]!.$2;
        blocks.add(
          _affects(catalog, preview, x, y)
              ? _buildBlock(catalog, withPreview, occupied, x, y)
              : original,
        );
      }
    }
    _preview = ForestGeometry._composite(
      catalog,
      withPreview,
      blocks,
      stableBlocks: _world!.blocks,
    );
    _previewSignature = key;
    return _preview!;
  }

  bool _affects(ForestCatalog catalog, ForestPiece piece, int x, int y) {
    final extent = catalog.artworks[piece.artworkId]!.extent;
    return piece.cell.column < x * 4 + 5 &&
        piece.cell.column + extent > x * 4 - 1 &&
        piece.cell.row < y * 4 + 5 &&
        piece.cell.row + extent > y * 4 - 1;
  }

  bool _cellAffects(Cell cell, int x, int y) =>
      cell.column >= x * 4 - 1 &&
      cell.column < x * 4 + 5 &&
      cell.row >= y * 4 - 1 &&
      cell.row < y * 4 + 5;

  (List<ForestPiece>, Set<Cell>, String) _inputs(
    ForestCatalog catalog,
    List<ForestPiece> pieces,
    Set<Cell> occupied,
    int x,
    int y,
  ) {
    final local = pieces.where((p) => _affects(catalog, p, x, y)).toList();
    final cells = occupied.where((c) => _cellAffects(c, x, y)).toSet();
    final entries = [for (final p in local) _pieceKey(p)]..sort();
    final occupiedKeys = [for (final c in cells) '${c.column},${c.row}']
      ..sort();
    return (local, cells, '${entries.join(';')}|${occupiedKeys.join(';')}');
  }

  ForestBlock _resolveBlock(
    ForestCatalog catalog,
    List<ForestPiece> pieces,
    Set<Cell> occupied,
    int x,
    int y,
  ) {
    final input = _inputs(catalog, pieces, occupied, x, y);
    final previous = _blocks[(x, y)];
    if (previous != null && previous.$1 == input.$3) return previous.$2;
    final block = _build(catalog, input.$1, input.$2, x, y);
    _blocks[(x, y)] = (input.$3, block);
    return block;
  }

  ForestBlock _buildBlock(
    ForestCatalog catalog,
    List<ForestPiece> pieces,
    Set<Cell> occupied,
    int x,
    int y,
  ) {
    final input = _inputs(catalog, pieces, occupied, x, y);
    return _build(catalog, input.$1, input.$2, x, y);
  }

  ForestBlock _build(
    ForestCatalog catalog,
    List<ForestPiece> pieces,
    Set<Cell> occupied,
    int x,
    int y,
  ) {
    if (BoardMetrics.enabled) BoardMetrics.localBuilds++;
    return ForestBlock(
      x,
      y,
      ForestGeometry(catalog, pieces, occupied: occupied),
    );
  }
}

/// Whole-world terrain in 128-unit coordinates; camera movement does not alter it.
class ForestGeometry {
  ForestGeometry(
    this.catalog,
    List<ForestPiece> pieces, {
    Set<Cell> occupied = const {},
  }) : pieces = List.unmodifiable(pieces),
       blocks = const [],
       stableBlocks = const [] {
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
      final shape = _prepared(
        catalog,
        piece,
        art.land,
      ).transform(matrix.storage);
      pieceLand[piece] = shape;
      merged = unite(merged, shape);
      for (final cut in art.waterCuts) {
        cuts = unite(
          cuts,
          _prepared(catalog, piece, cut).transform(matrix.storage),
        );
      }
      for (final entry in art.openWaterCuts.entries) {
        final localDirection = _dirs.indexOf(entry.key);
        final worldDirection = (localDirection + piece.turns) % 4;
        if (!cells.contains(_add(piece.cell, _delta[worldDirection]))) {
          cuts = unite(
            cuts,
            _prepared(catalog, piece, entry.value).transform(matrix.storage),
          );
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
            piece,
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
              piece,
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
    _land = _wavy(exposed, cuts, owners);
    _boundaryEdges = _boundary(_land!);
  }
  ForestGeometry._composite(
    this.catalog,
    List<ForestPiece> pieces,
    this.blocks, {
    List<ForestBlock>? stableBlocks,
  }) : pieces = List.unmodifiable(pieces),
       stableBlocks = stableBlocks ?? blocks {
    for (final block in blocks) {
      marks.addAll(
        block.geometry.marks.where((mark) {
          final owner = mark.owner;
          return owner != null && block.contains(owner.cell);
        }),
      );
    }
  }

  final ForestCatalog catalog;
  final List<ForestPiece> pieces;
  final List<ForestBlock> blocks;
  final List<ForestBlock> stableBlocks;
  Path? _land;
  List<ForestBoundaryEdge>? _boundaryEdges;
  Path get land => _land ??= () {
    final result = Path();
    for (final block in blocks) {
      result.addPath(
        Path.combine(
          PathOperation.intersect,
          block.geometry.land,
          Path()..addRect(block.bounds),
        ),
        Offset.zero,
      );
    }
    return result;
  }();
  List<ForestBoundaryEdge> get boundary => _boundaryEdges ??= [
    for (final block in blocks)
      for (final edge in block.geometry.boundary)
        if (block.bounds.contains((edge.a + edge.b) / 2)) edge,
  ];
  final List<ForestMark> marks = [];

  static List<ForestBoundaryEdge> _boundary(Path land) {
    final result = <ForestBoundaryEdge>[];
    for (final metric in land.computeMetrics()) {
      var previousDistance = 0.0;
      var previous = metric.getTangentForOffset(0)!.position;
      for (
        var distance = 5.0;
        previousDistance < metric.length;
        distance += 5
      ) {
        final end = math.min(distance, metric.length);
        final next = metric.getTangentForOffset(end)!.position;
        final cuts = <(double, Offset)>[];
        for (final vertical in [true, false]) {
          final startValue = vertical ? previous.dx : previous.dy;
          final endValue = vertical ? next.dx : next.dy;
          if ((startValue / 512).floor() == (endValue / 512).floor()) continue;
          final line =
              math.max((startValue / 512).floor(), (endValue / 512).floor()) *
              512.0;
          var low = previousDistance, high = end;
          for (var i = 0; i < 24; i++) {
            final middle = (low + high) / 2;
            final point = metric.getTangentForOffset(middle)!.position;
            final value = vertical ? point.dx : point.dy;
            if ((value < line) == (startValue < line)) {
              low = middle;
            } else {
              high = middle;
            }
          }
          final position = metric
              .getTangentForOffset((low + high) / 2)!
              .position;
          cuts.add((
            (low + high) / 2,
            vertical ? Offset(line, position.dy) : Offset(position.dx, line),
          ));
        }
        cuts.sort((a, b) => a.$1.compareTo(b.$1));
        var from = previous;
        for (final to in [...cuts.map((cut) => cut.$2), next]) {
          final tangent = to - from;
          if (tangent.distance > 0) {
            final midpoint = (from + to) / 2;
            var normal = Offset(-tangent.dy, tangent.dx) / tangent.distance;
            if (land.contains(midpoint + normal)) normal = -normal;
            result.add(ForestBoundaryEdge(from, to, normal));
          }
          from = to;
        }
        previous = next;
        previousDistance = end;
      }
    }
    return List.unmodifiable(result);
  }

  static Path _wavy(Path exposed, Path cuts, Map<Cell, ForestPiece> owners) {
    final result = Path()..fillType = exposed.fillType;
    final cutBounds = cuts.getBounds().inflate(4);

    Offset shift(Offset point, Offset tangent) {
      if (tangent.distance == 0) return point;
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
      var normal = Offset(-tangent.dy, tangent.dx) / tangent.distance;
      if (exposed.contains(point + normal * 3)) normal = -normal;
      final isCut =
          cutBounds.contains(point) &&
          (cuts.contains(point + normal * 3) ||
              cuts.contains(point - normal * 3));
      final offset = (progress - 64).abs() <= 14 || isCut
          ? 0.0
          : (1.0 + edgeKey % 3) *
                math.sin(math.pi * progress / 128) *
                math.sin(
                  2 * math.pi * progress / 128 + (edgeKey % 31) / 31 * math.pi,
                );
      final shifted = point + normal * offset;
      // A displaced sample remains on its original side of each block edge.
      final blockX = (point.dx / 512).floor() * 512.0;
      final blockY = (point.dy / 512).floor() * 512.0;
      return Offset(
        shifted.dx.clamp(blockX, blockX + 512),
        shifted.dy.clamp(blockY, blockY + 512),
      );
    }

    double seamCoordinate(double line, double estimate, bool vertical) {
      bool inside(double along) => exposed.contains(
        vertical ? Offset(line + .01, along) : Offset(along, line + .01),
      );
      final start = (estimate / 16).floor() * 16 - 16;
      double? best;
      for (var i = 0; i < 48; i++) {
        var low = (start + i).toDouble(), high = low + 1;
        final initial = inside(low);
        if (initial == inside(high)) continue;
        for (var bit = 0; bit < 20; bit++) {
          final middle = (low + high) / 2;
          if (inside(middle) == initial) {
            low = middle;
          } else {
            high = middle;
          }
        }
        final candidate = (low + high) / 2;
        if (best == null ||
            (candidate - estimate).abs() < (best - estimate).abs()) {
          best = candidate;
        }
      }
      return best ?? (estimate * 16).roundToDouble() / 16;
    }

    for (final metric in exposed.computeMetrics()) {
      final first = metric.getTangentForOffset(0)!;
      final initial = shift(first.position, first.vector);
      result.moveTo(initial.dx, initial.dy);
      var previous = first;
      var previousDistance = 0.0;
      for (
        var distance = 3.0;
        previousDistance < metric.length;
        distance += 3
      ) {
        final end = math.min(distance, metric.length);
        final next = metric.getTangentForOffset(end)!;
        final seams = <(double, Offset)>[];
        for (final vertical in [true, false]) {
          final a = vertical ? previous.position.dx : previous.position.dy;
          final b = vertical ? next.position.dx : next.position.dy;
          if ((a / 512).floor() == (b / 512).floor() || a == b) continue;
          final line = math.max((a / 512).floor(), (b / 512).floor()) * 512.0;
          final t = (line - a) / (b - a);
          final crossing = Offset.lerp(previous.position, next.position, t)!;
          final along = seamCoordinate(
            line,
            vertical ? crossing.dy : crossing.dx,
            vertical,
          );
          final raw = vertical ? Offset(line, along) : Offset(along, line);
          seams.add((t, raw));
        }
        seams.sort((a, b) => a.$1.compareTo(b.$1));
        for (final seam in seams) {
          result.lineTo(seam.$2.dx, seam.$2.dy);
        }
        final shifted = shift(next.position, next.vector);
        result.lineTo(shifted.dx, shifted.dy);
        previous = next;
        previousDistance = end;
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
