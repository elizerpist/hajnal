import 'dart:convert';
import 'dart:typed_data';

/// Indexed cell templates generated from the forest catalog before packaging.
class ForestTemplateArchive {
  ForestTemplateArchive(Uint8List bytes) : _bytes = bytes {
    final size = ByteData.sublistView(bytes).getUint32(0, Endian.little);
    final header =
        jsonDecode(utf8.decode(bytes.sublist(4, 4 + size)))
            as Map<String, dynamic>;
    if (header['version'] != 2) {
      throw const FormatException('Unknown forest template version');
    }
    _offset = 4 + size;
    _index = header['entries'] as Map<String, dynamic>;
  }

  final Uint8List _bytes;
  late final int _offset;
  late final Map<String, dynamic> _index;

  Object read(String key) {
    final entry = _index[key] as List<dynamic>?;
    if (entry == null) throw FormatException('Missing forest template: $key');
    final start = _offset + (entry[0] as int);
    final end = start + (entry[1] as int);
    final data = ByteData.sublistView(_bytes, start, end);
    var pos = 0;
    int u8() => data.getUint8(pos++);
    int u16() {
      final n = data.getUint16(pos, Endian.little);
      pos += 2;
      return n;
    }

    double f32() {
      final n = data.getFloat32(pos, Endian.little);
      pos += 4;
      return n;
    }

    final dry = u8();
    final result = <Object>[
      [for (var i = 0; i < 4; i++) (dry & (1 << i)) != 0],
    ];
    for (var variant = 0; variant < 4; variant++) {
      final fill = u8();
      final contours = <Object>[];
      final contourCount = u16();
      for (var c = 0; c < contourCount; c++) {
        final closed = u8() != 0;
        final pointCount = u16();
        contours.add([
          closed,
          for (var p = 0; p < pointCount; p++) [f32(), f32()],
        ]);
      }
      final parts = <Object>[];
      for (var p = 0; p < 9; p++) {
        final groups = <Object?>[];
        for (var g = 0; g < 5; g++) {
          final count = u16();
          groups.add(
            count == 65535
                ? null
                : [
                    for (var e = 0; e < count; e++)
                      [for (var n = 0; n < 6; n++) f32()],
                  ],
          );
        }
        parts.add(groups);
      }
      result.add([fill, contours, parts]);
    }
    if (pos != data.lengthInBytes) {
      throw const FormatException('Invalid forest template length');
    }
    return result;
  }
}

class ForestTemplateArchiveBuilder {
  final _index = <String, List<int>>{};
  final _body = BytesBuilder(copy: false);

  void add(String key, Object value) {
    final raw = value as List<dynamic>;
    if (raw.length != 5) throw const FormatException('Invalid forest variants');
    var length = 1;
    for (final item in raw.skip(1)) {
      final variant = item as List<dynamic>;
      length += 3;
      for (final contour in variant[1] as List<dynamic>) {
        length += 3 + ((contour as List<dynamic>).length - 1) * 8;
      }
      for (final part in variant[2] as List<dynamic>) {
        for (final group in part as List<dynamic>) {
          length +=
              2 + (group == null ? 0 : (group as List<dynamic>).length * 24);
        }
      }
    }
    final data = ByteData(length);
    var pos = 0;
    void u8(int value) {
      data.setUint8(pos++, value);
    }

    void u16(int value) {
      if (value >= 65535) {
        throw const FormatException('Forest template too large');
      }
      data.setUint16(pos, value, Endian.little);
      pos += 2;
    }

    void f32(num value) {
      data.setFloat32(pos, value.toDouble(), Endian.little);
      pos += 4;
    }

    final dry = raw[0] as List<bool>;
    var bits = 0;
    for (var i = 0; i < 4; i++) {
      if (dry[i]) bits |= 1 << i;
    }
    u8(bits);
    for (final item in raw.skip(1)) {
      final variant = item as List<dynamic>;
      u8(variant[0] as int);
      final contours = variant[1] as List<dynamic>;
      u16(contours.length);
      for (final rawContour in contours) {
        final contour = rawContour as List<dynamic>;
        u8(contour[0] as bool ? 1 : 0);
        u16(contour.length - 1);
        for (final rawPoint in contour.skip(1)) {
          final point = rawPoint as List<dynamic>;
          f32(point[0] as num);
          f32(point[1] as num);
        }
      }
      for (final rawPart in variant[2] as List<dynamic>) {
        for (final rawGroup in rawPart as List<dynamic>) {
          if (rawGroup == null) {
            data.setUint16(pos, 65535, Endian.little);
            pos += 2;
          } else {
            final group = rawGroup as List<dynamic>;
            u16(group.length);
            for (final edge in group) {
              for (final number in edge as List<dynamic>) {
                f32(number as num);
              }
            }
          }
        }
      }
    }
    if (pos != length) throw StateError('Forest template size mismatch');
    _index[key] = [_body.length, length];
    _body.add(data.buffer.asUint8List());
  }

  Uint8List finish(String fingerprint) {
    final header = utf8.encode(
      jsonEncode({'version': 2, 'fingerprint': fingerprint, 'entries': _index}),
    );
    final length = ByteData(4)..setUint32(0, header.length, Endian.little);
    return (BytesBuilder(copy: false)
          ..add(length.buffer.asUint8List())
          ..add(header)
          ..add(_body.takeBytes()))
        .takeBytes();
  }
}
