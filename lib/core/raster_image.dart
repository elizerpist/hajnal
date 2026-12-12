import 'dart:typed_data';
import 'dart:ui' as ui;

/// One decoded image handle, owned and released by its bounded asset cache.
class RasterImage {
  RasterImage(this.image);
  final ui.Image image;
  int get bytes => image.width * image.height * 4;
  static Future<RasterImage> decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return RasterImage((await codec.getNextFrame()).image);
    } finally {
      codec.dispose();
    }
  }

  void dispose() => image.dispose();
}
