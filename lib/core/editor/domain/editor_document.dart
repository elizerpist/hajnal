import 'dart:convert';

/// A document and its text projection captured together at one revision.
class EditorDocument {
  const EditorDocument._(this.json, this.plainText, this.canEdit);

  final String? json;
  final String plainText;
  final bool canEdit;

  EditorDocument get readOnlyFallback =>
      EditorDocument._(json, plainText, false);

  static EditorDocument fromOps(List<dynamic> ops) {
    final text = _text(ops);
    return EditorDocument._(
      jsonEncode({'version': 1, 'format': 'quill-delta', 'ops': ops}),
      text,
      true,
    );
  }

  static EditorDocument open(String? json, String plainText) {
    if (json == null) return EditorDocument._(null, plainText, true);
    try {
      final value = jsonDecode(json);
      if (value is! Map ||
          value['version'] != 1 ||
          value['format'] != 'quill-delta' ||
          value['ops'] is! List) {
        throw const FormatException('Unknown editor document');
      }
      if (_text(value['ops'] as List) != plainText) {
        throw const FormatException('Document and text differ');
      }
      return EditorDocument._(json, _text(value['ops'] as List), true);
    } catch (_) {
      return EditorDocument._(json, plainText, false);
    }
  }

  List<dynamic> get ops {
    if (json == null || !canEdit) {
      return [
        {'insert': '$plainText\n'},
      ];
    }
    return (jsonDecode(json!) as Map<String, dynamic>)['ops'] as List<dynamic>;
  }

  static bool supportedAttribute(Object? key, Object? value) => switch (key) {
    'bold' || 'italic' || 'underline' => value == true,
    'list' => value == 'bullet' || value == 'ordered',
    'align' =>
      value == 'left' ||
          value == 'right' ||
          value == 'center' ||
          value == 'justify',
    'indent' => value is int && value > 0 && value <= 2147483647,
    'color' || 'background' =>
      value is String &&
          RegExp(r'^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$').hasMatch(value),
    'size' =>
      value is String &&
          (const ['small', 'large', 'huge'].contains(value) ||
              double.tryParse(value) != null),
    _ => false,
  };

  static String _text(List<dynamic> ops) {
    final result = StringBuffer();
    for (final operation in ops) {
      if (operation is! Map ||
          operation['insert'] is! String ||
          (operation['insert'] as String).isEmpty ||
          operation.keys.any((key) => key != 'insert' && key != 'attributes') ||
          (operation['attributes'] != null &&
              operation['attributes'] is! Map)) {
        throw const FormatException('Unsupported editor operation');
      }
      final attributes = operation['attributes'] as Map?;
      if (attributes != null) {
        for (final entry in attributes.entries) {
          if (!supportedAttribute(entry.key, entry.value)) {
            throw const FormatException('Unsupported editor attribute');
          }
        }
      }
      result.write(operation['insert'] as String);
    }
    if (ops.isEmpty || !result.toString().endsWith('\n')) {
      throw const FormatException('Missing document terminator');
    }
    final value = result.toString();
    return value.substring(0, value.length - 1);
  }
}
