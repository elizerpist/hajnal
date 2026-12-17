import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('platform file workflows have private bounded durable native owners', () {
    final android = File(
      'android/app/src/main/kotlin/hu/elizerpist/hajnal/BackupFiles.kt',
    ).readAsStringSync();
    final ios = File('ios/Runner/BackupFiles.swift').readAsStringSync();
    for (final source in [android, ios]) {
      expect(source, contains('hu.elizerpist.hajnal/backup'));
      expect(source, contains('4294967296'));
      expect(source, contains('.hajnalbak'));
      expect(source, isNot(contains('print(')));
      expect(source, isNot(contains('localizedDescription')));
    }
    expect(android, contains('noBackupFilesDir'));
    expect(android, contains('ACTION_OPEN_DOCUMENT'));
    expect(android, contains('ACTION_CREATE_DOCUMENT'));
    expect(android, contains('Executors.newSingleThreadExecutor'));
    expect(android, contains('OsConstants.O_NOFOLLOW'));
    expect(android, isNot(contains('OsConstants.O_DIRECTORY')));
    expect(android, contains('OsConstants.O_NONBLOCK'));
    expect(
      android,
      contains('require(OsConstants.S_ISDIR(Os.fstat(parentFd).st_mode))'),
    );
    expect(android, contains('Os.fsync'));
    expect(android, contains('DocumentsContract.deleteDocument'));
    expect(android, contains('target?.delete()'));
    expect(android, contains('file.name.endsWith(".hajnalbak")'));
    expect(android, isNot(contains('takePersistableUriPermission')));
    expect(ios, contains('isExcludedFromBackup = true'));
    expect(ios, contains('UIDocumentPickerViewController'));
    expect(ios, contains('startAccessingSecurityScopedResource'));
    expect(ios, contains('DispatchQueue(label:'));
    expect(ios, contains('O_NOFOLLOW'));
    expect(ios, contains('fsync('));
    expect(ios, contains('NSFileCoordinator'));
    expect(ios, contains('removeItem(at: target)'));
    final activity = File(
      'android/app/src/main/kotlin/hu/elizerpist/hajnal/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, contains('setRecentsScreenshotEnabled(false)'));
    expect(
      activity,
      contains('window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)'),
    );
    expect(activity, contains('backupFiles.onActivityResult'));
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('android:allowBackup="false"'));
    expect(
      manifest,
      isNot(
        matches(
          r'android.permission.(READ_EXTERNAL_STORAGE|WRITE_EXTERNAL_STORAGE|MANAGE_EXTERNAL_STORAGE)',
        ),
      ),
    );
    expect(
      File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync(),
      contains('BackupFiles.swift in Sources'),
    );
  });
}
