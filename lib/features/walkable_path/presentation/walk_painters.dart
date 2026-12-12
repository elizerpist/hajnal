import 'package:flutter/material.dart';
import '../../../core/theme/water_visual.dart';
import '../application/walk_controller.dart';
import '../application/walk_view_data.dart';

Rect _rect(WalkRect r) => Rect.fromLTWH(r.x, r.y, r.width, r.height);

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
    : super(repaint: Listenable.merge([camera, controller.tilesChanged]));
  final bool foreground;
  final WalkController controller;
  final TransformationController camera;
  @override
  void paint(Canvas canvas, Size size) {
    controller.staticPaints++;
    final scene = controller.scene;
    if (scene == null) return;
    final visible = visibleWorld(camera, size);
    canvas.save();
    canvas.transform(camera.value.storage);
    final paint = Paint()
      ..filterQuality = FilterQuality.low
      ..isAntiAlias = false;
    for (final tile in foreground ? scene.foreground : scene.tiles) {
      final dest = _rect(tile.dest);
      if (!dest.overlaps(visible)) continue;
      final image = controller.tileImage(tile.asset);
      if (image == null) continue;
      canvas.save();
      canvas.clipRect(dest, doAntiAlias: false);
      // Draw the overlap too: filtering samples adjacent source pixels rather
      // than clamping the tile edge. The destination clips are disjoint.
      final src = _rect(tile.source);
      final sx = dest.width / src.width, sy = dest.height / src.height;
      final fullDest = Rect.fromLTWH(
        dest.left - src.left * sx,
        dest.top - src.top * sy,
        image.image.width * sx,
        image.image.height * sy,
      );
      canvas.drawImageRect(
        image.image,
        Offset.zero &
            Size(image.image.width.toDouble(), image.image.height.toDouble()),
        fullDest,
        paint,
      );
      canvas.restore();
    }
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
    final image = scene.panda.image;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      destination,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(WalkActorPainter old) => old.controller != controller;
}
