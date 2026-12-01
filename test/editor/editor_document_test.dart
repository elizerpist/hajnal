import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/domain/editor_document.dart';

void main() {
  test('preserves delta, formatting and plain text as one snapshot', () {
    final snapshot = EditorDocument.fromOps([
      {
        'insert': 'Árvíz 🌈',
        'attributes': {'bold': true},
      },
      {
        'insert': '\n',
        'attributes': {'list': 'bullet', 'indent': 1},
      },
    ]);
    expect(snapshot.plainText, 'Árvíz 🌈');
    expect(jsonDecode(snapshot.json!), {
      'version': 1,
      'format': 'quill-delta',
      'ops': [
        {
          'insert': 'Árvíz 🌈',
          'attributes': {'bold': true},
        },
        {
          'insert': '\n',
          'attributes': {'list': 'bullet', 'indent': 1},
        },
      ],
    });
    expect(
      EditorDocument.open(snapshot.json, snapshot.plainText).json,
      snapshot.json,
    );
  });

  test('legacy plain text opens without changing or writing it', () {
    final snapshot = EditorDocument.open(null, '  régi\n');
    expect(snapshot.plainText, '  régi\n');
    expect(snapshot.canEdit, isTrue);
  });

  test('corrupt or newer content is protected and exposed as fallback', () {
    for (final raw in ['broken', '{"version":2,"ops":[]}']) {
      final snapshot = EditorDocument.open(raw, 'mentett');
      expect(snapshot.canEdit, isFalse);
      expect(snapshot.json, raw);
      expect(snapshot.plainText, 'mentett');
    }
  });
  test('unsupported embeds and attributes cannot be edited or overwritten', () {
    for (final json in [
      '{"version":1,"format":"quill-delta","ops":[{"insert":{"image":"x"}},{"insert":"\\n"}]}',
      '{"version":1,"format":"quill-delta","ops":[{"insert":"x","attributes":{"header":1}},{"insert":"\\n"}]}',
    ]) {
      final value = EditorDocument.open(json, 'x');
      expect(value.canEdit, isFalse);
      expect(value.json, json);
    }
  });
  test('empty delta operations are rejected before reaching the editor', () {
    const json =
        '{"version":1,"format":"quill-delta","ops":[{"insert":""},{"insert":"\\n"}]}';
    final value = EditorDocument.open(json, '');
    expect(value.canEdit, isFalse);
    expect(value.json, json);
  });
}
