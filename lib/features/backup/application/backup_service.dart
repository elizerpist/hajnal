import 'dart:typed_data';
import 'backup_ports.dart';
import '../domain/backup_pin.dart';

/// Single owner of snapshot/export, staged replacement and restart recovery.
class BackupService {
  BackupService({
    required this.archive,
    required this.snapshots,
    required this.files,
    required this.keys,
    required this.workspace,
    required this.runtime,
  });
  final BackupArchive archive;
  final BackupSnapshots snapshots;
  final BackupFiles files;
  final BackupKeyStore keys;
  final BackupWorkspace workspace;
  final BackupRuntime runtime;
  bool _running = false;
  String? _selected, _job;
  BackupSummary? prepared;

  Future<T> _single<T>(Future<T> Function() action) async {
    if (_running) throw const BackupProblem(BackupFailure.busy);
    _running = true;
    try {
      return await action();
    } catch (error) {
      if (error is BackupProblem) rethrow;
      throw const BackupProblem(BackupFailure.storage);
    } finally {
      _running = false;
    }
  }

  Future<void> _space({int input = 0}) async {
    final old = await snapshots.estimateBytes();
    if (await files.availableBytes() < old * 3 + input * 2 + 64 * 1024 * 1024) {
      throw const BackupProblem(BackupFailure.insufficientSpace);
    }
  }

  Future<void> _durable(String file, String job) async {
    await files.syncPath(file);
    await files.syncPath(workspace.jobDirectory(job), directory: true);
  }

  Future<String?> pickImport() => _single(() async {
    await _cancel();
    _selected = await files.pickBackup();
    return _selected;
  });

  Future<BackupSummary> inspect(String pin) => _single(() async {
    if (!validBackupPin(pin)) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    final selected = _selected;
    if (selected == null) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    final job = await workspace.createJob();
    _job = job;
    try {
      await _space(input: await workspace.fileBytes(selected));
      final extracted = await archive.decrypt(
        selected,
        workspace.path(job, 'staged'),
        pin: pin,
      );
      if (!extracted.summary.portable) {
        throw const BackupProblem(BackupFailure.invalidPackage);
      }
      final actual = await snapshots.validate(
        extracted.directory,
        portable: true,
      );
      prepared = BackupSummary(
        createdAt: extracted.summary.createdAt,
        schemaVersion: actual.schemaVersion,
        counts: actual.counts,
        totalBytes: actual.totalBytes,
        portable: true,
      );
      await workspace.writeJournal(RestoreJournal(job, 'staged'));
      await workspace.deleteImport(selected);
      _selected = null;
      return prepared!;
    } catch (_) {
      await _cancel();
      rethrow;
    }
  });

  Future<void> cancel() => _single(_cancel);
  Future<void> _cancel() async {
    final journal = await workspace.readJournal();
    if (journal != null && journal.phase != 'staged') {
      throw const BackupProblem(BackupFailure.interrupted);
    }
    if (journal != null) await workspace.clearJournal();
    final job = _job;
    if (job != null) await workspace.deleteJob(job);
    final selected = _selected;
    if (selected != null) await workspace.deleteImport(selected);
    _job = null;
    _selected = null;
    prepared = null;
  }

  Future<bool> export(String pin) => _single(() async {
    if (!validBackupPin(pin)) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    await _cancel();
    await _space();
    final job = await workspace.createJob();
    var closed = false;
    try {
      closed = true;
      await runtime.quiesce();
      final source = await snapshots.snapshot(
        workspace.path(job, 'snapshot'),
        portable: true,
      );
      final output = workspace.path(job, 'export.hajnalbak');
      await archive.encrypt(source, output, pin: pin);
      await _durable(output, job);
      closed = false;
      await runtime.reopen();
      return await files.saveBackup(output);
    } finally {
      try {
        if (closed) await runtime.reopen();
      } finally {
        await workspace.deleteJob(job);
      }
    }
  });

  Future<void> restore() => _single(() async {
    final job = _job;
    if (job == null || prepared == null) {
      throw const BackupProblem(BackupFailure.invalidPackage);
    }
    var quiesced = false, committed = false;
    Uint8List? key;
    try {
      await _space(input: prepared!.totalBytes);
      quiesced = true;
      await runtime.quiesce();
      await snapshots.validate(workspace.path(job, 'staged'), portable: true);
      key = await keys.rollbackKey();
      final previous = await snapshots.snapshot(
        workspace.path(job, 'previous'),
        portable: false,
      );
      final rollback = workspace.path(job, 'rollback.hajnalbak');
      await archive.encrypt(previous, rollback, key: key);
      await _durable(rollback, job);
      final verified = await archive.decrypt(
        rollback,
        workspace.path(job, 'verified'),
        key: key,
      );
      await snapshots.validate(verified.directory, portable: false);
      await workspace.writeJournal(RestoreJournal(job, 'rollback-verified'));
      await snapshots.keepTargetLocalState(workspace.path(job, 'staged'));
      await snapshots.validate(workspace.path(job, 'staged'), portable: false);
      await _space(input: prepared!.totalBytes);
      await workspace.writeJournal(RestoreJournal(job, 'prepared'));
      await snapshots.replace(workspace.path(job, 'staged'));
      await workspace.writeJournal(RestoreJournal(job, 'files-replaced'));
      await snapshots.validateCurrent();
      await runtime.reopen();
      await snapshots.validateCurrent();
      await workspace.writeJournal(RestoreJournal(job, 'reopened-valid'));
      committed = true;
      await workspace.clearJournal();
      await workspace.deleteJob(job);
      _job = null;
      prepared = null;
    } catch (error) {
      if (!quiesced) rethrow;
      if (!committed) {
        // A possibly opened new instance must close before rollback replaces files.
        await runtime.quiesce();
        await _recover();
        await runtime.reopen();
        await snapshots.validateCurrent();
        await _completeRecovery();
        _job = null;
        prepared = null;
      }
      if (error is BackupProblem) rethrow;
      throw const BackupProblem(BackupFailure.interrupted);
    } finally {
      if (key != null) key.fillRange(0, key.length, 0);
    }
  });

  Future<void> recover() => _single(_recover);
  Future<bool> hasPendingRecovery() async =>
      await workspace.readJournal() != null;
  Future<void> resumeRecovery() => _single(() async {
    await runtime.quiesce();
    await _recover();
    await runtime.reopen();
    await _completeRecovery();
  });
  Future<void> _recover() async {
    final journal = await workspace.readJournal();
    if (journal == null) {
      await workspace.cleanAbandoned();
      return;
    }
    final job = journal.job;
    await workspace.cleanAbandoned(keepJob: job);
    if (journal.phase == 'reopened-valid') {
      try {
        await snapshots.validateCurrent();
      } catch (_) {
        await _rollback(job);
        await workspace.writeJournal(RestoreJournal(job, 'recovered'));
      }
    } else if (journal.phase == 'prepared' ||
        journal.phase == 'files-replaced' ||
        journal.phase == 'recovered') {
      await _rollback(job);
      await workspace.writeJournal(RestoreJournal(job, 'recovered'));
      return;
    } else if (journal.phase == 'rollback-verified') {
      await snapshots.validateCurrent();
      await workspace.writeJournal(RestoreJournal(job, 'recovered'));
      return;
    }
    if (journal.phase == 'reopened-valid') return;
    await workspace.clearJournal();
    await workspace.deleteJob(job);
  }

  /// Called only after a failed startup has closed every opened service.
  Future<void> recoverAfterOpenFailure() => _single(() async {
    final journal = await workspace.readJournal();
    if (journal == null) return;
    await _rollback(journal.job);
    await workspace.writeJournal(RestoreJournal(journal.job, 'recovered'));
  });

  Future<void> completeRecovery() => _single(_completeRecovery);
  Future<void> _completeRecovery() async {
    final journal = await workspace.readJournal();
    if (journal == null) return;
    if (journal.phase != 'recovered' && journal.phase != 'reopened-valid') {
      throw const BackupProblem(BackupFailure.interrupted);
    }
    await snapshots.validateCurrent();
    await workspace.clearJournal();
    await workspace.deleteJob(journal.job);
  }

  Future<void> _rollback(String job) async {
    final key = await keys.existingRollbackKey();
    if (key == null) throw const BackupProblem(BackupFailure.interrupted);
    try {
      // Repeated recovery uses a fresh verified target; it never trusts an earlier partial extraction.
      final recoveryJob = await workspace.createJob();
      try {
        final recovered = await archive.decrypt(
          workspace.path(job, 'rollback.hajnalbak'),
          workspace.path(recoveryJob, 'recovered'),
          key: key,
        );
        await snapshots.validate(recovered.directory, portable: false);
        await snapshots.replace(recovered.directory);
        await snapshots.validateCurrent();
      } finally {
        await workspace.deleteJob(recoveryJob);
      }
    } finally {
      key.fillRange(0, key.length, 0);
    }
  }
}
