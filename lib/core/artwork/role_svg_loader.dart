import 'dart:typed_data';

import 'package:flutter_svg/flutter_svg.dart';

/// Maps authored stop roles onto IDs understood by the existing SVG mapper.
/// Preprocessing runs inside SvgAssetLoader's palette-keyed compilation cache.
class SvgRoleAssetLoader extends SvgAssetLoader {
  const SvgRoleAssetLoader(super.assetName, {required super.colorMapper});

  static const rolePrefix = 'hajnal-svg-role-';
  static final _stop = RegExp(r'<stop\b[^>]*>');
  static final _role = RegExp(r'''\bdata-role\s*=\s*["']([^"']+)["']''');
  static final _id = RegExp(r'''\s+id\s*=\s*["'][^"']*["']''');

  @override
  String provideSvg(ByteData? message) {
    var index = 0;
    return super.provideSvg(message).replaceAllMapped(_stop, (stop) {
      final tag = stop[0]!;
      final role = _role.firstMatch(tag)?[1];
      if (role == null) return tag;
      final id = '$rolePrefix$role-${index++}';
      return tag.replaceFirst(_id, '').replaceFirst('<stop', '<stop id="$id"');
    });
  }
}
