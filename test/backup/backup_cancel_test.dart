import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/backup/application/backup_controller.dart';
import 'package:hajnal/features/backup/application/backup_ports.dart';
import 'package:hajnal/features/backup/application/backup_service.dart';
import 'backup_service_test.dart'
    show Workspace, Snapshots, Archive, Files, Keys, Runtime;

class PausedArchive extends Archive {
  final entered = Completer<void>();
  final resume = Completer<void>();
  @override
  Future<BackupSnapshot> decrypt(
    String source,
    String target, {
    String? pin,
    Uint8List? key,
  }) async {
    entered.complete();
    await resume.future;
    return super.decrypt(source, target, pin: pin, key: key);
  }
}

void main() {
  test(
    'cancel during read-only verification cleans staging and never publishes preview',
    () async {
      final archive = PausedArchive();
      final workspace = Workspace();
      final snapshots = Snapshots();
      final runtime = Runtime();
      final controller = BackupController(
        BackupService(
          archive: archive,
          snapshots: snapshots,
          files: Files(),
          keys: Keys(),
          workspace: workspace,
          runtime: runtime,
        ),
      );
      await controller.pickImport();
      final checking = controller.inspect('001234');
      await archive.entered.future;
      expect(controller.busy, isTrue);
      await controller.cancel();
      archive.resume.complete();
      await checking;
      expect(controller.step, BackupStep.home);
      expect(controller.summary, isNull);
      expect(workspace.journal, isNull);
      expect(workspace.deleted, isNotEmpty);
      expect(snapshots.writes, isEmpty);
      expect(runtime.closed, 0);
      controller.dispose();
    },
  );
}
