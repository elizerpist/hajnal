import '../domain/practice_answer_rules.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/editor/application/draft_saver.dart';
import '../../../core/lifecycle/operation_tracker.dart';
import 'practice_entry_store.dart';
export 'practice_entry_store.dart';

/// Editing an existing practice never opens a wizard or consults today's card.
class PracticeEntryController extends ChangeNotifier {
  PracticeEntryController(this._store) {
    _saver = DraftSaver<PracticeEntry>(
      _store.saveDraft,
      onError: (value) {
        _error = value;
        _notify();
      },
      onSaved: () {
        _error = null;
        _notify();
      },
    );
  }
  final PracticeEntryStore _store;
  late final DraftSaver<PracticeEntry> _saver;
  final _operations = OperationTracker();
  PracticeEntry? _entry;
  Object? _error;
  bool _saving = false, _disposed = false;
  PracticeEntry? get entry => _entry;
  Object? get error => _error;
  bool get saving => _saving;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> openById(int id) async {
    try {
      final value = await _store.openById(id);
      if (!_operations.closed) {
        _entry = value;
        _error = null;
      }
    } catch (e) {
      _error = e;
    }
    _notify();
  }

  void update(PracticeEntry value) {
    if (_operations.closed || _saving || value.id != _entry?.id) {
      return;
    }
    final current = _entry!;
    _entry = current.copyWith(
      note: value.note,
      noteDocument: value.noteDocument,
      title: value.title,
      clearTitle: value.title == null,
    );
    _saver.schedule(_entry!);
    _notify();
  }

  Future<bool> flush() => _saver.flush();
  Future<bool> save() async {
    if (_operations.closed || _saving || _entry == null) {
      return false;
    }
    return _operations.run(() async {
      _saving = true;
      _notify();
      try {
        if (!await flush()) {
          return false;
        }
        if (!practiceAnswerCompletionAllowed(_entry!.answer, _entry!.note)) {
          throw const PracticeAnswerRequired();
        }
        await _store.save(_entry!);
        _error = null;
        return true;
      } catch (e) {
        _error = e;
        return false;
      } finally {
        _saving = false;
        _notify();
      }
    });
  }

  Future<void> close() async {
    await _operations.close();
    if (!await flush()) {
      throw _error ??
          StateError('A gyakorlat piszkozatát nem sikerült menteni.');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(flush());
    _saver.dispose();
    super.dispose();
  }
}
