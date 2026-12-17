import '../domain/practice_answer_rules.dart';
import '../../../core/editor/application/writing_focus_preferences.dart';
export '../../../core/editor/application/writing_focus_preferences.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/editor/application/draft_saver.dart';
import '../../../core/lifecycle/operation_tracker.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../../../core/voice/application/voice_ports.dart';
import 'reflection_store.dart';
import '../../practice/application/practice_store.dart';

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
    _practiceSaver = DraftSaver<ReflectionPracticeAnswer>(
      (answer) async {
        _writingPractice = true;
        _notify();
        try {
          await _store.savePracticeAnswer(answer.reflectionId, answer);
        } finally {
          _writingPractice = false;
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
  late final DraftSaver<ReflectionPracticeAnswer> _practiceSaver;
  ReflectionPracticeView? _practiceView;
  ReflectionPracticeAnswer? _practiceAnswer;
  ReflectionPracticeView? get practiceView => _practiceView;
  ReflectionPracticeAnswer? get practiceAnswer => _practiceAnswer;
  bool get practiceCompletionAllowed => practiceAnswerCompletionAllowed(
    _practiceAnswer?.observation,
    _practiceAnswer?.note ?? '',
  );
  bool _writingPractice = false;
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
  // Trace bits: save, draft, practice, step, recording, voice operation.
  int get navigationBlockReasons =>
      (saving ? 1 : 0) |
      (_writingDraft ? 2 : 0) |
      (_writingPractice ? 4 : 0) |
      (_changingStep ? 8 : 0) |
      (voice?.recording == true ? 16 : 0) |
      (voice?.busy == true ? 32 : 0);
  bool get navigationBlocked => navigationBlockReasons != 0;
  Future<void> get idle async {
    await flush();
  }

  Future<void> close() async {
    await _operations.close();
    await flush();
  }

  Future<bool> flush() async {
    if (!await _saver.flush()) {
      return false;
    }
    return _practiceSaver.flush();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _historicalEditor = false;
  Future<void> open(int periodId, DateTime date) async {
    _historicalEditor = false;
    try {
      _entry = await _store.open(periodId, date);
      _focusMode = _focusPreferences.read(_entry!.id);
      await _loadPractice();
      await voice?.recover();
    } catch (e) {
      _error = e;
    }
    _notify();
  }

  Future<void> openById(int id) async {
    _historicalEditor = true;
    try {
      _entry = await _store.openById(id);
      _focusMode = _focusPreferences.read(_entry!.id);
      await _loadPractice();
      await voice?.recover();
    } catch (e) {
      _error = e;
    }
    _notify();
  }

  Future<void> _loadPractice() async {
    final id = entry!.id;
    try {
      var view = await _store.loadPractice(id);
      if (_operations.closed || entry?.id != id) {
        return;
      }
      final selectionStore = _store;
      if (!_historicalEditor &&
          view.live &&
          view.selectedCardId == null &&
          view.activeCard != null &&
          selectionStore is ReflectionPracticeSelectionStore) {
        await (selectionStore as ReflectionPracticeSelectionStore)
            .selectPractice(id, view.activeCard!);
        view = await _store.loadPractice(id);
      }
      if (_operations.closed || entry?.id != id) {
        return;
      }
      _practiceView = view;
      final selected =
          view.selectedCardId ??
          (view.live
              ? view.activeCard?.id
              : view.answers.isEmpty
              ? null
              : view.answers.first.cardId);
      final matches = view.cards.where((c) => c.id == selected);
      final card = matches.isNotEmpty
          ? matches.single
          : view.activeCard?.id == selected
          ? view.activeCard
          : null;
      _practiceAnswer = null;
      final saved = view.answers.where((a) => a.cardId == selected);
      if ((view.live && card != null) || saved.isNotEmpty) {
        _practiceAnswer = saved.isEmpty
            ? ReflectionPracticeAnswer(
                reflectionId: id,
                cardId: card!.id,
                title: card.title,
                cardText: card.text,
              )
            : saved.single;
      }
      _practiceError = null;
    } catch (e) {
      _practiceView = null;
      _practiceAnswer = null;
      _practiceError = e;
    }
    _notify();
  }

  Future<void> reloadPractice() async {
    if (navigationBlocked || _operations.closed || entry == null) {
      return;
    }
    _changingStep = true;
    _notify();
    try {
      if (await flush() && !_operations.closed) {
        await _loadPractice();
      }
    } finally {
      _changingStep = false;
      _notify();
    }
  }

  Future<bool> selectPractice(PracticeCard card) async {
    if (navigationBlocked ||
        _operations.closed ||
        entry == null ||
        _practiceView?.live != true) {
      return false;
    }
    final store = _store;
    if (store is! ReflectionPracticeSelectionStore) {
      return false;
    }
    _changingStep = true;
    _notify();
    try {
      if (!await flush() || _operations.closed) {
        return false;
      }
      await (store as ReflectionPracticeSelectionStore).selectPractice(
        entry!.id,
        card,
      );
      await _loadPractice();
      return true;
    } catch (e) {
      _practiceError = e;
      return false;
    } finally {
      _changingStep = false;
      _notify();
    }
  }

  void updatePractice(ReflectionPracticeAnswer value) {
    if (saving ||
        _operations.closed ||
        _practiceView?.live != true ||
        value.reflectionId != entry?.id ||
        value.cardId != _practiceAnswer?.cardId) {
      return;
    }
    _practiceAnswer = value;
    if (practiceCompletionAllowed) {
      if (_practiceError is PracticeAnswerRequired) _practiceError = null;
      if (_error is PracticeAnswerRequired) _error = null;
    }
    final view = _practiceView!;
    _practiceView = ReflectionPracticeView(
      live: view.live,
      activeCard: view.activeCard,
      selectedCardId: view.selectedCardId,
      cards: view.cards,
      answers: List.unmodifiable([
        ...view.answers.where((a) => a.cardId != value.cardId),
        value,
      ]),
    );
    _practiceSaver.schedule(value);
    _notify();
  }

  void update(ReflectionEntry value) {
    if (saving || _operations.closed) {
      return;
    }
    _entry = value;
    _saver.schedule(value);
    _notify();
  }

  void move(int delta) {
    if (navigationBlocked || _operations.closed || entry == null) {
      return;
    }
    final next = (step + delta).clamp(0, 2);
    if (next == step) {
      return;
    }
    _setStep(next);
  }

  void _setStep(int next) {
    _step = next;
    _visitedSteps.add(next);
    _notify();
  }

  Future<bool> navigateTo(int index) async {
    if (index == step) {
      return true;
    }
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
      if (index == 2) {
        await _loadPractice();
      }
      if (_operations.closed) {
        return false;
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
        if (!await flush()) {
          return false;
        }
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
        if (!await flush()) {
          return false;
        }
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

  Future<bool> saveWriting() => _finish(writingOnly: true);
  Future<bool> finish() => _finish(writingOnly: false);
  Future<bool> _finish({required bool writingOnly}) async {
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
        if (!await flush()) {
          return false;
        }
        if (!writingOnly && !practiceCompletionAllowed) {
          throw const PracticeAnswerRequired();
        }
        final store = _store;
        if (writingOnly && store is ReflectionWritingStore) {
          await (store as ReflectionWritingStore).saveWriting(entry!);
        } else {
          await store.finish(entry!);
        }
        return true;
      } catch (e) {
        if (e is PracticeAnswerRequired) _practiceError = e;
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
    unawaited(flush());
    _saver.dispose();
    _practiceSaver.dispose();
    super.dispose();
  }
}
