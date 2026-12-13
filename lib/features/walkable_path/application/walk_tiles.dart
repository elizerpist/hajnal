import 'dart:math' as math;
import 'dart:ui' show Rect;
import '../../../core/raster_asset_cache.dart';
import 'walk_catalog.dart';
import 'walk_camera_view.dart';
import 'walk_view_data.dart';

const walkPrefetchMargin = 64.0;

/// Excludes finer coverage from coarser images, including transparent planes.
/// Source gutters remain available for filtering; destination patches never overlap.
WalkTileSnapshot composeWalkTiles(
  WalkMapDefinition map,
  Rect visible,
  RasterAssetCache cache, {
  double desiredDensity = 16,
}) {
  final view = visible.intersect(Rect.fromLTWH(0, 0, map.width, map.height));
  if (view.isEmpty) return const WalkTileSnapshot({}, {}, true, 16);
  final layers = <String, List<WalkRasterDraw>>{};
  final keys = <String>{};
  var complete = true, minDensity = double.infinity;
  for (final layer in map.layers) {
    var uncovered = <Rect>[view];
    final draws = <WalkRasterDraw>[];
    final preferred = [
      ...layer.levels.where((l) => l.density >= desiredDensity),
      ...layer.levels.reversed.where((l) => l.density < desiredDensity),
    ];
    for (final level in preferred) {
      for (final tile in level.tilesIn(view)) {
        if (!tile.destination.overlaps(view)) continue;
        final image = tile.asset == null ? null : cache[tile.key];
        if (!tile.empty && image == null) continue;
        final next = <Rect>[];
        for (final area in uncovered) {
          final covered = area.intersect(tile.destination);
          if (covered.isEmpty) {
            next.add(area);
            continue;
          }
          minDensity = math.min(minDensity, tile.density);
          if (image != null) {
            final ratioX = tile.source.width / tile.destination.width;
            final ratioY = tile.source.height / tile.destination.height;
            draws.add(
              WalkRasterDraw(
                tile.key,
                image,
                Rect.fromLTWH(
                  tile.source.left +
                      (covered.left - tile.destination.left) * ratioX,
                  tile.source.top +
                      (covered.top - tile.destination.top) * ratioY,
                  covered.width * ratioX,
                  covered.height * ratioY,
                ),
                covered,
              ),
            );
            keys.add(tile.key);
          }
          if (area.top < covered.top) {
            next.add(
              Rect.fromLTRB(area.left, area.top, area.right, covered.top),
            );
          }
          if (covered.bottom < area.bottom) {
            next.add(
              Rect.fromLTRB(area.left, covered.bottom, area.right, area.bottom),
            );
          }
          if (area.left < covered.left) {
            next.add(
              Rect.fromLTRB(
                area.left,
                covered.top,
                covered.left,
                covered.bottom,
              ),
            );
          }
          if (covered.right < area.right) {
            next.add(
              Rect.fromLTRB(
                covered.right,
                covered.top,
                area.right,
                covered.bottom,
              ),
            );
          }
        }
        uncovered = next;
        if (uncovered.isEmpty) break;
      }
      if (uncovered.isEmpty) break;
    }
    if (uncovered.isNotEmpty) complete = false;
    layers[layer.id] = List.unmodifiable(draws);
  }
  return WalkTileSnapshot(
    Map.unmodifiable(layers),
    Set.unmodifiable(keys),
    complete,
    minDensity.isFinite ? minDensity : 0,
  );
}

/// Predicts only decode priority; the framework camera remains the sole owner.
WalkPoint walkPrefetchFocus(WalkCameraView previous, WalkCameraView current) {
  final view = current.visible, scaleDelta = current.scale - previous.scale;
  if (scaleDelta.abs() > 1e-8) {
    return (
      x: ((previous.x - current.x) / scaleDelta).clamp(view.left, view.right),
      y: ((previous.y - current.y) / scaleDelta).clamp(view.top, view.bottom),
    );
  }
  final dx = view.center.dx - previous.visible.center.dx,
      dy = view.center.dy - previous.visible.center.dy;
  final distance = math.sqrt(dx * dx + dy * dy);
  final lead = distance == 0
      ? 0.0
      : walkPrefetchMargin / current.scale / distance;
  return (x: view.center.dx + dx * lead, y: view.center.dy + dy * lead);
}

List<WalkTile> prioritizeWalkTiles(Iterable<WalkTile> tiles, WalkPoint focus) {
  double distance(WalkTile tile) {
    final center = tile.destination.center;
    final dx = center.dx - focus.x, dy = center.dy - focus.y;
    return dx * dx + dy * dy;
  }

  return tiles.toList()..sort((a, b) {
    final order = distance(a).compareTo(distance(b));
    return order == 0 ? a.key.compareTo(b.key) : order;
  });
}
