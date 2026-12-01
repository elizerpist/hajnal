import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/editor/application/draft_saver.dart';
import '../domain/survival_session.dart';
import 'panic_store.dart';

class SurvivalController extends ChangeNotifier {
  SurvivalController(this._store, this._now) {
    _saver = DraftSaver<SurvivalSession>(
      _store.saveSession,
      onError: (error) {
        _error = error;
        _notify();
      },
      onSaved: () {
        _error = null;
        _notify();
      },
    );
  }
  final PanicStore _store;
  final DateTime Function() _now;
  SurvivalSession? _session;
  bool _loading = true;
  bool _resumed = false;
  bool _saving = false;
  Object? _error;
  SurvivalSession? get session => _session;
  bool get loading => _loading;
  bool get resumed => _resumed;
  bool get saving => _saving;
  Object? get error => _error;
  Timer? _timer;
  late final DraftSaver<SurvivalSession> _saver;
  bool _disposed = false;

  Duration get remaining => _session?.remaining(_now()) ?? Duration.zero;
  int get stopRemaining =>
      (30 - _now().difference(_session!.stepStartedAt).inSeconds).clamp(0, 30);
  bool get complete => _session?.reassessment == Reassessment.complete;
  bool get stillHard => _session?.reassessment == Reassessment.stillHard;
  bool get stronger => _session?.reassessment == Reassessment.stronger;
  Future<void> get idle async {
    await _saver.flush();
  }

  Future<bool> flush() => _saver.flush();
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> open() async {
    _loading = true;
    _error = null;
    _notify();
    try {
      _session = await _store.loadSession();
      if (_disposed) return;
      _resumed =
          _session != null && _session!.reassessment != Reassessment.complete;
      _session ??= SurvivalSession(startedAt: _now());
      if (!_resumed) {
        _session = SurvivalSession(startedAt: _now());
        _queue();
      }
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _notify());
    } catch (e) {
      _error = e;
    }
    _loading = false;
    _notify();
  }

  void _queue() => _saver.schedule(_session!);

  void update(SurvivalSession value) {
    if (_saving) return;
    _session = value;
    _queue();
    _notify();
  }

  void next() => update(
    _session!.copyWith(
      step: (_session!.step + 1).clamp(0, 6),
      reassessment: Reassessment.none,
      breathingPaused: false,
      stepStartedAt: _now(),
    ),
  );
  void previous() => update(
    _session!.copyWith(
      step: (_session!.step - 1).clamp(0, 6),
      reassessment: Reassessment.none,
      stepStartedAt: _now(),
    ),
  );
  void chooseWater(String value) {
    update(_session!.copyWith(water: value));
    next();
  }

  void chooseEnvironment(String value) {
    update(_session!.copyWith(environment: value));
    next();
  }

  void assess(Reassessment value) => update(
    _session!.copyWith(
      reassessment: value == Reassessment.relieved
          ? Reassessment.complete
          : value,
    ),
  );
  void markRelieved() => assess(Reassessment.relieved);
  void markStillHard() => assess(Reassessment.stillHard);
  void markStronger() => assess(Reassessment.stronger);
  void toggleBreathing() =>
      update(_session!.copyWith(breathingPaused: !_session!.breathingPaused));
  void waitAgain() =>
      update(_session!.copyWith(step: 5, reassessment: Reassessment.none));
  void dismissResume() {
    _resumed = false;
    _notify();
  }

  void restart() {
    _resumed = false;
    update(SurvivalSession(startedAt: _now()));
  }

  void setNote(String value, {String? document}) =>
      update(_session!.copyWith(note: value, noteDocument: document));
  void retrySave() {
    _error = null;
    unawaited(_saver.flush());
    _notify();
  }

  Future<bool> saveNote() async {
    if (_saving || _session!.note.trim().isEmpty) {
      return false;
    }
    _saving = true;
    _error = null;
    _notify();
    try {
      if (!await _saver.flush()) return false;
      final current = _session!;
      final id = await _store.saveNote(
        current.note,
        _now(),
        document: current.noteDocument,
        existingId: current.savedNoteId,
        session: current,
      );
      _session = current.copyWith(savedNoteId: id);
      return true;
    } catch (e) {
      _error = e;
      return false;
    } finally {
      _saving = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    unawaited(_saver.flush());
    _saver.dispose();
    super.dispose();
  }
}
