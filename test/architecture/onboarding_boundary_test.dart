import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'module selection has one persistent owner and no UI storage access',
    () {
      final sources = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'),
          );
      for (final file in sources) {
        final source = file.readAsStringSync();
        if (file.path.contains('/presentation/')) {
          expect(
            source,
            isNot(contains('onboardingProfiles')),
            reason: file.path,
          );
          expect(source, isNot(contains('package:drift/')), reason: file.path);
        }
        if (file.path !=
                'lib/features/onboarding/data/onboarding_repository.dart' &&
            file.path != 'lib/core/database/hajnal_database.dart') {
          expect(
            source,
            isNot(contains('into(_db.onboardingProfiles)')),
            reason: file.path,
          );
          expect(
            source,
            isNot(contains('update(_db.onboardingProfiles)')),
            reason: file.path,
          );
        }
      }
    },
  );
}
