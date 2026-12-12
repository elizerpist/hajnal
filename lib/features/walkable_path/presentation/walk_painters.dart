import 'package:flutter/material.dart';
import '../../../core/theme/water_visual.dart';
import '../application/walk_controller.dart';
import '../application/walk_view_data.dart';

/// Geometry is prepared once per scene, independently of camera and ticks.
class WalkPainting {
  WalkPainting(WalkScene scene) {
    for (final region in scene.regions) {
      final path = Path()
        ..addPolygon(
          region.polygon.map((p) => Offset(p.x, p.y)).toList(),
          true,
        );
      paths[region.id] = path;
      bounds[region.id] = path.getBounds();
    }
  }
  final paths = <String, Path>{};
  final bounds = <String, Rect>{};
}

Rect visibleWorld(TransformationController camera, Size size) {
  final a = camera.toScene(Offset.zero),
      b = camera.toScene(size.bottomRight(Offset.zero));
  return Rect.fromPoints(a, b);
}

class WalkMapPainter extends CustomPainter {
  WalkMapPainter(this.controller, this.camera, {this.foreground = false})
    : super(repaint: camera);
  final bool foreground;
  final WalkController controller;
  final TransformationController camera;
  @override
  void paint(Canvas canvas, Size size) {
    controller.staticPaints++;
    final scene = controller.scene;
    if (scene == null) return;
    canvas.save();
    canvas.transform(camera.value.storage);
    (foreground ? scene.foreground : scene.map).draw(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(WalkMapPainter old) =>
      old.controller != controller ||
      old.camera != camera ||
      old.foreground != foreground;
}

class WalkRoadPainter extends CustomPainter {
  WalkRoadPainter(this.controller, this.camera, this.geometry)
    : super(repaint: Listenable.merge([camera, controller.overlayChanged]));
  final WalkController controller;
  final TransformationController camera;
  final WalkPainting geometry;
  @override
  void paint(Canvas canvas, Size size) {
    final visible = visibleWorld(camera, size);
    canvas.save();
    canvas.transform(camera.value.storage);
    final fill = Paint()
      ..color = WaterVisual.walkableTrailFill.withValues(
        alpha: controller.moving ? .3 : .85,
      );
    final edge = Paint()
      ..color = WaterVisual.walkableTrailEdge
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    for (final id in controller.prices.keys) {
      if (!geometry.bounds[id]!.overlaps(visible)) continue;
      canvas.drawPath(geometry.paths[id]!, fill);
      canvas.drawPath(geometry.paths[id]!, edge);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(WalkRoadPainter old) => old.geometry != geometry;
}

class WalkActorPainter extends CustomPainter {
  WalkActorPainter(this.controller, this.camera)
    : super(repaint: Listenable.merge([camera, controller.pose]));
  final WalkController controller;
  final TransformationController camera;
  @override
  void paint(Canvas canvas, Size size) {
    controller.actorPaints++;
    final scene = controller.scene;
    if (scene == null) return;
    final pose = controller.pose.value, point = controller.pose.value.point;
    final destination = Rect.fromLTWH(
      point.x - scene.pandaFoot.x,
      point.y - scene.pandaFoot.y - pose.bob,
      scene.pandaWidth,
      scene.pandaHeight,
    );
    if (!destination.overlaps(visibleWorld(camera, size))) return;
    canvas.save();
    canvas.transform(camera.value.storage);
    canvas.translate(destination.left, destination.top);
    canvas.scale(scene.pandaWidth / 128, scene.pandaHeight / 128);
    scene.panda.draw(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(WalkActorPainter old) => old.controller != controller;
}
