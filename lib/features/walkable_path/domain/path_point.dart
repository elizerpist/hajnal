import 'dart:math' as math;

class PathPoint {
  const PathPoint(this.x, this.y);

  final double x, y;

  double distanceTo(PathPoint other) =>
      math.sqrt(math.pow(x - other.x, 2) + math.pow(y - other.y, 2));

  @override
  bool operator ==(Object other) =>
      other is PathPoint && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);
}
