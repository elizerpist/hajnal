import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/water_visual.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';
import 'board_projection.dart';
import 'board_camera.dart';
import 'board_metrics.dart';

/// Retains viewport geometry until the actual camera values change.
class BoardFrameGeometryCache {
  BoardCamera? _camera;
  Path? _path;
  List<Cell>? _cells;
  BoardCamera? _targetCamera;
  Set<Cell>? _targetCells;
  List<ProjectedTarget>? _projectedTargets;
}

/// One immutable rendering snapshot, derived from one controller state.
class BoardFrame {
  BoardFrame._({
    required this.state,
    required this.camera,
    required this.placedSelection,
    required this.stationAccess,
    required this.previewVariantId,
    required this.previewSeed,
    required this.visibleCells,
    required this.origin,
    required this.selected,
    required this.selection,
    required this.turns,
    required this.projection,
    required this.targets,
    required this.visibleTargets,
    required this.stationClearance,
    required Path visibleWorldPath,
  }) : _visibleWorldPath = visibleWorldPath;

  factory BoardFrame.capture(
    WaterController controller,
    double side, {
    BoardCamera? camera,
    BoardFrameGeometryCache? geometryCache,
  }) {
    final trace = controller.diagnostics;
    final started = trace?.measuring == true ? trace!.now : null;
    final operation = trace?.activeMeasurement;
    if (started != null && operation != null) {
      trace!.event(
        'board',
        'frame_begin',
        op: operation,
        data: {
          'worldRevision': controller.state!.revision,
          'cameraRevision': controller.cameraChanges.value,
          'editRevision': controller.diagnosticState()['editRevision'],
        },
      );
    }
    final clipsBefore = BoardMetrics.polygonClips;
    if (BoardMetrics.enabled) BoardMetrics.snapshots++;
    final state = controller.state!;
    final origin = controller.origin;
    final selected = controller.selected;
    final selection = controller.target;
    final turns = controller.turns;
    final projection = state.perspective
        ? BoardProjection.perspective()
        : BoardProjection.flat();
    final targets = Map<Cell, List<int>>.unmodifiable(
      controller.geometricTargets.map(
        (key, value) => MapEntry(key, List<int>.unmodifiable(value)),
      ),
    );
    camera ??= BoardCamera(
      viewport: Offset.zero & Size.square(side),
      calibrationSide: side,
      worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
      viewportFocus: projection.project(const Offset(.5, .5)) * side,
      projection: projection,
      zoom: controller.zoom,
    );
    final cached =
        geometryCache?._camera == camera && geometryCache?._path != null;
    final visibilityStarted = started == null ? null : trace!.now;
    late final Path worldPath;
    late final List<Cell> visibleCells;
    if (cached) {
      worldPath = geometryCache!._path!;
      visibleCells = geometryCache._cells!;
    } else {
      final worldPolygon = camera.clippedWorldPolygon(camera.worldBounds);
      worldPath = Path();
      if (worldPolygon.length >= 3) worldPath.addPolygon(worldPolygon, true);
      final bounds = worldPath.getBounds();
      visibleCells = <Cell>[];
      for (
        var y = bounds.top.floor().clamp(0, waterBoardSize);
        y < bounds.bottom.ceil().clamp(0, waterBoardSize);
        y++
      ) {
        for (
          var x = bounds.left.floor().clamp(0, waterBoardSize);
          x < bounds.right.ceil().clamp(0, waterBoardSize);
          x++
        ) {
          final cell = Cell(x, y);
          final corners = [
            Offset(x.toDouble(), y.toDouble()),
            Offset(x + 1.0, y.toDouble()),
            Offset(x + 1.0, y + 1.0),
            Offset(x.toDouble(), y + 1.0),
          ];
          if (corners.every(worldPath.contains) ||
              !camera.clippedCellPath(cell).getBounds().isEmpty) {
            visibleCells.add(cell);
          }
        }
      }
      if (geometryCache != null) {
        geometryCache._camera = camera;
        geometryCache._path = worldPath;
        geometryCache._cells = List.unmodifiable(visibleCells);
      }
    }
    final visibilityUs = visibilityStarted == null
        ? null
        : trace!.now - visibilityStarted;
    final preview = controller.previewChoice;
    final targetCells = targets.keys.toSet();
    final targetCacheHit =
        geometryCache?._targetCamera == camera &&
        setEquals(geometryCache?._targetCells, targetCells) &&
        geometryCache?._projectedTargets != null;
    late final List<ProjectedTarget> visible;
    if (targetCacheHit) {
      visible = geometryCache!._projectedTargets!;
    } else {
      visible = <ProjectedTarget>[];
      for (final cell in targets.keys) {
        if (!visibleCells.contains(cell)) continue;
        final worldClip = camera.clippedWorldPolygon(
          Rect.fromLTWH(cell.column.toDouble(), cell.row.toDouble(), 1, 1),
        );
        final clippedPath = Path()..addPolygon(worldClip, true);
        final polygon = worldClip.map(camera.project).toList(growable: false);
        final worldCenter = Offset(cell.column + .5, cell.row + .5);
        final center = camera.project(worldCenter);
        final outline = Path.combine(
          PathOperation.intersect,
          Path()..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(cell.column.toDouble(), cell.row.toDouble(), 1, 1),
              WaterVisual.targetCornerInWorld(camera.calibrationSide / 7),
            ),
          ),
          clippedPath,
        ).transform(camera.matrix.storage);
        visible.add(
          ProjectedTarget(
            cell,
            polygon,
            center,
            outline,
            markerVisible: clippedPath.contains(worldCenter),
          ),
        );
      }
      if (geometryCache != null) {
        geometryCache._targetCamera = camera;
        geometryCache._targetCells = Set.unmodifiable(targetCells);
        geometryCache._projectedTargets = List.unmodifiable(visible);
      }
    }
    final result = BoardFrame._(
      state: state,
      camera: camera,
      placedSelection: controller.placedSelection,
      stationAccess: Map.unmodifiable({
        for (final key in state.stations.keys)
          key: controller.canOpenStation(key),
      }),
      previewVariantId: preview?.variantId,
      previewSeed: preview?.seed ?? 0,
      visibleCells: List.unmodifiable(visibleCells),
      origin: origin,
      selected: selected,
      selection: selection,
      turns: turns,
      projection: camera.projection,
      targets: targets,
      visibleTargets: List.unmodifiable(visible),
      stationClearance: Set.unmodifiable(controller.stationClearance),
      visibleWorldPath: worldPath,
    );
    if (started != null) {
      trace!.event(
        'board',
        'frame_capture',
        op: operation,
        data: {
          'duration_us': trace.now - started,
          'visibility_us': visibilityUs,
          'visibility_hit': cached,
          'target_hit': targetCacheHit,
          'worldRevision': state.revision,
          'cameraRevision': controller.cameraChanges.value,
          'editRevision': controller.diagnosticState()['editRevision'],
          'visibleCells': visibleCells.length,
          'visibleTargets': visible.length,
          'totalTargets': targets.length,
          'totalRoads': state.tiles.length,
          'visibleRoads': state.tiles
              .where((t) => visibleCells.contains(Cell(t.column, t.row)))
              .length,
          'stationCount': state.stations.length,
          'snapshots': 1,
          'polygonClips': BoardMetrics.polygonClips - clipsBefore,
          'counters': {
            'snapshots': BoardMetrics.snapshots,
            'polygonClips': BoardMetrics.polygonClips,
            'cardFallbacks': BoardMetrics.cardFallbacks,
            'worldBuilds': BoardMetrics.worldBuilds,
            'localBuilds': BoardMetrics.localBuilds,
            'contourBuilds': BoardMetrics.contourBuilds,
            'imagePreparations': BoardMetrics.imagePreparations,
          },
          'frameAssociation': 'unknown',
        },
      );
    }
    return result;
  }

  final Path _visibleWorldPath;

  /// Actual viewport footprint in world cells; HUD is painted above this map.
  Path get visibleWorldPath => Path.from(_visibleWorldPath);

  /// Keep rectangular accessibility targets clear of the HUD, like pointer hits.
  Rect accessibleBounds(Rect bounds) {
    var free = <Rect>[bounds.intersect(camera.viewport)];
    for (final hud in camera.occlusions) {
      free = [
        for (final rect in free)
          if (!rect.overlaps(hud))
            rect
          else ...[
            Rect.fromLTRB(
              rect.left,
              rect.top,
              rect.right,
              hud.top.clamp(rect.top, rect.bottom),
            ),
            Rect.fromLTRB(
              rect.left,
              hud.bottom.clamp(rect.top, rect.bottom),
              rect.right,
              rect.bottom,
            ),
            Rect.fromLTRB(
              rect.left,
              hud.top.clamp(rect.top, rect.bottom),
              hud.left.clamp(rect.left, rect.right),
              hud.bottom.clamp(rect.top, rect.bottom),
            ),
            Rect.fromLTRB(
              hud.right.clamp(rect.left, rect.right),
              hud.top.clamp(rect.top, rect.bottom),
              rect.right,
              hud.bottom.clamp(rect.top, rect.bottom),
            ),
          ],
      ].where((rect) => !rect.isEmpty).toList();
    }
    if (free.isEmpty) return Rect.zero;
    return free.reduce(
      (a, b) => a.width * a.height >= b.width * b.height ? a : b,
    );
  }

  final BoardCamera camera;
  final PlacedSelection? placedSelection;
  final Map<String, bool> stationAccess;
  final String? previewVariantId;
  final int previewSeed;
  final List<Cell> visibleCells;
  final WaterState state;
  final Cell origin;
  final TileType selected;
  final Cell? selection;
  final int turns;
  final BoardProjection projection;
  final Map<Cell, List<int>> targets;
  final List<ProjectedTarget> visibleTargets;
  final Set<Cell> stationClearance;
}

class ProjectedTarget {
  ProjectedTarget(
    this.cell,
    this.polygon,
    this.center,
    this.outline, {
    this.markerVisible = true,
  });
  final bool markerVisible;
  final Cell cell;
  final List<Offset> polygon;
  final Offset center;
  final Path outline;
  late final Path dashedOutline = _dashPath(outline);
}

Path _dashPath(Path source) {
  final dashed = Path();
  for (final metric in source.computeMetrics()) {
    for (double d = 0; d < metric.length; d += 8) {
      dashed.addPath(
        metric.extractPath(d, (d + 5).clamp(0, metric.length)),
        Offset.zero,
      );
    }
  }
  return dashed;
}

class TargetOutlinePainter extends CustomPainter {
  TargetOutlinePainter(this.path, this.color, {this.preDashed = false});
  final Path path;
  final Color color;
  final bool preDashed;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawPath(preDashed ? path : _dashPath(path), paint);
  }

  @override
  bool shouldRepaint(TargetOutlinePainter oldDelegate) =>
      oldDelegate.path != path ||
      oldDelegate.color != color ||
      oldDelegate.preDashed != preDashed;
}
