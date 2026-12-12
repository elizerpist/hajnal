import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/retained_picture.dart';
import '../application/walk_assets.dart';

class BundleWalkAssets implements WalkAssets {
  BundleWalkAssets({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;
  @override
  Future<Map<String, dynamic>> loadNetwork() async =>
      jsonDecode(await _bundle.loadString('assets/walkable_path/network.json'))
          as Map<String, dynamic>;

  @override
  Future<RetainedPicture> loadVector(String asset) async {
    if (!RegExp(
      r'^assets/walkable_path/(map|foreground|panda)\.svg$',
    ).hasMatch(asset)) {
      throw FormatException('Unknown vector asset: $asset');
    }
    final source = await _bundle.loadString(asset, cache: false);
    // Patterns rasterize inside vector_graphics; reject them before decoding.
    if (RegExp(
          r'<(?:[^\s<>:/]+:)?(?:image|feImage|filter|pattern|foreignObject)\b|data:|<!ENTITY|<!DOCTYPE',
          caseSensitive: false,
        ).hasMatch(source) ||
        RegExp(
          r'''(?:href|url)\s*(?:=|\()\s*['"]?\s*[^#\s'"]''',
          caseSensitive: false,
        ).hasMatch(source)) {
      throw FormatException('Non-vector dependency in $asset');
    }
    final info = await vg.loadPicture(SvgStringLoader(source), null);
    return RetainedPicture.fromPicture(info.picture);
  }
}
