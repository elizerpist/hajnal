import 'dart:typed_data';

class BackupSummary {
  BackupSummary({
    required this.createdAt,
    required this.schemaVersion,
    required Map<String, int> counts,
    required this.totalBytes,
    required this.portable,
  }) : counts = Map.unmodifiable(counts);
  final DateTime createdAt;
  final int schemaVersion, totalBytes;
  final Map<String, int> counts;
  final bool portable;
}

class BackupSnapshot {
  BackupSnapshot({
    required this.directory,
    required List<String> files,
    required this.summary,
  }) : files = List.unmodifiable(files);
  final String directory;
  final List<String> files;
  final BackupSummary summary;
}

enum BackupFailure {
  invalidPackage,
  unsupportedVersion,
  insufficientSpace,
  interrupted,
  storage,
  busy,
}

class BackupProblem implements Exception {
  const BackupProblem(this.failure);
  final BackupFailure failure;
  String get message => switch (failure) {
    BackupFailure.invalidPackage =>
      'A mentés nem nyitható meg. Ellenőrizd a PIN-t és a fájlt.',
    BackupFailure.unsupportedVersion =>
      'Ez a mentési verzió még nem támogatott.',
    BackupFailure.insufficientSpace =>
      'Nincs elég szabad hely a biztonságos művelethez.',
    BackupFailure.interrupted =>
      'A mentés vagy csere megszakadt. Az eredeti adatok helyreállítása szükséges.',
    BackupFailure.storage => 'A fájlművelet nem sikerült. Próbáld újra.',
    BackupFailure.busy => 'Egy mentési művelet már folyamatban van.',
  };
  @override
  String toString() => message;
}

abstract interface class BackupArchive {
  Future<void> encrypt(
    BackupSnapshot source,
    String output, {
    String? pin,
    Uint8List? key,
  });
  Future<BackupSnapshot> decrypt(
    String source,
    String target, {
    String? pin,
    Uint8List? key,
  });
}

abstract interface class BackupSnapshots {
  Future<int> estimateBytes();
  Future<void> validateCurrent();
  Future<BackupSnapshot> snapshot(
    String outputDirectory, {
    required bool portable,
  });
  Future<BackupSummary> validate(String directory, {required bool portable});
  Future<void> keepTargetLocalState(String stagedDirectory);
  Future<void> replace(String sourceDirectory);
}

abstract interface class BackupFiles {
  Future<String> privateRoot();
  Future<int> availableBytes();
  Future<String?> pickBackup();
  Future<bool> saveBackup(String completeEncryptedPath);

  /// Durably flushes the path and its immediate parent directory.
  Future<void> syncPath(String path, {bool directory = false});
}

abstract interface class BackupKeyStore {
  Future<Uint8List> rollbackKey();
  Future<Uint8List?> existingRollbackKey();
  Future<void> clear();
}

abstract interface class BackupRuntime {
  Future<void> quiesce();
  Future<void> reopen();
}

class RestoreJournal {
  const RestoreJournal(this.job, this.phase);
  final String job, phase;
}

abstract interface class BackupWorkspace {
  Future<String> createJob();
  String jobDirectory(String job);
  String path(String job, String name);
  Future<RestoreJournal?> readJournal();
  Future<void> writeJournal(RestoreJournal journal);
  Future<void> clearJournal();
  Future<void> deleteJob(String job);
  Future<void> cleanAbandoned({String? keepJob});
  Future<void> erase();
  Future<int> fileBytes(String path);
  Future<void> deleteImport(String path);
}
