import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/editor/application/draft_saver.dart';
import '../../../core/lifecycle/operation_tracker.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../../../core/voice/application/voice_ports.dart';
import 'reflection_store.dart';

enum ReflectionFocusMode {
  morph('Átalakuló'),
  fixedHeader('Fix fejléc'),
  slideUp('Felcsúszó');

  const ReflectionFocusMode(this.label);
  final String label;
}

// UI choices survive closing/reopening a writing in this app session.
class ReflectionFocusPreferences {
  final _modes = <int, ReflectionFocusMode>{};
  ReflectionFocusMode read(int id) => _modes[id] ?? ReflectionFocusMode.morph;
  void write(int id, ReflectionFocusMode mode) => _modes[id] = mode;
}

class ReflectionController extends ChangeNotifier {
  ReflectionController(
    this._store, {
    this.voice,
    ReflectionFocusPreferences? focusPreferences,
  }) : _focusPreferences = focusPreferences ?? ReflectionFocusPreferences() {
    _saver = DraftSaver<ReflectionEntry>(
      (value) async {
        _writingDraft = true;
        _notify();
        try {
          await _store.saveDraft(value);
        } finally {
          _writingDraft = false;
          _notify();
        }
      },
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
  final ReflectionFocusPreferences _focusPreferences;
  final VoiceCoordinator? voice;
  late final DraftSaver<ReflectionEntry> _saver;
  ReflectionEntry? _entry;
  Object? _error;
  Object? _practiceError;
  int _step = 0;
  ReflectionFocusMode _focusMode = ReflectionFocusMode.morph;
  ReflectionFocusMode get focusMode => _focusMode;
  void cycleFocusMode() {
    _focusMode = ReflectionFocusMode
        .values[(_focusMode.index + 1) % ReflectionFocusMode.values.length];
    if (_entry != null) _focusPreferences.write(_entry!.id, _focusMode);
    _notify();
  }

  bool _saving = false;
  bool _writingDraft = false;
  bool _changingStep = false;
  final Set<int> _visitedSteps = {0};
  bool _disposed = false;
  final _operations = OperationTracker();
  ReflectionEntry? get entry => _entry;
  Object? get error => _error;
  Object? get practiceError => _practiceError;
  int get step => _step;
  bool get saving => _saving;
  bool get navigating => _changingStep;
  Set<int> get visitedSteps => Set.unmodifiable(_visitedSteps);
  bool get navigationBlocked =>
      saving ||
      _writingDraft ||
      _changingStep ||
      voice?.recording == true ||
      voice?.busy == true;
  Future<void> get idle async {
    await _saver.flush();
  }

  Future<void> close() async {
    await _operations.close();
    await _saver.flush();
  }

  Future<bool> flush() => _saver.flush();
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> open(int periodId, DateTime date) async {
    try {
      _entry = await _store.open(periodId, date);
      _focusMode = _focusPreferences.read(_entry!.id);
      await voice?.recover();
    } catch (e) {
      _error = e;
    }
    _notify();
  }

  Future<void> openById(int id) async {
    try {
      _entry = await _store.openById(id);
      _focusMode = _focusPreferences.read(_entry!.id);
      await voice?.recover();
    } catch (e) {
      _error = e;
    }
    _notify();
  }

  void update(ReflectionEntry value) {
    if (saving || _operations.closed) return;
    _entry = value;
    _saver.schedule(value);
    _notify();
  }

  void move(int delta) {
    if (navigationBlocked || _operations.closed || entry == null) return;
    final next = (step + delta).clamp(0, 2);
    if (next == step) return;
    _setStep(next);
  }

  void _setStep(int next) {
    _step = next;
    _visitedSteps.add(next);
    _notify();
  }

  Future<bool> navigateTo(int index) async {
    if (index == step) return true;
    if (navigationBlocked ||
        _operations.closed ||
        entry == null ||
        index < 0 ||
        index > 2) {
      return false;
    }
    _practiceError = null;
    _changingStep = true;
    _notify();
    try {
      if (!await flush() ||
          _operations.closed ||
          voice?.recording == true ||
          voice?.busy == true) {
        return false;
      }
      if (index == 2 &&
          !entry!.completed &&
          entry!.observation == null &&
          entry!.note.trim().isEmpty) {
        try {
          final refreshed = await _store.openById(entry!.id);
          if (_operations.closed) return false;
          _entry = entry!.copyWith(
            snapshot: refreshed.snapshot,
            clearSnapshot: refreshed.snapshot == null,
          );
        } catch (e) {
          _practiceError = e;
          return false;
        }
      }
      _setStep(index);
      return true;
    } finally {
      _changingStep = false;
      _notify();
    }
  }

  Future<void> startVoice() async {
    if (entry != null && !saving && !_changingStep && !_operations.closed) {
      await voice?.startFor(VoiceOwner.reflection(entry!.id));
    }
  }

  Future<void> playVoice(String id) async => voice?.play(id);
  Future<void> recoverVoice() async => voice?.recover();
  Future<void> stopVoice() async => voice?.stop();
  Future<void> interruptVoice() async => voice?.interrupt();
  Future<bool> renameVoice(String id, String title) async {
    if (saving ||
        _changingStep ||
        entry == null ||
        voice == null ||
        voice!.recording ||
        voice!.busy ||
        _operations.closed) {
      return false;
    }
    return _operations.run(() async {
      _saving = true;
      _error = null;
      _notify();
      try {
        if (!await flush()) return false;
        return await voice!.renameFor(
          id,
          VoiceOwner.reflection(entry!.id),
          title,
        );
      } catch (e) {
        _error = e;
        return false;
      } finally {
        _saving = false;
        _notify();
      }
    });
  }

  Future<bool> deleteVoice(String id) async {
    if (saving ||
        _changingStep ||
        entry == null ||
        voice == null ||
        _operations.closed) {
      return false;
    }
    return _operations.run(() async {
      _saving = true;
      _error = null;
      _notify();
      try {
        if (!await flush()) return false;
        final completed = await voice!.removeFor(
          id,
          VoiceOwner.reflection(entry!.id),
        );
        _entry = entry!.copyWith(completed: completed);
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

  Future<bool> finish() async {
    if (saving ||
        _operations.closed ||
        entry == null ||
        voice?.recording == true ||
        voice?.busy == true) {
      return false;
    }
    return _operations.run(() async {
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
    });
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_saver.flush());
    _saver.dispose();
    super.dispose();
  }
}
