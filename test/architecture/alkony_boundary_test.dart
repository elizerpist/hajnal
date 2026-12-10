import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('map artwork stays presentation-only with one theme owner', () {
    final root = Directory('lib/features/milestones');
    final files = root
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    final themeOwners = <String>[];
    for (final file in files) {
      final source = file.readAsStringSync();
      if (source.contains('enum MapArtworkTheme')) themeOwners.add(file.path);
      if (file.path.contains('/domain/') || file.path.contains('/data/')) {
        expect(source, isNot(contains('MapArtworkTheme')), reason: file.path);
        expect(source, isNot(contains('milestones/dusk')), reason: file.path);
      }
      if (file.path.endsWith('/forest_geometry.dart')) {
        expect(source, isNot(contains('MapArtworkTheme')));
        expect(source, isNot(contains('milestones/dusk')));
      }
    }
    expect(themeOwners, hasLength(1));
    expect(themeOwners.single, contains('/presentation/'));
  });
}
