import 'package:flutter/rendering.dart';

import '../../../core/raster_material.dart';

/// One atomic material set, owned and disposed by the renderer's picture catalog.
class DuskMaterials {
  DuskMaterials(
    this.grass,
    this.rock,
    this.basicLand,
    this.meadowPeriod,
    this.shoreRepeat,
    this.rimDepth,
  );
  final RasterMaterial grass, rock;
  final Path basicLand;
  final Size meadowPeriod;
  final double shoreRepeat, rimDepth;

  /// Fragment recording uses local coordinates; its texture origin stays global.
  Paint meadow({Offset origin = Offset.zero, bool antiAlias = true}) => Paint()
    ..isAntiAlias = antiAlias
    ..filterQuality = FilterQuality.low
    ..shader = grass.shader(
      TileMode.repeated,
      TileMode.repeated,
      (Matrix4.identity()
            ..translateByDouble(-origin.dx, -origin.dy, 0, 1)
            ..scaleByDouble(
              meadowPeriod.width / grass.width,
              meadowPeriod.height / grass.height,
              1,
              1,
            ))
          .storage,
    );

  void dispose() {
    grass.dispose();
    rock.dispose();
  }
}
