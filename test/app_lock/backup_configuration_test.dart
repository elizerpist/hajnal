import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _withoutComments(String xml) =>
    xml.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');

void _expectAllDomainsExcluded(String rules) {
  const domains = {
    'root',
    'file',
    'database',
    'sharedpref',
    'external',
    'device_root',
    'device_file',
    'device_database',
    'device_sharedpref',
  };
  expect(rules, isNot(contains('<include')));
  final excludes = RegExp(
    r'<exclude\s+domain="([^"]+)"\s+path="\."\s*/>',
  ).allMatches(rules).map((match) => match[1]).toSet();
  expect(excludes, domains);
}

void main() {
  test('Android backup and device transfer exclude all app data', () {
    final manifest = _withoutComments(
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
    );
    final application = RegExp(r'<application\b[^>]*>').firstMatch(manifest);
    expect(application, isNotNull);
    final attributes = application!.group(0)!;
    expect(attributes, contains('android:allowBackup="false"'));
    expect(
      attributes,
      contains('android:fullBackupContent="@xml/backup_rules"'),
    );
    expect(
      attributes,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );

    final legacy = _withoutComments(
      File('android/app/src/main/res/xml/backup_rules.xml').readAsStringSync(),
    );
    expect(legacy, contains('<full-backup-content>'));
    _expectAllDomainsExcluded(legacy);

    final modern = _withoutComments(
      File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync(),
    );
    expect(modern, contains('<data-extraction-rules>'));
    for (final section in ['cloud-backup', 'device-transfer']) {
      final match = RegExp(
        '<$section>([\\s\\S]*?)</$section>',
      ).firstMatch(modern);
      expect(match, isNotNull, reason: 'Missing $section rules');
      _expectAllDomainsExcluded(match!.group(1)!);
    }
  });
}
