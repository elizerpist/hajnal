import 'dart:math' as math;
import 'dart:ui' show Rect;
import 'walk_view_data.dart';

/// Derived camera snapshot; the TransformationController is the live owner.
class WalkCameraView {
  const WalkCameraView({
    required this.scale,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.dpr,
    this.top = 160,
  });
  final double scale, x, y, width, height, dpr, top;
  Rect get visible =>
      Rect.fromLTWH(-x / scale, -y / scale, width / scale, height / scale);
  double minimum(double worldWidth, double worldHeight) =>
      math.min(width / worldWidth, height / worldHeight);
  WalkCameraView bounded(double worldWidth, double worldHeight) {
    final zoom = scale.clamp(minimum(worldWidth, worldHeight), 4.0);
    return WalkCameraView(
      scale: zoom,
      x: x.clamp(width / 2 - worldWidth * zoom, width / 2),
      y: y.clamp(height / 2 - worldHeight * zoom, height / 2),
      width: width,
      height: height,
      dpr: dpr,
      top: top,
    );
  }

  WalkCameraView focus(
    WalkPoint point,
    double worldWidth,
    double worldHeight, {
    bool onlyIfHidden = false,
  }) {
    final v = bounded(worldWidth, worldHeight);
    final px = point.x * v.scale + v.x, py = point.y * v.scale + v.y;
    if (onlyIfHidden &&
        px >= 24 &&
        px <= width - 24 &&
        py >= top + 24 &&
        py <= height - 24) {
      return v;
    }
    return WalkCameraView(
      scale: v.scale,
      x: width / 2 - point.x * v.scale,
      y: (top + height) * .5 - point.y * v.scale,
      width: width,
      height: height,
      dpr: dpr,
      top: top,
    ).bounded(worldWidth, worldHeight);
  }
}
