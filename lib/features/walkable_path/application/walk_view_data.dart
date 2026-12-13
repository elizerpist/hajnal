import 'dart:ui' as ui show Offset, Path, Rect;
import '../../../core/raster_image.dart';
import '../../../core/retained_picture.dart';
import 'walk_catalog.dart';

typedef WalkPoint = ({double x, double y});
typedef WalkRect = ({double x, double y, double width, double height});

class WalkRegion {
  const WalkRegion(this.id, this.route, this.index, this.polygon);
  final String id, route;
  final int index;
  final List<WalkPoint> polygon;
}

class WalkRoadChunk {
  const WalkRoadChunk(this.picture, this.bounds, this.clipBounds);
  final RetainedPicture picture;
  final ui.Rect bounds;
  final bool clipBounds;
}

/// Prepared once per map. No path construction in a painter or camera update.
class WalkPainting {
  WalkPainting(List<WalkRegion> regions) {
    for (final region in regions) {
      final path = ui.Path()
        ..addPolygon(
          region.polygon.map((p) => ui.Offset(p.x, p.y)).toList(),
          true,
        );
      paths[region.id] = path;
      bounds[region.id] = path.getBounds();
    }
  }
  final paths = <String, ui.Path>{};
  final bounds = <String, ui.Rect>{};
}

class WalkScene {
  WalkScene({
    required this.definition,
    required this.start,
    required this.regions,
    required this.roads,
  }) : painting = WalkPainting(regions);
  final WalkMapDefinition definition;
  String get id => definition.id;
  String get name => definition.name;
  double get width => definition.width;
  double get height => definition.height;
  final WalkPoint start;
  final List<WalkRegion> regions;
  final List<WalkRoadChunk> roads;
  final WalkPainting painting;
  void dispose() {
    for (final road in roads) {
      road.picture.dispose();
    }
  }
}

class WalkRasterDraw {
  const WalkRasterDraw(this.key, this.image, this.source, this.destination);
  final String key;
  final RasterImage image;
  final ui.Rect source, destination;
  ui.Rect get fullDestination {
    final unitX = destination.width / source.width,
        unitY = destination.height / source.height;
    return ui.Rect.fromLTWH(
      destination.left - source.left * unitX,
      destination.top - source.top * unitY,
      image.image.width * unitX,
      image.image.height * unitY,
    );
  }
}

class WalkTileSnapshot {
  const WalkTileSnapshot(this.layers, this.keys, this.complete, this.density);
  static const empty = WalkTileSnapshot({}, {}, false, 0);
  final Map<String, List<WalkRasterDraw>> layers;
  final Set<String> keys;
  final bool complete;
  final double density;
}

class WalkPose {
  const WalkPose(this.point, this.bob);
  final WalkPoint point;
  final double bob;
}
