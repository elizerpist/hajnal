import 'package:flutter/foundation.dart';
import 'backup_ports.dart';
import 'backup_service.dart';
import '../domain/backup_pin.dart';

enum BackupStep {
  home,
  exportPin,
  importPin,
  preview,
  working,
  success,
  failure,
}

class BackupController extends ChangeNotifier {
  BackupController(this.service);
  final BackupService service;
  BackupStep _step = BackupStep.home;
  BackupSummary? _summary;
  String? _message;
  bool _busy = false, _disposed = false;
  bool _cancellable = false, _cancelRequested = false;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  BackupStep get step => _step;
  BackupSummary? get summary => _summary;
  String? get message => _message;
  bool get busy => _busy;
  bool get canCancel => _cancellable && !_cancelRequested;

  static bool validPin(String pin) => validBackupPin(pin);

  void beginExport() {
    if (_busy) return;
    _message = null;
    _step = BackupStep.exportPin;
    notifyListeners();
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool cancellable = false,
  }) async {
    if (_busy) return;
    _busy = true;
    _cancellable = cancellable;
    _cancelRequested = false;
    _step = BackupStep.working;
    _message = null;
    notifyListeners();
    try {
      await action();
      if (_cancelRequested) {
        _step = BackupStep.working;
        await service.cancel();
        _summary = null;
        _message = 'A műveletet megszakítottad.';
        _step = BackupStep.home;
      }
    } catch (error) {
      _message = error is BackupProblem
          ? error.message
          : const BackupProblem(BackupFailure.storage).message;
      _step = BackupStep.failure;
    } finally {
      _busy = false;
      _cancellable = false;
      _cancelRequested = false;
      notifyListeners();
    }
  }

  Future<void> pickImport() => _run(() async {
    _step = await service.pickImport() == null
        ? BackupStep.home
        : BackupStep.importPin;
  }, cancellable: true);

  Future<void> export(String pin, String confirmation) async {
    if (!validPin(pin) || pin != confirmation) {
      _message = 'Legalább 6 számjegyet adj meg; a két PIN egyezzen.';
      notifyListeners();
      return;
    }
    await _run(() async {
      final saved = await service.export(pin);
      _message = saved
          ? 'A titkosított mentés elkészült és átadásra került.'
          : 'A mentés átadását megszakítottad.';
      _step = BackupStep.success;
    });
  }

  Future<void> inspect(String pin) async {
    if (!validPin(pin)) {
      _message = 'A mentési PIN legalább 6 számjegyből áll.';
      notifyListeners();
      return;
    }
    await _run(() async {
      _summary = await service.inspect(pin);
      _step = BackupStep.preview;
    }, cancellable: true);
  }

  Future<void> restore() => _run(() async {
    await service.restore();
    _message = 'A visszaállítás sikerült.';
    _summary = null;
    _step = BackupStep.success;
  });

  Future<void> retryRecovery() => _run(() async {
    await service.resumeRecovery();
    _message = 'A helyreállítás sikerült.';
    _step = BackupStep.success;
  });

  Future<void> cancel() async {
    if (_busy) {
      if (canCancel) {
        _cancelRequested = true;
        _message = 'Megszakítás folyamatban…';
        notifyListeners();
      }
      return;
    }
    await _run(() async {
      await service.cancel();
      _summary = null;
      _step = BackupStep.home;
    });
  }
}
