import 'dart:typed_data';
import 'dart:ui' as ui;
import 'raster_image.dart';

/// The engine image handle for a decoded, repeating render material.
class RasterMaterial {
  RasterMaterial._(this._image);
  final ui.Image _image;
  int get width => _image.width;
  int get height => _image.height;

  static Future<RasterMaterial> decode(Uint8List bytes) async {
    return RasterMaterial._((await RasterImage.decode(bytes)).image);
  }

  ui.Shader shader(ui.TileMode x, ui.TileMode y, Float64List matrix) =>
      ui.ImageShader(_image, x, y, matrix);
  void dispose() => _image.dispose();
}
