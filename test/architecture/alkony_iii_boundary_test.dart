import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Alkony materials and surface stay in the shared presentation resource path',
    () {
      for (final name in [
        'dusk_materials',
        'dusk_surface',
        'dusk_shore_painter',
      ]) {
        final source = File(
          'lib/features/milestones/presentation/$name.dart',
        ).readAsStringSync();
        for (final forbidden in [
          'dart:io',
          'water_board_repository',
          'hajnal_database',
          'setState(',
          'Timer(',
        ]) {
          expect(
            source,
            isNot(contains(forbidden)),
            reason: '$name: $forbidden',
          );
        }
      }
      final catalog = File(
        'lib/features/milestones/presentation/forest_picture_catalog.dart',
      ).readAsStringSync();
      expect(catalog, contains('prepareDuskMaterials'));
      final renderer = File(
        'lib/features/milestones/presentation/forest_terrain.dart',
      ).readAsStringSync();
      expect(renderer, contains('groundAsset('));
      expect(renderer, isNot(contains('instantiateImageCodec')));
    },
  );
}
