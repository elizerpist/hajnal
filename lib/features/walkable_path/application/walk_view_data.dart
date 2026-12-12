import '../../../core/raster_image.dart';

typedef WalkPoint = ({double x, double y});
typedef WalkRect = ({double x, double y, double width, double height});

class WalkRegion {
  const WalkRegion(this.id, this.route, this.index, this.polygon);
  final String id, route;
  final int index;
  final List<WalkPoint> polygon;
}

class WalkTile {
  WalkTile(Map<String, dynamic> json)
    : asset = json['asset'] as String,
      dest = _rect(json['dest'] as List),
      source = _rect(json['source'] as List);
  final String asset;
  final WalkRect dest, source;
  static WalkRect _rect(List a) => (
    x: (a[0] as num).toDouble(),
    y: (a[1] as num).toDouble(),
    width: (a[2] as num).toDouble(),
    height: (a[3] as num).toDouble(),
  );
}

class WalkScene {
  const WalkScene({
    required this.width,
    required this.height,
    required this.start,
    required this.regions,
    required this.tiles,
    required this.foreground,
    required this.panda,
    required this.pandaWidth,
    required this.pandaHeight,
    required this.pandaFoot,
  });
  final double width, height, pandaWidth, pandaHeight;
  final WalkPoint start, pandaFoot;
  final List<WalkRegion> regions;
  final List<WalkTile> tiles, foreground;
  final RasterImage panda;
}

class WalkPose {
  const WalkPose(this.point, this.bob);
  final WalkPoint point;
  final double bob;
}
