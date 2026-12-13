import '../../../core/raster_image.dart';
import '../../../core/retained_picture.dart';

abstract interface class WalkAssets {
  Future<Map<String, dynamic>> loadCatalog();
  Future<Map<String, dynamic>> loadJson(String asset);
  Future<RasterImage> loadImage(String asset);
  Future<RetainedPicture> loadVector(String asset);
}
