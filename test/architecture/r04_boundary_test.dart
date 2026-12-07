import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('R04 keeps persistence and diagnostics out of domain and widgets', () {
    final feature = Directory('lib/features/milestones');
    final files = feature
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    expect(
      files.where(
        (file) => file.readAsStringSync().contains('class BoardDiagnostics'),
      ),
      hasLength(1),
    );
    expect(
      files.where(
        (file) =>
            file.readAsStringSync().contains('class ForestPictureCatalog'),
      ),
      hasLength(1),
    );
    for (final file in files) {
      final source = file.readAsStringSync();
      if (file.path.contains('/domain/')) {
        expect(source, isNot(contains('package:flutter/')), reason: file.path);
        expect(source, isNot(contains('board_diagnostics')), reason: file.path);
      }
      if (file.path.contains('/presentation/')) {
        expect(source, isNot(contains('package:drift/')), reason: file.path);
        expect(
          source,
          isNot(contains('WaterBoardRepository')),
          reason: file.path,
        );
      }
      if (file.path.contains('/application/')) {
        expect(source, isNot(contains('BuildContext')), reason: file.path);
        expect(source, isNot(contains('package:drift/')), reason: file.path);
      }
    }
  });
}
