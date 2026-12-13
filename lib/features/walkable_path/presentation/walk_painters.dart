import 'package:flutter/material.dart';
import '../../../core/theme/water_visual.dart';
import '../application/walk_controller.dart';
import '../application/walk_view_data.dart';

Rect visibleWorld(TransformationController camera, Size size) =>
    Rect.fromPoints(
      camera.toScene(Offset.zero),
      camera.toScene(size.bottomRight(Offset.zero)),
    );

class WalkMapPainter extends CustomPainter {
  WalkMapPainter(
    this.controller,
    this.camera, {
    this.position = 'base',
    this.pixelRatio,
  }) : scene = controller.scene,
       super(repaint: Listenable.merge([camera, controller.tilesChanged]));
  final String position;
  final double? pixelRatio;
  final WalkController controller;
  final TransformationController camera;
  final WalkScene? scene;
  @override
  void paint(Canvas canvas, Size size) {
    if (position == 'base') {
      controller.basePaints++;
    } else if (position == 'decoration') {
      controller.decorationPaints++;
    } else if (position == 'foreground') {
      controller.foregroundPaints++;
    }
    final current = scene;
    if (current == null) return;
    final snapshot = controller.tiles;
    final paint = Paint()
      ..filterQuality = FilterQuality.low
      ..isAntiAlias = false;
    canvas.save();
    canvas.transform(camera.value.storage);
    for (final layer in current.definition.layers) {
      if (layer.position != position) continue;
      for (final tile
          in snapshot.layers[layer.id] ?? const <WalkRasterDraw>[]) {
        canvas.save();
        canvas.clipRect(tile.destination, doAntiAlias: false);
        canvas.drawImageRect(
          tile.image.image,
          Rect.fromLTWH(
            0,
            0,
            tile.image.image.width.toDouble(),
            tile.image.image.height.toDouble(),
          ),
          tile.fullDestination,
          paint,
        );
        canvas.restore();
      }
    }
    canvas.restore();
    if (position == 'base') {
      controller.paintedFrame(
        snapshot: snapshot,
        map: current.id,
        requiredDensity:
            camera.value.getMaxScaleOnAxis() *
            (pixelRatio ?? controller.currentView?.dpr ?? 1),
      );
    }
  }

  @override
  bool shouldRepaint(WalkMapPainter old) =>
      old.scene != scene ||
      old.position != position ||
      old.pixelRatio != pixelRatio;
}

class WalkBaseRoadPainter extends CustomPainter {
  WalkBaseRoadPainter(this.controller, this.camera)
    : scene = controller.scene,
      super(repaint: camera);
  final WalkController controller;
  final TransformationController camera;
  final WalkScene? scene;
  @override
  void paint(Canvas canvas, Size size) {
    controller.roadPaints++;
    final visible = visibleWorld(camera, size);
    canvas.save();
    canvas.transform(camera.value.storage);
    for (final road in scene?.roads ?? const <WalkRoadChunk>[]) {
      if (!road.bounds.overlaps(visible)) continue;
      canvas.save();
      if (road.clipBounds) canvas.clipRect(road.bounds, doAntiAlias: false);
      road.picture.draw(canvas);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(WalkBaseRoadPainter old) => old.scene != scene;
}

class WalkRoadPainter extends CustomPainter {
  WalkRoadPainter(this.controller, this.camera, this.geometry)
    : super(repaint: Listenable.merge([camera, controller.overlayChanged]));
  final WalkController controller;
  final TransformationController camera;
  final WalkPainting geometry;
  @override
  void paint(Canvas canvas, Size size) {
    controller.overlayPaints++;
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
    : scene = controller.scene,
      super(repaint: Listenable.merge([camera, controller.pose]));
  final WalkController controller;
  final TransformationController camera;
  final WalkScene? scene;
  @override
  void paint(Canvas canvas, Size size) {
    controller.actorPaints++;
    final image = controller.panda;
    if (scene == null || image == null) return;
    final pose = controller.pose.value, point = pose.point;
    final destination = Rect.fromLTWH(
      point.x - controller.catalog!.panda.footX,
      point.y - controller.catalog!.panda.footY - pose.bob,
      controller.catalog!.panda.width,
      controller.catalog!.panda.height,
    );
    if (!destination.overlaps(visibleWorld(camera, size))) return;
    canvas.save();
    canvas.transform(camera.value.storage);
    canvas.drawImageRect(
      image.image,
      Rect.fromLTWH(
        0,
        0,
        image.image.width.toDouble(),
        image.image.height.toDouble(),
      ),
      destination,
      Paint()..filterQuality = FilterQuality.low,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(WalkActorPainter old) => old.scene != scene;
}
