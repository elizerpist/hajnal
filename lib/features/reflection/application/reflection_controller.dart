import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/editor/application/draft_saver.dart';
import 'reflection_store.dart';

class ReflectionController extends ChangeNotifier {
  ReflectionController(this._store) {
    _saver = DraftSaver<ReflectionEntry>(
      _store.saveDraft,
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
  final ReflectionStore _store;
  late final DraftSaver<ReflectionEntry> _saver;
  ReflectionEntry? _entry;
  Object? _error;
  int _step = 0;
  bool _saving = false;
  bool _disposed = false;
  ReflectionEntry? get entry => _entry;
  Object? get error => _error;
  int get step => _step;
  bool get saving => _saving;
  Future<void> get idle async {
    await _saver.flush();
  }

  Future<bool> flush() => _saver.flush();
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> open(int periodId, DateTime date) async {
    try {
      _entry = await _store.open(periodId, date);
    } catch (e) {
      _error = e;
    }
    _notify();
  }

  Future<void> openById(int id) async {
    try {
      _entry = await _store.openById(id);
    } catch (e) {
      _error = e;
    }
    _notify();
  }

  void update(ReflectionEntry value) {
    if (saving) return;
    _entry = value;
    _saver.schedule(value);
    _notify();
  }

  void move(int delta) {
    final maxStep = entry?.snapshot == null ? 1 : 2;
    _step = (step + delta).clamp(0, maxStep);
    _notify();
  }

  Future<bool> finish() async {
    if (saving || entry == null) return false;
    _saving = true;
    _error = null;
    _notify();
    try {
      if (!await _saver.flush()) return false;
      await _store.finish(entry!);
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
    unawaited(_saver.flush());
    _saver.dispose();
    super.dispose();
  }
}
