import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/raster_image.dart';
import '../../../core/retained_picture.dart';
import '../application/walk_assets.dart';

class BundleWalkAssets implements WalkAssets {
  BundleWalkAssets({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;
  @override
  Future<Map<String, dynamic>> loadCatalog() =>
      loadJson('assets/walkable_hybrid/catalog.json');
  @override
  Future<Map<String, dynamic>> loadJson(String asset) async =>
      compute(_parse, await _bundle.loadString(asset, cache: false));
  @override
  Future<RasterImage> loadImage(String asset) async {
    final data = await _bundle.load(asset);
    return RasterImage.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  @override
  Future<RetainedPicture> loadVector(String asset) async {
    if (!asset.startsWith('assets/walkable_hybrid/') ||
        !asset.endsWith('.svg')) {
      throw FormatException('Unknown road vector: $asset');
    }
    final source = await _bundle.loadString(asset, cache: false);
    if (RegExp(
          r'<(?:[^\s<>:/]+:)?(?:image|feImage|filter|pattern|foreignObject)\b|data:|<!ENTITY|<!DOCTYPE',
          caseSensitive: false,
        ).hasMatch(source) ||
        RegExp(
          r'''(?:href|url)\s*(?:=|\()\s*['"]?\s*[^#\s'"]''',
          caseSensitive: false,
        ).hasMatch(source)) {
      throw FormatException('Invalid road vector: $asset');
    }
    final info = await vg.loadPicture(SvgStringLoader(source), null);
    return RetainedPicture.fromPicture(info.picture);
  }
}

Map<String, dynamic> _parse(String json) =>
    jsonDecode(json) as Map<String, dynamic>;
