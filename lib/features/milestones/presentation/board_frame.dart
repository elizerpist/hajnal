import 'package:flutter/material.dart';

import '../../../core/theme/water_visual.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';
import 'board_projection.dart';

/// One immutable rendering snapshot, derived from one controller state.
class BoardFrame {
  BoardFrame._({
    required this.state,
    required this.origin,
    required this.selected,
    required this.selection,
    required this.turns,
    required this.projection,
    required this.targets,
    required this.visibleTargets,
    required this.stationClearance,
  });

  factory BoardFrame.capture(WaterController controller, double side) {
    final state = controller.state!;
    final origin = controller.origin;
    final selected = controller.selected;
    final selection = controller.target;
    final turns = controller.turns;
    final projection = state.perspective
        ? BoardProjection.perspective()
        : BoardProjection.flat();
    final targets = Map<Cell, List<int>>.unmodifiable(
      controller.targets.map(
        (key, value) => MapEntry(key, List<int>.unmodifiable(value)),
      ),
    );
    final matrix = Matrix4.diagonal3Values(side, side, 1)
      ..multiply(projection.matrix)
      ..scaleByDouble(1 / side, 1 / side, 1, 1);
    final unit = side / 7;
    final visible = <ProjectedTarget>[];
    for (final cell in targets.keys) {
      final x = cell.column - origin.column;
      final y = cell.row - origin.row;
      if (x < 0 || x >= 7 || y < 0 || y >= 7) continue;
      final polygon = projection
          .cellPolygon(x, y)
          .map((p) => p * side)
          .toList(growable: false);
      final center =
          projection.project(Offset((x + .5) / 7, (y + .5) / 7)) * side;
      final outline =
          (Path()..addRRect(
                RRect.fromRectAndRadius(
                  Rect.fromLTWH(x * unit, y * unit, unit, unit),
                  WaterVisual.targetCorner,
                ),
              ))
              .transform(matrix.storage);
      visible.add(ProjectedTarget(cell, polygon, center, outline));
    }
    return BoardFrame._(
      state: state,
      origin: origin,
      selected: selected,
      selection: selection,
      turns: turns,
      projection: projection,
      targets: targets,
      visibleTargets: List.unmodifiable(visible),
      stationClearance: Set.unmodifiable(controller.stationClearance),
    );
  }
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
  ProjectedTarget(this.cell, this.polygon, this.center, this.outline);
  final Cell cell;
  final List<Offset> polygon;
  final Offset center;
  final Path outline;
}

class TargetOutlinePainter extends CustomPainter {
  TargetOutlinePainter(this.path, this.color);
  final Path path;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 8) {
        canvas.drawPath(
          metric.extractPath(d, (d + 5).clamp(0, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(TargetOutlinePainter oldDelegate) =>
      oldDelegate.path != path || oldDelegate.color != color;
}
