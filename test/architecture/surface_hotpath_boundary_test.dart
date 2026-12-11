import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('surface preparation stays derived and cache ownership stays local', () {
    for (final name in ['dusk_surface.dart', 'forest_geometry.dart']) {
      final source = File(
        'lib/features/milestones/presentation/$name',
      ).readAsStringSync();
      for (final forbidden in [
        'hajnal_database',
        'water_board_repository',
        'water_controller',
        'shared_preferences',
        'dart:io',
        'Timer(',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: '$name $forbidden');
      }
    }
    final surface = File(
      'lib/features/milestones/presentation/dusk_surface.dart',
    ).readAsStringSync();
    expect(surface, contains('geometry.land'));
    expect(
      surface,
      isNot(contains('static Path')),
      reason: 'never reuse a previous final world coast',
    );
  });
}
