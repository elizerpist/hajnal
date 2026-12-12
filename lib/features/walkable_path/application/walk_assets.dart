import '../../../core/raster_image.dart';

abstract interface class WalkAssets {
  Future<Map<String, dynamic>> loadNetwork();
  Future<RasterImage> loadImage(String asset);
}
