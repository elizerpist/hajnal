import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';

import '../../../core/theme/water_visual.dart';
import '../domain/water_view_data.dart';
import 'forest_catalog.dart';
import '../../../core/forest_template_archive.dart';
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

Path parseForestPath(String value) {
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
  return cache.putIfAbsent(
    '${piece.artVersion}:$source',
    () => parseForestPath(source),
  );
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
  ForestBlockCache({this.incremental = true});

  final bool incremental;
  static final _localCatalogs = Expando<_LocalCatalog>('forest-local-catalog');
  static String? _sharedKey;
  static _LocalCatalog? _sharedCatalog;

  static void prepare(ForestCatalog catalog) {
    if (_localCatalogs[catalog] != null) {
      return;
    }
    final key = jsonEncode([
      catalog.templateArchives != null,
      for (final art in catalog.artworks.values)
        [art.id, art.extent, art.land, art.waterCuts, art.openWaterCuts],
    ]);
    if (_sharedKey != key) {
      _sharedCatalog = catalog.templateArchives == null
          ? _LocalCatalog(catalog)
          : _LocalCatalog.fromArchive(catalog);
      _sharedKey = key;
    }
    _localCatalogs[catalog] = _sharedCatalog;
  }

  /// Used by the asset generator, never by the normal application route.
  static void generateTemplates(
    ForestCatalog catalog,
    void Function(String artwork, String key, Object value) output,
  ) {
    final generated = _LocalCatalog(catalog);
    for (final entry in generated.templates.entries) {
      output(entry.key.$1, _LocalCatalog.key(entry.key), entry.value.encode());
    }
  }

  ForestCatalog? _catalog;
  Object? _persistentIdentity;
  Object? _coverage;
  _LocalScene? _localWorld;
  _LocalScene? _localPreview;
  final Map<(int, int), (String, ForestBlock)> _blocks = {};
  String? _signature;
  List<ForestPiece>? _signaturePieces;
  Set<Cell>? _signatureOccupied;
  bool _signatureSnapshotCurrent = false;
  ForestGeometry? _world;
  String? _previewSignature;
  ForestGeometry? _preview;
  ForestPiece? _promotablePreview;

  String _pieceKey(ForestPiece p) =>
      '${p.cell.column},${p.cell.row},${p.artworkId},${p.turns},${p.seed},${p.artVersion}';

  bool _samePromotedPieces(List<ForestPiece> pieces) {
    final old = _signaturePieces;
    final preview = _promotablePreview;
    if (!_signatureSnapshotCurrent ||
        old == null ||
        preview == null ||
        pieces.length != old.length + 1) {
      return false;
    }
    final next = pieces.map(_pieceKey).toList()..remove(_pieceKey(preview));
    final before = old.map(_pieceKey).toList()..sort();
    next.sort();
    return before.length == next.length &&
        before.indexed.every((entry) => entry.$2 == next[entry.$1]);
  }

  bool _canPromote(Object? next) {
    final old = _persistentIdentity;
    final piece = _promotablePreview;
    if (old is! WaterState ||
        next is! WaterState ||
        piece == null ||
        next.revision != old.revision + 1 ||
        next.boardSeed != old.boardSeed ||
        next.extended != old.extended) {
      return false;
    }
    final tile = next.roadOwners[piece.cell];
    if (tile == null ||
        tile.variantId != piece.artworkId ||
        tile.turns != piece.turns ||
        tile.visualSeed != piece.seed ||
        tile.artVersion != piece.artVersion) {
      return false;
    }
    for (var y = -1; y <= 1; y++) {
      for (var x = -1; x <= 1; x++) {
        if (x == 0 && y == 0) {
          continue;
        }
        final cell = Cell(piece.cell.column + x, piece.cell.row + y);
        final a = old.roadOwners[cell], b = next.roadOwners[cell];
        if ((a == null) != (b == null) ||
            a != null &&
                b != null &&
                (a.type != b.type ||
                    a.variantId != b.variantId ||
                    a.turns != b.turns ||
                    a.visualSeed != b.visualSeed ||
                    a.artVersion != b.artVersion)) {
          return false;
        }
        final s = old.stationOwners[cell], t = next.stationOwners[cell];
        if ((s == null) != (t == null) ||
            s != null &&
                t != null &&
                (s.key != t.key || s.anchor != t.anchor || s.size != t.size)) {
          return false;
        }
      }
    }
    return true;
  }

  bool _samePersistentInputs(List<ForestPiece> pieces, Set<Cell> occupied) {
    if (!_signatureSnapshotCurrent) {
      return false;
    }
    final oldPieces = _signaturePieces;
    final oldOccupied = _signatureOccupied;
    if (oldPieces == null ||
        oldOccupied == null ||
        oldPieces.length != pieces.length ||
        oldOccupied.length != occupied.length ||
        !oldOccupied.containsAll(occupied)) {
      return false;
    }
    for (var i = 0; i < pieces.length; i++) {
      final a = oldPieces[i], b = pieces[i];
      if (a.cell != b.cell ||
          a.artworkId != b.artworkId ||
          a.turns != b.turns ||
          a.seed != b.seed ||
          a.artVersion != b.artVersion) {
        return false;
      }
    }
    return true;
  }

  ForestGeometry resolve(
    ForestCatalog catalog,
    List<ForestPiece> pieces, {
    Set<Cell> occupied = const {},
    ForestPiece? preview,
    Object? persistentIdentity,
    Object? coverage,
  }) {
    if (!identical(_catalog, catalog)) {
      _catalog = catalog;
      _persistentIdentity = null;
      _localWorld = null;
      _localPreview = null;
      _blocks.clear();
      _signature = null;
      _signaturePieces = null;
      _signatureOccupied = null;
      _signatureSnapshotCurrent = false;
      _previewSignature = null;
      _promotablePreview = null;
      if (BoardMetrics.enabled) {
        BoardMetrics.worldBuilds++;
      }
    }
    var signature = _signature;
    List<String>? entries;
    final promote =
        _preview != null &&
        (_coverage == coverage || _samePromotedPieces(pieces)) &&
        _canPromote(persistentIdentity);
    final inputsUnchanged =
        !promote &&
        (persistentIdentity != null &&
                _coverage == coverage &&
                identical(_persistentIdentity, persistentIdentity) ||
            _samePersistentInputs(pieces, occupied));
    if (!inputsUnchanged) {
      if (promote) {
        signature = 'revision:${(persistentIdentity as WaterState).revision}';
      } else {
        entries = [for (final p in pieces) _pieceKey(p)]..sort();
        final cells = [for (final c in occupied) '${c.column},${c.row}']
          ..sort();
        signature = '${entries.join(';')}|${cells.join(';')}';
      }
    }
    if (_signature != signature) {
      final next = <ForestBlock>[];
      final promoted = promote;
      prepare(catalog);
      final composer = _LocalComposer(_localCatalogs[catalog]!);
      if (promoted && _localPreview != null) {
        _localPreview!.commit();
        _preview!._commitLocalMarks();
        _localWorld = _localPreview;
        _world = _preview;
      } else {
        if (catalog.templateArchives == null) {
          for (var y = 0; y < 4; y++) {
            for (var x = 0; x < 4; x++) {
              next.add(_resolveBlock(catalog, pieces, occupied, x, y));
            }
          }
        }
        final previousWorld = _world;
        final previousScene = _localWorld;
        if (!incremental || previousWorld == null || previousScene == null) {
          _world = ForestGeometry._composite(catalog, pieces, next);
          _localWorld = composer.compose(pieces, occupied);
          _world!._setLocalScene(_localWorld!);
        } else {
          final oldPieces = previousWorld.pieces.toList(growable: false);
          final oldByKey = {
            for (final piece in oldPieces) _pieceKey(piece): piece,
          };
          final canonical = [
            for (final piece in pieces) oldByKey[_pieceKey(piece)] ?? piece,
          ];
          final newKeys = canonical.map(_pieceKey).toSet();
          final changedPieces = [
            for (final piece in oldPieces)
              if (!newKeys.contains(_pieceKey(piece))) piece,
            for (final piece in canonical)
              if (!oldByKey.containsKey(_pieceKey(piece))) piece,
          ];
          final changedCells = <Cell>{};
          for (final piece in changedPieces) {
            final extent = catalog.artworks[piece.artworkId]!.extent;
            for (var y = 0; y < extent; y++) {
              for (var x = 0; x < extent; x++) {
                changedCells.add(
                  Cell(piece.cell.column + x, piece.cell.row + y),
                );
              }
            }
          }
          final oldOccupied = _signatureSnapshotCurrent
              ? _signatureOccupied!
              : previousScene.occupied;
          changedCells.addAll(oldOccupied.difference(occupied));
          changedCells.addAll(occupied.difference(oldOccupied));
          final affected = <Cell>{
            for (final cell in changedCells)
              for (final delta in [const Cell(0, 0), ..._delta])
                Cell(cell.column + delta.column, cell.row + delta.row),
          };
          _world = ForestGeometry._composite(catalog, canonical, next);
          _localWorld = composer.compose(
            canonical,
            occupied,
            previous: previousScene,
            affected: affected,
          );
          _world!._setLocalScene(_localWorld!, base: previousWorld);
          _localWorld!.commit();
          _world!._commitLocalMarks();
        }
      }
      _signature = signature;
      _previewSignature = null;
      _promotablePreview = null;
    }
    if (!inputsUnchanged && !promote) {
      _signaturePieces = List.of(pieces);
      _signatureOccupied = Set.of(occupied);
      _signatureSnapshotCurrent = true;
    } else if (promote) {
      _signatureSnapshotCurrent = false;
    }
    _persistentIdentity = persistentIdentity;
    _coverage = coverage;
    if (preview == null) {
      return _world!;
    }
    final key = '$signature|${_pieceKey(preview)}';
    if (_previewSignature == key) {
      return _preview!;
    }
    final withPreview = _PreviewPieces(pieces, preview);
    final extent = catalog.artworks[preview.artworkId]!.extent;
    final affected = <Cell>{
      for (var y = 0; y < extent; y++)
        for (var x = 0; x < extent; x++)
          for (final delta in [const Cell(0, 0), ..._delta])
            Cell(
              preview.cell.column + x + delta.column,
              preview.cell.row + y + delta.row,
            ),
    };
    _localPreview = _LocalComposer(_localCatalogs[catalog]!).compose(
      withPreview,
      occupied,
      previous: _localWorld,
      affected: affected,
      overlay: preview,
    );
    _preview = ForestGeometry._composite(
      catalog,
      withPreview,
      _world!.blocks,
      stableBlocks: _world!.blocks,
      includeMarks: false,
      retainPieces: true,
    );
    _preview!._setLocalScene(_localPreview!, base: _world);
    _promotablePreview = preview;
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
        _marks.add(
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
          _marks.add(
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
    bool includeMarks = true,
    bool retainPieces = false,
  }) : pieces = retainPieces ? pieces : List.unmodifiable(pieces),
       stableBlocks = stableBlocks ?? blocks {
    if (includeMarks) {
      for (final block in blocks) {
        _marks.addAll(
          block.geometry.marks.where((mark) {
            final owner = mark.owner;
            return owner != null && block.contains(owner.cell);
          }),
        );
      }
    }
  }

  final ForestCatalog catalog;
  final List<ForestPiece> pieces;
  final List<ForestBlock> blocks;
  final List<ForestBlock> stableBlocks;
  Iterable<ForestLandFragment> _fragments = const [];
  Iterable<ForestLandFragment> get fragments => _fragments;
  _LocalScene? _localScene;
  Object get fragmentSceneIdentity => _localScene ?? this;
  Object? get fragmentBaseIdentity => _localScene?.previous;
  @visibleForTesting
  int get debugLocalOverlayDepth => _localScene?.overlayDepth ?? 0;
  @visibleForTesting
  int get debugRetainedSceneDepth => _localScene?.retainedDepth ?? 0;
  @visibleForTesting
  int get debugMarkOverlayDepth {
    var depth = 0;
    var current = _localMarks;
    while (current is _OverlayMap<ForestPiece, List<ForestMark>>) {
      depth++;
      current = current.base;
    }
    return depth;
  }

  Iterable<ForestLandFragment> get addedFragments =>
      _localScene?.added ?? fragments;
  Iterable<ForestLandFragment> get removedFragments =>
      _localScene?.removed ?? const [];
  Path? _land;
  List<ForestBoundaryEdge>? _boundaryEdges;
  Path get land => _land ??= () {
    if (BoardMetrics.enabled) {
      BoardMetrics.contourBuilds++;
    }
    final result = Path();
    if (_fragments.isNotEmpty) {
      for (final fragment in _fragments) {
        result.addPath(fragment.land, fragment.origin);
      }
      return result;
    }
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
    if (_fragments.isNotEmpty)
      for (final fragment in _fragments)
        for (final edge in fragment.boundary)
          ForestBoundaryEdge(
            edge.a + fragment.origin,
            edge.b + fragment.origin,
            edge.outward,
          )
    else
      for (final block in blocks)
        for (final edge in block.geometry.boundary)
          if (block.bounds.contains((edge.a + edge.b) / 2)) edge,
  ];
  final List<ForestMark> _marks = [];
  Map<ForestPiece, List<ForestMark>>? _localMarks;
  Iterable<ForestMark> get marks sync* {
    if (_localMarks == null) {
      yield* _marks;
    } else {
      for (final group in _localMarks!.values) {
        yield* group;
      }
    }
  }

  void _commitLocalMarks() {
    final marks = _localMarks;
    if (marks is _OverlayMap<ForestPiece, List<ForestMark>>) {
      _localMarks = marks.applyToBase();
    }
  }

  void _setLocalScene(_LocalScene scene, {ForestGeometry? base}) {
    _localScene = scene;
    _fragments = scene.fragments;
    _land = null;
    _boundaryEdges = null;
    final Map<ForestPiece, List<ForestMark>> groups = base?._localMarks == null
        ? {}
        : _OverlayMap(base!._localMarks!);
    final Set<ForestPiece> changed = {};
    if (scene.cells is _OverlayMap<Cell, ForestLandFragment>) {
      final cells = scene.cells as _OverlayMap<Cell, ForestLandFragment>;
      for (final cell in {...cells.changed.keys, ...cells.removed}) {
        final oldOwner = scene.previous?.owners[cell];
        final newOwner = scene.owners[cell];
        if (oldOwner != null) {
          changed.add(oldOwner);
        }
        if (newOwner != null) {
          changed.add(newOwner);
        }
      }
    } else {
      changed.addAll(scene.owners.values);
    }
    for (final piece in changed) {
      if (scene.previous != null &&
          !identical(scene.owners[piece.cell], piece)) {
        groups.remove(piece);
        continue;
      }
      final marks = <ForestMark>[];
      final art = catalog.artworks[piece.artworkId]!;
      final matrix = _matrix(piece, art.extent);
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
          if (pair.$2 && !_open(piece, art, mark, scene.occupied)) {
            continue;
          }
          marks.add(
            ForestMark(
              catalog.sprites[mark.sprite]!,
              MatrixUtils.transformPoint(matrix, mark.point),
              mark.scale,
              mark.rotation + 90 * piece.turns,
              pair.$2,
              piece,
            ),
          );
        }
      }
      groups[piece] = marks;
    }
    _localMarks = groups;
  }

  static List<ForestBoundaryEdge> _boundary(Path land) {
    if (BoardMetrics.enabled) {
      BoardMetrics.contourBuilds++;
    }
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
    if (BoardMetrics.enabled) {
      BoardMetrics.contourBuilds++;
    }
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

const _localPartRects = [
  Rect.fromLTRB(32, 32, 96, 96),
  Rect.fromLTRB(32, 0, 96, 32),
  Rect.fromLTRB(96, 32, 128, 96),
  Rect.fromLTRB(32, 96, 96, 128),
  Rect.fromLTRB(0, 32, 32, 96),
  Rect.fromLTRB(0, 0, 32, 32),
  Rect.fromLTRB(96, 0, 128, 32),
  Rect.fromLTRB(0, 96, 32, 128),
  Rect.fromLTRB(96, 96, 128, 128),
];

/// A prepared drawing and cached shoreline, with one explicit world origin.
class ForestLandFragment {
  ForestLandFragment(
    this.cell,
    this.origin,
    this.landParts,
    this.shoreGroups,
    this.boundaryGroups,
    this.hiddenCorners,
  );
  final Cell cell;
  final Offset origin;
  final List<ForestLandPart> landParts;
  final List<Path> shoreGroups;
  final List<Iterable<ForestBoundaryEdge>> boundaryGroups;
  final int hiddenCorners;

  Path get land {
    if (BoardMetrics.enabled) {
      BoardMetrics.contourBuilds++;
    }
    final combined = Path();
    for (final part in landParts) {
      combined.addPath(part._clippedLand, Offset.zero);
    }
    return combined;
  }

  Iterable<ForestBoundaryEdge> get boundary sync* {
    yield* boundaryGroups.first;
    for (var corner = 0; corner < 4; corner++) {
      if ((hiddenCorners & (1 << corner)) == 0) {
        yield* boundaryGroups[corner + 1];
      }
    }
  }

  Iterable<Path> get shore sync* {
    yield shoreGroups.first;
    for (var corner = 0; corner < 4; corner++) {
      if ((hiddenCorners & (1 << corner)) == 0) {
        yield shoreGroups[corner + 1];
      }
    }
  }
}

class ForestLandPart {
  const ForestLandPart(this.path, this.clip);
  final Path path;
  final Rect clip;

  // Weak path identity spans fresh fragments; only immutable local inputs share.
  static final _clips = Expando<Map<Rect, Path>>('forest-land-clips');
  Path get _clippedLand {
    final clips = _clips[path] ??= {};
    final cached = clips[clip];
    if (cached != null) {
      if (BoardMetrics.enabled) BoardMetrics.landClipHits++;
      return cached;
    }
    if (BoardMetrics.enabled) BoardMetrics.landClipBuilds++;
    return clips[clip] = Path.combine(
      PathOperation.intersect,
      path,
      Path()..addRect(clip),
    );
  }
}

class _LocalPoint {
  const _LocalPoint(this.position, this.normal, this.water);
  final Offset position, normal;
  final bool water;
}

class _LocalContour {
  const _LocalContour(this.points, this.closed);
  final List<_LocalPoint> points;
  final bool closed;
}

class _LocalVariant {
  const _LocalVariant(
    this.land,
    this.shoreParts,
    this.boundaryParts,
    this.contours,
  );
  final Path land;
  final List<List<Path?>> shoreParts;
  final List<List<List<ForestBoundaryEdge>?>> boundaryParts;
  final List<(List<Offset>, bool)> contours;
}

class _LocalTemplate {
  const _LocalTemplate(this.variants, this.dryCorners);
  final List<_LocalVariant> variants;
  final List<bool> dryCorners;

  Object encode() => [
    dryCorners,
    for (final variant in variants)
      [
        variant.land.fillType.index,
        [
          for (final contour in variant.contours)
            [
              contour.$2,
              for (final point in contour.$1) [point.dx, point.dy],
            ],
        ],
        [
          for (final part in variant.boundaryParts)
            [
              for (final group in part)
                group == null
                    ? null
                    : [
                        for (final edge in group)
                          [
                            edge.a.dx,
                            edge.a.dy,
                            edge.b.dx,
                            edge.b.dy,
                            edge.outward.dx,
                            edge.outward.dy,
                          ],
                      ],
            ],
        ],
      ],
  ];
}

/// The expensive path operations belong to catalog preparation.
class _LocalCatalog {
  _LocalCatalog(this.catalog) : _packaged = false {
    if (BoardMetrics.enabled) BoardMetrics.templateBuilds++;
    for (final art in catalog.artworks.values) {
      final maxTurns =
          art.id.startsWith('straight_') ||
              art.id.startsWith('curve_') ||
              art.id.startsWith('tee_')
          ? 4
          : 1;
      for (var turn = 0; turn < maxTurns; turn++) {
        final piece = ForestPiece(const Cell(0, 0), art.id, turns: turn);
        final matrix = ForestGeometry._matrix(piece, art.extent);
        final land = _prepared(
          catalog,
          piece,
          art.land,
        ).transform(matrix.storage);
        final water = [
          for (final cut in art.waterCuts)
            _prepared(catalog, piece, cut).transform(matrix.storage),
        ];
        final open = <int, Path>{};
        for (final entry in art.openWaterCuts.entries) {
          final side = (_dirs.indexOf(entry.key) + turn) % 4;
          open[side] = _prepared(
            catalog,
            piece,
            entry.value,
          ).transform(matrix.storage);
        }
        for (var y = 0; y < art.extent; y++) {
          for (var x = 0; x < art.extent; x++) {
            final shift = Offset(-128.0 * x, -128.0 * y);
            final cellLand = land.shift(shift);
            final cellWater = [for (final p in water) p.shift(shift)];
            final cellOpen = {
              for (final e in open.entries) e.key: e.value.shift(shift),
            };
            const probes = [
              Offset(26, 26),
              Offset(102, 26),
              Offset(26, 102),
              Offset(102, 102),
            ];
            final dry = [for (final p in probes) cellLand.contains(p)];
            final rect = Path()..addRect(const Rect.fromLTWH(0, 0, 128, 128));
            final base = Path.combine(PathOperation.intersect, cellLand, rect);
            final openMask = open.keys.fold(
              0,
              (mask, side) => mask | (1 << side),
            );
            for (var occupied = 0; occupied < 16; occupied++) {
              if ((occupied & ~openMask) != 0) {
                continue;
              }
              final connectVariants = List<int>.generate(16, (i) => i);
              for (final connected in connectVariants) {
                var shape = base;
                for (var side = 0; side < 4; side++) {
                  final samePiece = switch (side) {
                    0 => y > 0,
                    1 => x + 1 < art.extent,
                    2 => y + 1 < art.extent,
                    _ => x > 0,
                  };
                  if (!samePiece && (connected & (1 << side)) != 0) {
                    shape = Path.combine(
                      PathOperation.union,
                      shape,
                      _connector(side),
                    );
                  }
                }
                for (final cut in cellWater) {
                  shape = Path.combine(PathOperation.difference, shape, cut);
                }
                for (final entry in cellOpen.entries) {
                  if ((occupied & (1 << entry.key)) == 0) {
                    shape = Path.combine(
                      PathOperation.difference,
                      shape,
                      entry.value,
                    );
                  }
                }
                shape = Path.combine(PathOperation.intersect, shape, rect);
                templates[(
                  art.id,
                  turn,
                  x,
                  y,
                  occupied,
                  connected,
                )] = _LocalTemplate(
                  _variants(
                    shape,
                    _contours(shape, cellWater, cellOpen.values),
                    connected,
                  ),
                  dry,
                );
              }
            }
          }
        }
      }
    }
  }
  _LocalCatalog.fromArchive(this.catalog) : _packaged = true;
  final ForestCatalog catalog;
  final bool _packaged;
  final Map<String, ForestTemplateArchive> _archives = {};
  final Map<(String, int, int, int, int, int), _LocalTemplate> templates = {};

  static String key((String, int, int, int, int, int) value) =>
      '${value.$1}|${value.$2}|${value.$3}|${value.$4}|${value.$5}|${value.$6}';

  _LocalTemplate _decode(Object value) {
    final raw = value as List<dynamic>;
    final dry = (raw.first as List<dynamic>).cast<bool>();
    final variants = <_LocalVariant>[];
    for (final item in raw.skip(1)) {
      final data = item as List<dynamic>;
      final path = Path()..fillType = PathFillType.values[data[0] as int];
      for (final shape in data[1] as List<dynamic>) {
        final points = (shape as List<dynamic>).skip(1).map((value) {
          final xy = value as List<dynamic>;
          return Offset((xy[0] as num).toDouble(), (xy[1] as num).toDouble());
        }).toList();
        final closed = shape.first as bool;
        if (points.isNotEmpty) {
          path.moveTo(points.first.dx, points.first.dy);
          for (final point in points.skip(1)) {
            path.lineTo(point.dx, point.dy);
          }
          if (closed) path.close();
        }
      }
      final groups = <List<List<ForestBoundaryEdge>?>>[];
      final shores = <List<Path?>>[];
      for (final rawPart in data[2] as List<dynamic>) {
        final part = <List<ForestBoundaryEdge>?>[];
        final paths = <Path?>[];
        for (final rawGroup in rawPart as List<dynamic>) {
          if (rawGroup == null) {
            part.add(null);
            paths.add(null);
            continue;
          }
          final edges = <ForestBoundaryEdge>[];
          final shore = Path();
          for (final rawEdge in rawGroup as List<dynamic>) {
            final n = (rawEdge as List<dynamic>).cast<num>();
            final a = Offset(n[0].toDouble(), n[1].toDouble());
            final b = Offset(n[2].toDouble(), n[3].toDouble());
            edges.add(
              ForestBoundaryEdge(
                a,
                b,
                Offset(n[4].toDouble(), n[5].toDouble()),
              ),
            );
            shore
              ..moveTo(a.dx, a.dy)
              ..lineTo(b.dx, b.dy);
          }
          part.add(edges);
          paths.add(shore);
        }
        groups.add(part);
        shores.add(paths);
      }
      variants.add(_LocalVariant(path, shores, groups, const []));
    }
    return _LocalTemplate(variants, dry);
  }

  static List<_LocalContour> _contours(
    Path shape,
    List<Path> water,
    Iterable<Path> open,
  ) {
    if (BoardMetrics.enabled) {
      BoardMetrics.contourBuilds++;
    }
    final cuts = [...water, ...open];
    final result = <_LocalContour>[];
    for (final metric in shape.computeMetrics()) {
      final points = <_LocalPoint>[];
      for (var distance = 0.0; distance < metric.length; distance += 3) {
        final tangent = metric.getTangentForOffset(distance)!;
        final vector = tangent.vector;
        var normal = vector.distance == 0
            ? Offset.zero
            : Offset(-vector.dy, vector.dx) / vector.distance;
        final p = tangent.position;
        if (normal != Offset.zero && shape.contains(p + normal)) {
          normal = -normal;
        }
        final isWater = cuts.any(
          (cut) => cut.contains(p + normal * 3) || cut.contains(p - normal * 3),
        );
        points.add(_LocalPoint(p, normal, isWater));
      }
      if (!metric.isClosed) {
        final tangent = metric.getTangentForOffset(metric.length);
        if (tangent != null) {
          points.add(_LocalPoint(tangent.position, Offset.zero, true));
        }
      }
      result.add(_LocalContour(points, metric.isClosed));
    }
    return result;
  }

  static List<_LocalVariant> _variants(
    Path source,
    List<_LocalContour> contours,
    int connected,
  ) {
    final variants = <_LocalVariant>[];
    const cornerRects = [
      Rect.fromLTRB(0, 0, 21, 21),
      Rect.fromLTRB(107, 0, 128, 21),
      Rect.fromLTRB(0, 107, 21, 128),
      Rect.fromLTRB(107, 107, 128, 128),
    ];
    bool shared(ForestBoundaryEdge edge) {
      const epsilon = .001;
      bool near(double a, double b, double value) =>
          (a - value).abs() < epsilon && (b - value).abs() < epsilon;
      return (near(edge.a.dy, edge.b.dy, 0) && (connected & 1) != 0) ||
          (near(edge.a.dx, edge.b.dx, 128) && (connected & 2) != 0) ||
          (near(edge.a.dy, edge.b.dy, 128) && (connected & 4) != 0) ||
          (near(edge.a.dx, edge.b.dx, 0) && (connected & 8) != 0);
    }

    for (var variant = 0; variant < 4; variant++) {
      final path = Path()..fillType = source.fillType;
      final polygons = <(List<Offset>, bool)>[];
      final groups = List.generate(
        9,
        (_) => List<List<ForestBoundaryEdge>?>.filled(5, null),
      );
      final shores = List.generate(9, (_) => List<Path?>.filled(5, null));
      Offset displaced(_LocalPoint sample) {
        final p = sample.position;
        if (sample.water || sample.normal == Offset.zero) {
          return p;
        }
        // Every prepared edge/corner profile meets its neighbour on the same
        // unmodified partition seam, irrespective of its selected variant.
        if ((p.dx - 32).abs() < 4 ||
            (p.dx - 96).abs() < 4 ||
            (p.dy - 32).abs() < 4 ||
            (p.dy - 96).abs() < 4) {
          return p;
        }
        final distances = [p.dy, 128 - p.dx, 128 - p.dy, p.dx];
        var side = 0;
        for (var i = 1; i < 4; i++) {
          if (distances[i] < distances[side]) {
            side = i;
          }
        }
        if (distances[side] <= .1) {
          return p;
        }
        final progress = side == 1 || side == 3 ? p.dy : p.dx;
        final fade = (distances[side] / 8).clamp(0.0, 1.0);
        final wave =
            (1 + variant % 3) *
            math.sin(math.pi * progress / 128) *
            math.sin(2 * math.pi * progress / 128 + variant * math.pi / 2) *
            fade;
        return p + sample.normal * wave;
      }

      for (final contour in contours) {
        if (BoardMetrics.enabled) {
          BoardMetrics.contourBuilds++;
        }
        if (contour.points.isEmpty) {
          continue;
        }
        final points = [for (final p in contour.points) displaced(p)];
        polygons.add((points, contour.closed));
        path.moveTo(points.first.dx, points.first.dy);
        for (final p in points.skip(1)) {
          path.lineTo(p.dx, p.dy);
        }
        if (contour.closed) {
          path.close();
        }
        final count = contour.closed ? points.length : points.length - 1;
        for (var i = 0; i < count; i++) {
          final a = points[i], b = points[(i + 1) % points.length];
          final edge = ForestBoundaryEdge(a, b, contour.points[i].normal);
          if (shared(edge)) {
            continue;
          }
          final middle = (a + b) / 2;
          final corner = cornerRects.indexWhere(
            (rect) => rect.contains(middle),
          );
          var part = _localPartRects.indexWhere(
            (rect) => rect.contains(middle),
          );
          if (part < 0) {
            final inside = Offset(
              middle.dx.clamp(.001, 127.999),
              middle.dy.clamp(.001, 127.999),
            );
            part = _localPartRects.indexWhere((rect) => rect.contains(inside));
          }
          if (part < 0) {
            continue;
          }
          (groups[part][corner + 1] ??= []).add(edge);
          (shores[part][corner + 1] ??= Path())
            ..moveTo(a.dx, a.dy)
            ..lineTo(b.dx, b.dy);
        }
      }
      variants.add(_LocalVariant(path, shores, groups, polygons));
    }
    return variants;
  }

  static Path _connector(int side) {
    final p = Path()
      ..addPolygon(const [
        Offset(78, 36),
        Offset(128, 22),
        Offset(177, 36),
        Offset(177, 93),
        Offset(128, 106),
        Offset(78, 93),
      ], true);
    final m = Matrix4.identity()
      ..translateByDouble(64, 64, 0, 1)
      ..rotateZ((side - 1) * math.pi / 2)
      ..translateByDouble(-64, -64, 0, 1);
    return p.transform(m.storage);
  }

  _LocalTemplate at(ForestPiece piece, Cell cell, int occupied, int connected) {
    final art = catalog.artworks[piece.artworkId]!;
    final turn =
        art.id.startsWith('straight_') ||
            art.id.startsWith('curve_') ||
            art.id.startsWith('tee_')
        ? piece.turns % 4
        : 0;
    final x = cell.column - piece.cell.column;
    final y = cell.row - piece.cell.row;
    final openMask = art.openWaterCuts.keys.fold(
      0,
      (mask, side) => mask | (1 << ((_dirs.indexOf(side) + turn) % 4)),
    );
    final lookup = (art.id, turn, x, y, occupied & openMask, connected);
    if (!_packaged) return templates[lookup]!;
    final archive = _archives.putIfAbsent(
      piece.artworkId,
      () => ForestTemplateArchive(catalog.templateArchives![piece.artworkId]!),
    );
    return templates[lookup] ??= _decode(archive.read(key(lookup)));
  }
}

class _PreviewPieces extends ListBase<ForestPiece> {
  _PreviewPieces(this.base, this.preview);
  final List<ForestPiece> base;
  final ForestPiece preview;
  @override
  int get length => base.length + 1;
  @override
  set length(int value) => throw UnsupportedError('read-only scene');
  @override
  ForestPiece operator [](int index) {
    RangeError.checkValidIndex(index, this);
    return index == base.length ? preview : base[index];
  }

  @override
  void operator []=(int index, ForestPiece value) =>
      throw UnsupportedError('read-only scene');
}

class _OverlayMap<K, V> extends MapBase<K, V> {
  _OverlayMap(this.base);
  final Map<K, V> base;
  final Map<K, V> changed = {};
  final Set<K> removed = {};

  Map<K, V> applyToBase() {
    for (final key in removed) {
      base.remove(key);
    }
    // Keep the overlay's addPath order when changed entries become persistent.
    for (final key in changed.keys) {
      base.remove(key);
    }
    base.addAll(changed);
    return base;
  }

  @override
  V? operator [](Object? key) => removed.contains(key)
      ? null
      : changed.containsKey(key)
      ? changed[key]
      : base[key];
  @override
  void operator []=(K key, V value) {
    removed.remove(key);
    changed[key] = value;
  }

  @override
  void clear() {
    removed.addAll(base.keys);
    changed.clear();
  }

  @override
  Iterable<K> get keys sync* {
    for (final key in base.keys) {
      if (!removed.contains(key) && !changed.containsKey(key)) {
        yield key;
      }
    }
    yield* changed.keys;
  }

  @override
  V? remove(Object? key) {
    final old = this[key];
    changed.remove(key);
    if (base.containsKey(key)) {
      removed.add(key as K);
    }
    return old;
  }
}

class _OverlaySet<E> extends SetBase<E> {
  _OverlaySet(this.base);
  final Set<E> base;
  final Set<E> added = {};
  final Set<E> removed = {};
  Set<E> applyToBase() {
    base.removeAll(removed);
    base.addAll(added);
    return base;
  }

  @override
  bool add(E value) {
    final existed = contains(value);
    removed.remove(value);
    if (!base.contains(value)) {
      added.add(value);
    }
    return !existed;
  }

  @override
  bool contains(Object? element) =>
      !removed.contains(element) &&
      (base.contains(element) || added.contains(element));
  @override
  Iterator<E> get iterator => <E>[
    for (final value in base)
      if (!removed.contains(value)) value,
    ...added,
  ].iterator;
  @override
  int get length => base.length - removed.length + added.length;
  @override
  E? lookup(Object? element) => contains(element)
      ? (added.lookup(element) ?? base.lookup(element))
      : null;
  @override
  bool remove(Object? value) {
    if (!contains(value)) {
      return false;
    }
    if (!added.remove(value)) {
      removed.add(value as E);
    }
    return true;
  }

  @override
  Set<E> toSet() => {...this};
}

class _LocalScene {
  _LocalScene(
    this.owners,
    this.occupied,
    this.cells,
    this.corners,
    this.previous,
  );
  Map<Cell, ForestPiece> owners;
  Set<Cell> occupied;
  Map<Cell, ForestLandFragment> cells;
  Map<Cell, ForestLandFragment> corners;
  _LocalScene? previous;
  List<ForestLandFragment>? _committedAdded;
  List<ForestLandFragment>? _committedRemoved;

  void commit() {
    // Capture the renderer's delta before applying it to the shared indexes.
    // All four overlays contain only the preview footprint and its neighbors.
    _committedAdded = added.toList(growable: false);
    _committedRemoved = removed.toList(growable: false);
    owners = (owners as _OverlayMap<Cell, ForestPiece>).applyToBase();
    occupied = (occupied as _OverlaySet<Cell>).applyToBase();
    cells = (cells as _OverlayMap<Cell, ForestLandFragment>).applyToBase();
    corners = (corners as _OverlayMap<Cell, ForestLandFragment>).applyToBase();
    // A previous scene is retained only as the renderer's base identity.
    previous?.previous = null;
  }

  int get overlayDepth {
    var depth = 0;
    var current = cells;
    while (current is _OverlayMap<Cell, ForestLandFragment>) {
      depth++;
      current = current.base;
    }
    return depth;
  }

  int get retainedDepth {
    var depth = 0;
    _LocalScene? current = this;
    while (current != null) {
      depth++;
      current = current.previous;
    }
    return depth;
  }

  Iterable<ForestLandFragment> get fragments sync* {
    yield* cells.values;
    yield* corners.values;
  }

  Iterable<ForestLandFragment> get added sync* {
    if (_committedAdded case final added?) {
      yield* added;
      return;
    }
    for (final map in [cells, corners]) {
      if (map is _OverlayMap<Cell, ForestLandFragment>) {
        yield* map.changed.values;
      } else {
        yield* map.values;
      }
    }
  }

  Iterable<ForestLandFragment> get removed sync* {
    if (_committedRemoved case final removed?) {
      yield* removed;
      return;
    }
    for (final map in [cells, corners]) {
      if (map is _OverlayMap<Cell, ForestLandFragment>) {
        for (final key in {...map.changed.keys, ...map.removed}) {
          final old = map.base[key];
          if (old != null) {
            yield old;
          }
        }
      }
    }
  }
}

class _LocalComposer {
  _LocalComposer(this.library);
  final _LocalCatalog library;
  static const _cornerBounds = Rect.fromLTWH(-21, -21, 42, 42);
  static final _cornerPath = Path()
    ..addRRect(
      RRect.fromRectAndRadius(_cornerBounds, WaterVisual.forestDryCorner),
    );

  bool _touches(ForestPiece? piece, Cell cell, int side) {
    if (piece == null || !piece.artworkId.startsWith('holdsteg_')) {
      return true;
    }
    final extent = library.catalog.artworks[piece.artworkId]!.extent;
    final x = cell.column - piece.cell.column;
    final y = cell.row - piece.cell.row;
    return switch (side) {
      0 => x == 0 && y == 0,
      1 => false,
      2 => x == extent - 1 && y == extent - 1,
      _ => x == 0 && y == extent - 1,
    };
  }

  (int, int) _masks(
    Cell cell,
    Map<Cell, ForestPiece> owners,
    Set<Cell> occupied,
  ) {
    final own = owners[cell];
    var occupancy = 0, connection = 0;
    for (var side = 0; side < 4; side++) {
      final next = _add(cell, _delta[side]);
      if (!occupied.contains(next)) {
        continue;
      }
      occupancy |= 1 << side;
      final neighbor = owners[next];
      if (identical(own, neighbor) ||
          (_touches(own, cell, side) &&
              _touches(neighbor, next, (side + 2) % 4))) {
        connection |= 1 << side;
      }
    }
    return (occupancy, connection);
  }

  bool _dry(Cell cell, int corner, Map<Cell, ForestPiece> owners) {
    final piece = owners[cell];
    if (piece == null) {
      return false;
    }
    return library.at(piece, cell, 0, 0).dryCorners[corner];
  }

  bool _corner(Cell cell, Map<Cell, ForestPiece> owners) =>
      _dry(cell, 3, owners) &&
      _dry(_add(cell, const Cell(1, 0)), 2, owners) &&
      _dry(_add(cell, const Cell(0, 1)), 1, owners) &&
      _dry(_add(cell, const Cell(1, 1)), 0, owners);

  Rect _cornerRect(Cell cell) => Rect.fromCenter(
    center: Offset((cell.column + 1) * 128.0, (cell.row + 1) * 128.0),
    width: 42,
    height: 42,
  );

  ForestLandFragment _cell(
    Cell cell,
    ForestPiece piece,
    Map<Cell, ForestPiece> owners,
    Set<Cell> occupied,
    Map<Cell, ForestLandFragment> corners,
  ) {
    final (occupancy, connection) = _masks(cell, owners, occupied);
    final template = library.at(piece, cell, occupancy, connection);
    final offset = Offset(cell.column * 128.0, cell.row * 128.0);
    var hiddenCorners = 0;
    for (final pair in [
      (const Cell(-1, -1), 0),
      (const Cell(0, -1), 1),
      (const Cell(-1, 0), 2),
      (const Cell(0, 0), 3),
    ]) {
      if (corners.containsKey(_add(cell, pair.$1))) {
        hiddenCorners |= 1 << pair.$2;
      }
    }
    int pieceKey(ForestPiece? value) =>
        value == null ? 0 : value.seed ^ (value.artVersion * 2654435761);
    int edgeVariant(int side) {
      final other = owners[_add(cell, _delta[side])];
      final a = pieceKey(piece), b = pieceKey(other);
      final low = math.min(a, b), high = math.max(a, b);
      final vertical = side == 1 || side == 3;
      final edgeX = cell.column + (side == 1 ? 1 : 0);
      final edgeY = cell.row + (side == 2 ? 1 : 0);
      return ((edgeX * 73856093) ^
              (edgeY * 19349663) ^
              (vertical ? 83492791 : 0) ^
              (low * 31) ^
              (high * 131)) &
          3;
    }

    int cornerVariant(int dx, int dy) {
      final x = cell.column + dx, y = cell.row + dy;
      var key = (x * 73856093) ^ (y * 19349663);
      for (final offset in [
        const Cell(-1, -1),
        const Cell(0, -1),
        const Cell(-1, 0),
        const Cell(0, 0),
      ]) {
        final owner = owners[Cell(x + offset.column, y + offset.row)];
        key ^= pieceKey(owner) * 131;
      }
      return key & 3;
    }

    final choices = [
      (pieceKey(piece) ^ (cell.column * 31) ^ (cell.row * 131)) & 3,
      for (var side = 0; side < 4; side++) edgeVariant(side),
      cornerVariant(0, 0),
      cornerVariant(1, 0),
      cornerVariant(0, 1),
      cornerVariant(1, 1),
    ];
    final landParts = <ForestLandPart>[];
    final shores = List.generate(5, (_) => Path());
    final edgeParts = List.generate(5, (_) => <Iterable<ForestBoundaryEdge>>[]);
    for (var part = 0; part < choices.length; part++) {
      final variant = template.variants[choices[part]];
      landParts.add(ForestLandPart(variant.land, _localPartRects[part]));
      for (var group = 0; group < 5; group++) {
        final shore = variant.shoreParts[part][group];
        final edges = variant.boundaryParts[part][group];
        if (shore != null) {
          shores[group].addPath(shore, Offset.zero);
        }
        if (edges != null) {
          edgeParts[group].add(edges);
        }
      }
    }
    final boundaries = [
      for (final parts in edgeParts) parts.expand((part) => part),
    ];
    return ForestLandFragment(
      cell,
      offset,
      landParts,
      shores,
      boundaries,
      hiddenCorners,
    );
  }

  _LocalScene compose(
    List<ForestPiece> pieces,
    Set<Cell> occupied, {
    _LocalScene? previous,
    Set<Cell>? affected,
    ForestPiece? overlay,
  }) {
    final Map<Cell, ForestPiece> owners = previous == null
        ? <Cell, ForestPiece>{}
        : _OverlayMap(previous.owners);
    final newPieces = overlay == null ? pieces : [overlay];
    if (previous != null && overlay == null) {
      for (final cell in affected!) {
        owners.remove(cell);
      }
    }
    for (final piece in newPieces) {
      final extent = library.catalog.artworks[piece.artworkId]!.extent;
      for (var y = 0; y < extent; y++) {
        for (var x = 0; x < extent; x++) {
          final cell = Cell(piece.cell.column + x, piece.cell.row + y);
          if (previous == null || overlay != null || affected!.contains(cell)) {
            owners[cell] = piece;
          }
        }
      }
    }
    final Set<Cell> allOccupied;
    if (previous == null) {
      allOccupied = {...occupied, ...owners.keys};
    } else {
      final result = _OverlaySet(previous.occupied);
      if (overlay != null) {
        result.addAll((owners as _OverlayMap<Cell, ForestPiece>).changed.keys);
      } else {
        for (final cell in affected!) {
          if (occupied.contains(cell) || owners.containsKey(cell)) {
            result.add(cell);
          } else {
            result.remove(cell);
          }
        }
      }
      allOccupied = result;
    }
    final Map<Cell, ForestLandFragment> cells = previous == null
        ? {}
        : _OverlayMap(previous.cells);
    final Map<Cell, ForestLandFragment> corners = previous == null
        ? {}
        : _OverlayMap(previous.corners);
    final dirty = affected ?? owners.keys.toSet();
    final dirtyCorners = <Cell>{
      for (final cell in dirty)
        for (final dx in [-1, 0])
          for (final dy in [-1, 0]) Cell(cell.column + dx, cell.row + dy),
    };
    for (final corner in dirtyCorners) {
      if (_corner(corner, owners)) {
        final rect = _cornerRect(corner);
        corners[corner] = ForestLandFragment(
          corner,
          rect.center,
          [ForestLandPart(_cornerPath, _cornerBounds)],
          List.generate(5, (_) => Path()),
          const [[], [], [], [], []],
          0,
        );
      } else {
        corners.remove(corner);
      }
    }
    final dirtyCells = <Cell>{
      ...dirty,
      for (final corner in dirtyCorners)
        for (final dx in [0, 1])
          for (final dy in [0, 1]) Cell(corner.column + dx, corner.row + dy),
    };
    for (final cell in dirtyCells) {
      final piece = owners[cell];
      if (piece == null) {
        cells.remove(cell);
      } else {
        cells[cell] = _cell(cell, piece, owners, allOccupied, corners);
      }
    }
    return _LocalScene(owners, allOccupied, cells, corners, previous);
  }
}
