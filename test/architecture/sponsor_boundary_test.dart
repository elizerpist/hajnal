import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sponsor presentation and application depend on ports, not storage', () {
    final directory = Directory('lib/features/sponsor');
    final files = directory
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) =>
              file.path.endsWith('.dart') &&
              (file.path.contains('/presentation/') ||
                  file.path.contains('/application/')),
        );
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final forbidden in ['package:drift/', 'core/database/', '/data/']) {
        expect(source, isNot(contains(forbidden)), reason: file.path);
      }
      if (file.path.contains('/application/')) {
        expect(source, isNot(contains('BuildContext')), reason: file.path);
        expect(
          source,
          isNot(contains('package:flutter/material.dart')),
          reason: file.path,
        );
      }
    }
  });
  test('sponsor topics and contact have one injected repository owner', () {
    final repository = File(
      'lib/features/sponsor/data/sponsor_repository.dart',
    ).readAsStringSync();
    final services = File('lib/app/app_services.dart').readAsStringSync();
    expect(repository, contains('implements SponsorStore'));
    expect(
      RegExp(r'SponsorRepository\(database\)').allMatches(services).length,
      1,
    );
  });
}
