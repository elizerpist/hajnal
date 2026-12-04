import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('water board has one repository and one shared tile renderer', () {
    final directory = Directory('lib/features/milestones');
    expect(directory.existsSync(), isTrue);
    final files = directory
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      if (file.path.contains('/presentation/') ||
          file.path.contains('/application/')) {
        expect(source, isNot(contains('package:drift/')), reason: file.path);
        expect(source, isNot(contains('/data/')), reason: file.path);
        expect(source, isNot(contains('core/database/')), reason: file.path);
      }
      if (file.path.contains('/domain/')) {
        expect(source, isNot(contains('package:flutter/')), reason: file.path);
      }
    }
    expect(
      files.where(
        (f) => f.readAsStringSync().contains('implements WaterBoardStore'),
      ),
      hasLength(1),
    );
    expect(
      files.where((f) => f.readAsStringSync().contains('class WaterTileView')),
      hasLength(1),
    );
  });
  test(
    'water controller owns published state and does not expose a write path',
    () {
      final source = File(
        'lib/features/milestones/application/water_controller.dart',
      ).readAsStringSync();
      expect(source, contains('get state'));
      expect(source, contains('get message'));
      expect(
        RegExp(
          r'\b(?:WaterState\?|String\?)\s+(state|message)\s*[;=]',
        ).hasMatch(source),
        isFalse,
      );
    },
  );
}
