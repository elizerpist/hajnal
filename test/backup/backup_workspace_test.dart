import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/backup/application/backup_ports.dart';
import 'package:hajnal/features/backup/data/backup_workspace.dart';
import 'package:hajnal/features/backup/data/backup_key_store.dart';
import 'backup_restart_test.dart' show Secrets, DiskFiles;

void main() {
  test(
    'durable journal rejects malformed state and traversal without deleting evidence',
    () async {
      final dir = await Directory.systemTemp.createTemp('hajnal-journal-');
      addTearDown(() => dir.delete(recursive: true));
      final work = FileBackupWorkspace(
        dir.path,
        DiskFiles(dir.path, '${dir.path}/transfer.hajnalbak'),
      );
      final job = await work.createJob();
      await work.writeJournal(RestoreJournal(job, 'prepared'));
      expect((await work.readJournal())?.phase, 'prepared');
      expect(
        () => work.path('../escape', 'staged'),
        throwsA(isA<BackupProblem>()),
      );
      await File('${dir.path}/restore-journal.json').writeAsString(
        '{"version":1,"job":"../bad","phase":"prepared"}',
        flush: true,
      );
      await expectLater(work.readJournal(), throwsA(isA<BackupProblem>()));
      expect(await Directory(work.jobDirectory(job)).exists(), isTrue);
      await work.erase();
      expect(await dir.list().toList(), isEmpty);
    },
  );
  test(
    'device rollback secret persists independently and clear never removes app lock',
    () async {
      final store = Secrets();
      store.values['lock-local'] = 'keep';
      final first = DeviceBackupKeyStore(store);
      final bytes = await first.rollbackKey();
      final second = DeviceBackupKeyStore(store);
      final restored = await second.existingRollbackKey();
      expect(restored, bytes);
      expect(bytes.length, 32);
      await second.clear();
      expect(await first.existingRollbackKey(), isNull);
      expect(store.values['lock-local'], 'keep');
      bytes.fillRange(0, bytes.length, 0);
      restored!.fillRange(0, restored.length, 0);
    },
  );
}
