import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('backup has one archive, snapshot, replacement and UI intent owner', () {
    const root = 'lib/features/backup';
    for (final file in [
      'application/backup_ports.dart',
      'application/backup_service.dart',
      'application/backup_controller.dart',
      'data/backup_archive.dart',
      'data/backup_snapshot_repository.dart',
      'data/native_backup_files.dart',
      'presentation/backup_page.dart',
    ]) {
      expect(File('$root/$file').existsSync(), isTrue, reason: file);
    }
    for (final file in Directory(
      root,
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final text = file.readAsStringSync();
      if (file.path.contains('/presentation/')) {
        for (final imported in RegExp(r"import\s+'([^']+)'").allMatches(text)) {
          final path = imported.group(1)!;
          // Shared immutable semantic roles are the only domain value contract.
          if (path == '../../../core/theme/domain/style_roles.dart') continue;
          expect(path, isNot(matches(r'/(data|domain)/')));
        }
        if (file.path.endsWith('/backup_page.dart')) {
          expect(text, contains("import 'package:flutter/services.dart'"));
          expect(
            text.replaceAll(RegExp(r'\s+'), ' '),
            contains(
              'show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;',
            ),
          );
        }

        expect(text, isNot(contains("import 'dart:io'")));
        expect(
          text,
          isNot(matches(r'\b(VACUUM|customStatement|MethodChannel)\b')),
        );
      }
      if (file.path.contains('/application/')) {
        expect(text, isNot(matches(r"import .*[/]data[/]")));
        expect(text, isNot(contains('BuildContext')));
        expect(text, isNot(contains('package:flutter/material.dart')));
      }
      expect(text, isNot(contains('package:archive/')));
      expect(text, isNot(contains('load_extension')));
    }
    final service = File(
      '$root/application/backup_service.dart',
    ).readAsStringSync();
    final boot = File('lib/app/app_services.dart').readAsStringSync();
    expect(
      boot.indexOf('backupRecovery.recover()'),
      lessThan(boot.indexOf('final database = HajnalDatabase(')),
    );
    expect(boot, contains('backupRecovery?.recoverAfterOpenFailure()'));
    expect(boot, contains('await BackupInstallation.eraseForReset()'));
    expect(
      File('lib/app/hajnal_app.dart').readAsStringSync(),
      contains('await backup.cancel()'),
    );
    final rootSource = File('lib/main.dart').readAsStringSync();
    expect(rootSource, contains('backup?.step != BackupStep.success'));
    final schema = File(
      'lib/core/database/hajnal_database.dart',
    ).readAsStringSync();
    expect(schema, contains('const hajnalDatabaseSchemaVersion = 25;'));
    final snapshotOwner = File(
      '$root/data/backup_snapshot_repository.dart',
    ).readAsStringSync();
    expect(snapshotOwner, contains('if (current) return validated;'));
    expect(
      snapshotOwner,
      contains('await backupCopy(File(canonicalPath), database)'),
    );
    expect(
      snapshotOwner.indexOf('if (current) return validated;'),
      lessThan(
        snapshotOwner.indexOf(
          'await backupCopy(File(canonicalPath), database)',
        ),
      ),
    );
    expect(service, contains('recover('));
    expect(service, contains('rollback-verified'));
    expect(service, contains('prepared'));
    expect(service, contains('reopened-valid'));
  });
}
