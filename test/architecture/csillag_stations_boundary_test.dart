import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'station metadata has one domain owner and no runtime handoff index',
    () {
      final directory = Directory('lib/features/milestones');
      final files = directory
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'));
      final registries = files
          .where(
            (file) => RegExp(
              r'const\s+stationDefinitions\s*=',
            ).hasMatch(file.readAsStringSync()),
          )
          .toList();
      expect(registries, hasLength(1));
      expect(
        registries.single.path,
        endsWith('/domain/milestone_definition.dart'),
      );
      final registry = registries.single.readAsStringSync();
      for (final key in ['forditott_obszervatorium', 'csillagvonat']) {
        expect(registry, contains("'$key':"));
      }
      for (final file in files) {
        final source = file.readAsStringSync();
        expect(
          source,
          isNot(contains('HAJNAL_CSILLAG_ALLOMAS_ASSET_INDEX')),
          reason: file.path,
        );
        if (file.path.contains('/domain/')) {
          expect(
            source,
            isNot(contains('package:flutter/')),
            reason: file.path,
          );
          expect(source, isNot(contains('package:drift/')), reason: file.path);
        }
        if (file.path.contains('/presentation/')) {
          expect(
            source,
            isNot(contains('WaterBoardRepository')),
            reason: file.path,
          );
          expect(source, isNot(contains('package:drift/')), reason: file.path);
        }
      }
    },
  );
}
