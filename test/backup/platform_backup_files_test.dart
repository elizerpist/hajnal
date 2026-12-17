import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/backup/application/backup_ports.dart';
import 'package:hajnal/features/backup/data/native_backup_files.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('hu.elizerpist.hajnal/backup');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final files = ChannelBackupFiles();
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'delegates file operations and preserves chooser cancellation',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'privateRoot' => '/private/backup',
          'availableBytes' => 4294967296,
          'saveBackup' => false,
          _ => null,
        };
      });
      expect(await files.privateRoot(), '/private/backup');
      expect(await files.availableBytes(), 4294967296);
      expect(await files.pickBackup(), isNull);
      expect(
        await files.saveBackup('/private/backup/export.hajnalbak'),
        isFalse,
      );
      await files.syncPath('/private/backup', directory: true);
      expect(calls.map((call) => call.method), [
        'privateRoot',
        'availableBytes',
        'pickBackup',
        'saveBackup',
        'syncPath',
      ]);
      expect(calls[3].arguments, {'path': '/private/backup/export.hajnalbak'});
      expect(calls[4].arguments, {
        'path': '/private/backup',
        'directory': true,
      });
    },
  );

  test(
    'returns an imported private path and completed export result',
    () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'pickBackup'
            ? '/private/backup/import-random.hajnalbak'
            : true,
      );
      expect(
        await files.pickBackup(),
        '/private/backup/import-random.hajnalbak',
      );
      expect(
        await files.saveBackup('/private/backup/export.hajnalbak'),
        isTrue,
      );
    },
  );

  for (final code in ['space', 'storage', 'busy']) {
    test('maps $code without leaking native paths or diagnostics', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(
          code: code,
          message: '/personal/secret',
          details: 'secret',
        ),
      );
      await expectLater(
        files.pickBackup(),
        throwsA(
          isA<BackupProblem>()
              .having((error) => error.failure, 'failure', switch (code) {
                'space' => BackupFailure.insufficientSpace,
                'busy' => BackupFailure.busy,
                _ => BackupFailure.storage,
              })
              .having(
                (error) => error.toString(),
                'message',
                isNot(contains('secret')),
              ),
        ),
      );
    });
  }

  test('rejects malformed or unavailable native responses', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => -1);
    await expectLater(files.availableBytes(), throwsA(isA<BackupProblem>()));
    messenger.setMockMethodCallHandler(channel, (_) async => '');
    await expectLater(files.privateRoot(), throwsA(isA<BackupProblem>()));
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw MissingPluginException(),
    );
    await expectLater(files.pickBackup(), throwsA(isA<BackupProblem>()));
  });
}
