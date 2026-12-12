import 'dart:convert';
import 'package:flutter/services.dart';
import '../../../core/raster_image.dart';
import '../application/walk_assets.dart';

class BundleWalkAssets implements WalkAssets {
  BundleWalkAssets({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;
  @override
  Future<Map<String, dynamic>> loadNetwork() async =>
      jsonDecode(await _bundle.loadString('assets/walkable_path/network.json'))
          as Map<String, dynamic>;
  @override
  Future<RasterImage> loadImage(String asset) async {
    final data = await _bundle.load(asset);
    return RasterImage.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }
}
