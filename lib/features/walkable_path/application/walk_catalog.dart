import 'dart:ui' show Rect;
import '../domain/walk_json.dart';

/// Validated offline manifest. Empty cells are explicit; omissions are errors.
class WalkCatalog {
  WalkCatalog._(this.revision, this.graph, this.panda, this.maps, this.tiles);
  factory WalkCatalog.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unknown walk catalog');
    }
    final revision = text(json['revision']);
    final maps = <WalkMapDefinition>[];
    final tiles = <String, WalkTile>{};
    for (final raw in json['maps'] as List) {
      final map = WalkMapDefinition.fromJson(
        raw as Map<String, dynamic>,
        revision,
      );
      if (maps.any((m) => m.id == map.id)) {
        throw const FormatException('Duplicate map');
      }
      maps.add(map);
      for (final layer in map.layers) {
        for (final level in layer.levels) {
          for (final tile in level.tiles) {
            tiles[tile.key] = tile;
          }
        }
      }
    }
    if (maps.map((m) => m.id).join(',') != 'alkony36,alkony37') {
      throw const FormatException('Expected Klasszikus and Hegyvidék');
    }
    return WalkCatalog._(
      revision,
      text(json['graph']),
      WalkPandaDefinition.fromJson(json['panda'] as Map<String, dynamic>),
      List.unmodifiable(maps),
      Map.unmodifiable(tiles),
    );
  }
  final String revision, graph;
  final WalkPandaDefinition panda;
  final List<WalkMapDefinition> maps;
  final Map<String, WalkTile> tiles;
  WalkMapDefinition map(String id) => maps.firstWhere((m) => m.id == id);
}

class WalkMapDefinition {
  WalkMapDefinition._(
    this.id,
    this.name,
    this.preview,
    this.geometry,
    this.roads,
    this.width,
    this.height,
    this.layers,
    this.previewBytes,
  );
  factory WalkMapDefinition.fromJson(
    Map<String, dynamic> json,
    String revision,
  ) {
    final id = text(json['id']);
    final layers = <WalkTileLayer>[];
    for (final raw in json['layers'] as List) {
      final layer = raw as Map<String, dynamic>;
      final layerId = text(layer['id']);
      final position = text(layer['position']);
      if (!['base', 'decoration', 'foreground'].contains(position) ||
          layers.any((l) => l.id == layerId)) {
        throw const FormatException('Invalid map layer');
      }
      final levels = <WalkTileLevel>[];
      for (final rawLevel in layer['levels'] as List) {
        final level = rawLevel as Map<String, dynamic>;
        final density = positive(level['density']);
        final columns = walkPositiveInt(level['columns']),
            rows = walkPositiveInt(level['rows']);
        final cells = <String>{};
        final indexed = <int, WalkTile>{};
        for (final rawTile in level['tiles'] as List) {
          final tile = rawTile as Map<String, dynamic>;
          final row = tile['row'] as int, column = tile['column'] as int;
          if (row < 0 ||
              row >= rows ||
              column < 0 ||
              column >= columns ||
              !cells.add('$row/$column')) {
            throw const FormatException('Invalid or duplicate tile cell');
          }
          final empty = tile['empty'] == true;
          if (!empty &&
              (!RegExp(r'^[0-9a-f]{64}$').hasMatch(text(tile['sha256'])) ||
                  walkPositiveInt(tile['pixelWidth']) <= 0 ||
                  walkPositiveInt(tile['pixelHeight']) <= 0)) {
            throw const FormatException('Invalid tile image');
          }
          indexed[row * columns + column] = WalkTile(
            '$revision/$id/$layerId/$density/$row/$column',
            empty ? null : text(tile['asset']),
            density,
            rect(tile['dest']),
            empty ? Rect.zero : rect(tile['source']),
            empty,
            empty
                ? 0
                : walkPositiveInt(tile['pixelWidth']) *
                      walkPositiveInt(tile['pixelHeight']) *
                      4,
          );
        }
        if (cells.length != rows * columns) {
          throw FormatException('Missing tile data: $id/$layerId/$density');
        }
        levels.add(
          WalkTileLevel(
            density,
            columns,
            rows,
            List.unmodifiable([
              for (var index = 0; index < rows * columns; index++)
                indexed[index]!,
            ]),
          ),
        );
      }
      if (levels.map((l) => l.density).join(',') != '1.0,2.0,4.0,8.0,16.0') {
        throw const FormatException('Missing LOD level');
      }
      layers.add(WalkTileLayer(layerId, position, List.unmodifiable(levels)));
    }
    if (!layers.any((l) => l.position == 'base')) {
      throw const FormatException('Missing base layer');
    }
    return WalkMapDefinition._(
      id,
      text(json['name']),
      text(json['preview']),
      text(json['geometry']),
      text(json['roads']),
      positive(json['width']),
      positive(json['height']),
      List.unmodifiable(layers),
      walkPositiveInt(json['previewPixelWidth'] ?? 160) *
          walkPositiveInt(json['previewPixelHeight'] ?? 160) *
          4,
    );
  }
  final String id, name, preview, geometry, roads;
  final double width, height;
  final List<WalkTileLayer> layers;
  final int previewBytes;
  late final Set<String> baselineKeys = Set.unmodifiable({
    for (final layer in layers)
      for (final tile in layer.levels.first.tiles)
        if (tile.asset != null) tile.key,
  });
}

class WalkTileLayer {
  const WalkTileLayer(this.id, this.position, this.levels);
  final String id, position;
  final List<WalkTileLevel> levels;
}

class WalkTileLevel {
  const WalkTileLevel(this.density, this.columns, this.rows, this.tiles);
  final double density;
  final int columns, rows;
  final List<WalkTile> tiles;
  Iterable<WalkTile> tilesIn(Rect visible) sync* {
    if (visible.isEmpty || tiles.isEmpty) return;
    final w = tiles.first.destination.width, h = tiles.first.destination.height;
    final left = (visible.left / w).floor().clamp(0, columns - 1),
        right = (visible.right / w).floor().clamp(0, columns - 1);
    final top = (visible.top / h).floor().clamp(0, rows - 1),
        bottom = (visible.bottom / h).floor().clamp(0, rows - 1);
    for (var row = top; row <= bottom; row++) {
      for (var column = left; column <= right; column++) {
        final tile = tiles[row * columns + column];
        if (tile.destination.overlaps(visible)) yield tile;
      }
    }
  }
}

class WalkTile {
  const WalkTile(
    this.key,
    this.asset,
    this.density,
    this.destination,
    this.source,
    this.empty,
    this.decodedBytes,
  );
  final String key;
  final String? asset;
  final double density;
  final Rect destination, source;
  final bool empty;
  final int decodedBytes;
}

String text(Object? value) => walkText(value);

double positive(Object? value) {
  if (value is! num || !value.isFinite || value <= 0) {
    throw const FormatException('Expected positive manifest number');
  }
  return value.toDouble();
}

Rect rect(Object? value) {
  if (value is! List ||
      value.length != 4 ||
      value.any((n) => n is! num || !n.isFinite) ||
      (value[2] as num) <= 0 ||
      (value[3] as num) <= 0) {
    throw const FormatException('Invalid manifest rectangle');
  }
  return Rect.fromLTWH(
    (value[0] as num).toDouble(),
    (value[1] as num).toDouble(),
    (value[2] as num).toDouble(),
    (value[3] as num).toDouble(),
  );
}

class WalkPandaDefinition {
  const WalkPandaDefinition(
    this.asset,
    this.width,
    this.height,
    this.footX,
    this.footY,
    this.decodedBytes,
  );
  factory WalkPandaDefinition.fromJson(Map<String, dynamic> json) {
    final foot = json['foot'];
    if (foot is! List || foot.length != 2) {
      throw const FormatException('Invalid panda foot');
    }
    return WalkPandaDefinition(
      text(json['asset']),
      positive(json['width']),
      positive(json['height']),
      positive(foot[0]),
      positive(foot[1]),
      walkPositiveInt(json['pixelWidth'] ?? 512) *
          walkPositiveInt(json['pixelHeight'] ?? 512) *
          4,
    );
  }
  final String asset;
  final double width, height, footX, footY;
  final int decodedBytes;
}
