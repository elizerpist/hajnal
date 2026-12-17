import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/editor/application/draft_saver.dart';
import '../../../core/lifecycle/operation_tracker.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../../../core/voice/application/voice_ports.dart';
import '../domain/survival_session.dart';
import '../domain/survival_v2_station.dart';
import 'panic_store.dart';
import 'survival_variant.dart';

export 'survival_variant.dart';
export '../domain/survival_v2_station.dart';
export '../domain/survival_reassessment.dart';

class SurvivalController extends ChangeNotifier {
  SurvivalController(
    this._store,
    this._now, {
    this.onClosed,
    this.variant = SurvivalVariant.legacy,
    this.voice,
    this.editingPublished = false,
    this.editingRecovery = false,
  }) {
    _saver = DraftSaver<SurvivalSession>(
      (session) async {
        try {
          await _store.saveSession(session);
        } on PanicDraftConflict catch (error) {
          // Recovery or explicit deletion is durable. Keep the warning while
          // allowing the stale editor to close.
          _draftConflict = error;
          _error = error;
        }
      },
      onError: (error) {
        _error = error;
        _notify();
      },
      onSaved: () {
        _error = _draftConflict;
        _notify();
      },
    );
  }
  final PanicStore _store;
  final SurvivalVariant variant;
  final VoiceCoordinator? voice;
  final bool editingPublished;
  final bool editingRecovery;
  bool get editingNote => editingPublished || editingRecovery;
  final void Function(SurvivalController)? onClosed;
  final _operations = OperationTracker();
  Future<void>? _closing;
  final DateTime Function() _now;
  SurvivalSession? _session;
  bool _loading = true;
  bool _resumed = false;
  bool _saving = false;
  bool _changingStep = false;
  bool _preparingVoice = false;
  Object? _error;
  PanicDraftConflict? _draftConflict;
  SurvivalSession? get session => _session;
  bool get loading => _loading;
  bool get resumed => _resumed;
  bool get saving => _saving || _changingStep;
  bool get navigationBlocked =>
      saving ||
      _preparingVoice ||
      voice?.recording == true ||
      voice?.busy == true;
  int get stepCount => variant.stepCount;
  SurvivalV2Station get station =>
      SurvivalV2Station.fromStorage(_session!.step);

  Object? get error => _error;
  Timer? _timer;
  late final DraftSaver<SurvivalSession> _saver;
  bool _disposed = false;
  Future<void>? _opening;
  final _remaining = ValueNotifier<Duration>(Duration.zero);
  ValueListenable<Duration> get remainingListenable => _remaining;
  StreamSubscription<List<VoiceMemo>>? _memoSubscription;
  VoiceOwner? _watchedOwner;
  List<VoiceMemo> _memos = const [];
  List<VoiceMemo> get memos => _memos;
  VoiceOwner? get voiceOwner {
    final id = _session?.savedNoteId ?? _session?.draftNoteId;
    return id == null ? null : VoiceOwner.panic(id);
  }

  bool get hasNoteContent =>
      (_session?.note.trim().isNotEmpty ?? false) || _memos.isNotEmpty;

  // An existing audio owner may still be loading; never infer an empty draft.
  bool get requiresWritingChoice =>
      hasNoteContent ||
      (_session?.title?.trim().isNotEmpty ?? false) ||
      voiceOwner != null;

  Duration get remaining => _session?.remaining(_now()) ?? Duration.zero;
  int get stopRemaining =>
      (30 - _now().difference(_session!.stepStartedAt).inSeconds).clamp(0, 30);
  bool get complete => _session?.reassessment == Reassessment.complete;
  bool get stillHard => _session?.reassessment == Reassessment.stillHard;
  bool get stronger => _session?.reassessment == Reassessment.stronger;
  Future<void> get idle async {
    await flush();
  }

  Future<bool> flush() => _operations.closed
      ? close().then((_) => true)
      : _operations.run(_saver.flush);
  void _notify() {
    if (!_disposed && !_operations.closed) notifyListeners();
  }

  bool _opened = false;
  Future<void> open() {
    if (_operations.closed || _opened) {
      return Future.value();
    }
    final current = _opening;
    if (current != null) {
      return current;
    }
    final opening = _operations.run(() async {
      _loading = true;
      _error = null;
      _notify();
      try {
        final store = _store;
        final daily = store is PanicDailyStore && !editingNote;
        _session = daily
            ? await store.openDailySession(_now())
            : await store.loadSession();
        if (_disposed || _operations.closed) {
          return;
        }
        _resumed =
            !daily &&
            _session != null &&
            (variant == SurvivalVariant.v2 ||
                _session!.reassessment != Reassessment.complete);
        _session ??= SurvivalSession(startedAt: _now());
        if (!_resumed && !daily && !editingNote) {
          _session = SurvivalSession(startedAt: _now());
          _queue();
        }
        _opened = true;
        _watchVoice();
        _remaining.value = remaining;
        _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
          _remaining.value = remaining;
          if (variant == SurvivalVariant.legacy) _notify();
        });
      } catch (e) {
        _error = e;
      }
      _loading = false;
      _notify();
    });
    _opening = opening;
    return opening.whenComplete(() {
      if (identical(_opening, opening)) _opening = null;
    });
  }

  void _queue() => _saver.schedule(_session!);

  void update(SurvivalSession value) {
    if (saving || _operations.closed) {
      return;
    }
    _session = value;
    _queue();
    _watchVoice();
    _remaining.value = remaining;
    _notify();
  }

  void next() => variant == SurvivalVariant.v2
      ? unawaited(moveV2(1))
      : update(
          _session!.copyWith(
            step: (_session!.step + 1).clamp(0, stepCount - 1),
            reassessment: Reassessment.none,
            breathingPaused: false,
            stepStartedAt: _now(),
          ),
        );
  void previous() => variant == SurvivalVariant.v2
      ? unawaited(moveV2(-1))
      : update(
          _session!.copyWith(
            step: (_session!.step - 1).clamp(0, stepCount - 1),
            reassessment: Reassessment.none,
            stepStartedAt: _now(),
          ),
        );

  Future<bool> navigateTo(int step) => _navigateTo(step);

  Future<bool> moveV2(int direction) async {
    if (variant != SurvivalVariant.v2 || _session == null) return false;
    final target = direction < 0 ? station.previous : station.next;
    if (target == null) return false;
    if (direction > 0 &&
        station == SurvivalV2Station.writing &&
        !requiresWritingChoice) {
      return skipWrite();
    }
    return navigateTo(target.storageId);
  }

  Future<bool> answerV2(Reassessment answer) async {
    if (variant != SurvivalVariant.v2 ||
        _session == null ||
        station != SurvivalV2Station.feeling ||
        navigationBlocked ||
        _operations.closed) {
      return false;
    }
    if (answer == Reassessment.relieved) {
      update(_session!.copyWith(reassessment: Reassessment.complete));
      return flush();
    }
    if (answer != Reassessment.stillHard) return false;
    return _navigateTo(
      SurvivalV2Station.connect.storageId,
      assessmentResolved: true,
    );
  }

  Future<bool> _navigateTo(
    int step, {
    bool writingResolved = false,
    bool assessmentResolved = false,
  }) async {
    final current = _session;
    if (current == null ||
        navigationBlocked ||
        _operations.closed ||
        step < 0 ||
        step >= stepCount ||
        editingNote ||
        (variant == SurvivalVariant.v2 &&
            ((station == SurvivalV2Station.writing &&
                    SurvivalV2Station.fromStorage(step).position >
                        station.position &&
                    !writingResolved) ||
                (SurvivalV2Station.fromStorage(step) ==
                        SurvivalV2Station.connect &&
                    !assessmentResolved)))) {
      return false;
    }
    if (step == current.step) {
      return true;
    }
    if (variant == SurvivalVariant.v2) {
      // Checkpoint writes share DraftSaver's ordered path; they never own the viewport.
      _session = current.copyWith(
        step: step,
        reassessment: Reassessment.none,
        breathingPaused: false,
        stepStartedAt: _now(),
      );
      _queue();
      _notify();
      return flush();
    }
    return _operations.run(() async {
      _changingStep = true;
      _notify();
      try {
        if (!await _saver.flush() || _operations.closed) {
          return false;
        }
        final next = current.copyWith(
          step: step,
          reassessment: Reassessment.none,
          breathingPaused: false,
          stepStartedAt: _now(),
        );
        _saver.schedule(next);
        if (!await _saver.flush()) {
          _saver.schedule(current);
          return false;
        }
        _session = next;
        return true;
      } finally {
        _changingStep = false;
        _notify();
      }
    });
  }

  void chooseWater(String value) {
    update(_session!.copyWith(water: value));
    next();
  }

  void chooseEnvironment(String value) {
    update(_session!.copyWith(environment: value));
    next();
  }

  void assess(Reassessment value) {
    if (variant == SurvivalVariant.v2) {
      unawaited(answerV2(value));
      return;
    }
    update(
      _session!.copyWith(
        reassessment: value == Reassessment.relieved
            ? Reassessment.complete
            : value,
      ),
    );
  }

  void markRelieved() => assess(Reassessment.relieved);
  void markStillHard() => assess(Reassessment.stillHard);
  void markStronger() => assess(Reassessment.stronger);
  void toggleBreathing() =>
      update(_session!.copyWith(breathingPaused: !_session!.breathingPaused));
  void waitAgain() {
    if (variant == SurvivalVariant.v2) {
      unawaited(_navigateTo(SurvivalV2Station.feeling.storageId));
      return;
    }
    update(_session!.copyWith(step: 5, reassessment: Reassessment.none));
  }

  void dismissResume() {
    _resumed = false;
    _notify();
  }

  Future<void> restart() async {
    if (navigationBlocked || _operations.closed || editingNote) {
      return;
    }
    if (_store is PanicDailyStore) {
      _saving = true;
      try {
        await _operations.run(() async {
          if (!await _saver.flush()) return;
          final old = _session!;
          final fresh = SurvivalSession(
            startedAt: _now(),
            localDate: old.localDate,
            routeToken: old.routeToken,
            note: old.note,
            noteDocument: old.noteDocument,
            title: old.title,
            savedNoteId: old.savedNoteId,
            draftNoteId: old.draftNoteId,
            noteRevision: old.noteRevision,
          );
          await _store.saveSession(fresh);
          _session = fresh;
          _resumed = false;
          if (!_disposed) _remaining.value = remaining;
        });
      } catch (e) {
        _error = e;
      } finally {
        _saving = false;
        _notify();
      }
      return;
    }
    if (variant == SurvivalVariant.v2) {
      _saving = true;
      _error = null;
      _notify();
      try {
        await _operations.run(() async {
          if (!await _saver.flush()) {
            return;
          }
          final fresh = SurvivalSession(startedAt: _now());
          if (_store case final PanicDraftStore store) {
            await store.restartSession(
              fresh,
              discardDraftId: _session?.savedNoteId == null
                  ? _session?.draftNoteId
                  : null,
            );
          } else {
            await _store.saveSession(fresh);
          }
          _session = fresh;
          _resumed = false;
          _watchVoice();
          if (!_disposed) _remaining.value = remaining;
        });
      } catch (e) {
        _error = e;
      } finally {
        _saving = false;
        _notify();
      }
      return;
    }
    _resumed = false;
    update(SurvivalSession(startedAt: _now()));
  }

  void setNote(String value, {String? document}) =>
      update(_session!.copyWith(note: value, noteDocument: document));
  void setTitle(String value) => update(_session!.copyWith(title: value));
  void retrySave() {
    if (_operations.closed) {
      return;
    }
    _error = _draftConflict;
    unawaited(flush());
    _notify();
  }

  Future<bool> saveNote() async {
    if (editingRecovery) return flush();
    if (_operations.closed || navigationBlocked || _session == null) {
      return false;
    }
    return _operations.run(() async {
      _saving = true;
      _error = null;
      _notify();
      try {
        if (!await _saver.flush()) {
          return false;
        }
        final current = _session!;
        final owner = voiceOwner;
        final audio = owner == null || voice == null
            ? const <VoiceMemo>[]
            : await voice!.watchOwner(owner).first;
        if (current.note.trim().isEmpty && audio.isEmpty) {
          return false;
        }
        final id = await _store.saveNote(
          current.note,
          _now(),
          document: current.noteDocument,
          existingId: current.savedNoteId ?? current.draftNoteId,
          session: current,
        );
        _session = current.copyWith(savedNoteId: id);
        _watchVoice();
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

  Future<bool> saveAndNext() async {
    if (!await saveNote()) {
      return false;
    }
    return _navigateTo(
      variant == SurvivalVariant.v2
          ? SurvivalV2Station.feeling.storageId
          : (_session!.step + 1).clamp(0, stepCount - 1),
      writingResolved: true,
    );
  }

  Future<bool> skipWrite() async {
    if (navigationBlocked ||
        _operations.closed ||
        _session == null ||
        editingNote) {
      return false;
    }
    return _navigateTo(
      variant == SurvivalVariant.v2
          ? SurvivalV2Station.feeling.storageId
          : (_session!.step + 1).clamp(0, stepCount - 1),
      writingResolved: true,
    );
  }

  void _watchVoice() {
    if (_disposed || _operations.closed) {
      return;
    }
    final owner = voiceOwner;
    if (owner == _watchedOwner) {
      return;
    }
    _watchedOwner = owner;
    unawaited(_memoSubscription?.cancel());
    _memoSubscription = null;
    _memos = const [];
    if (owner != null && voice != null) {
      _memoSubscription = voice!
          .watchOwner(owner)
          .listen(
            (memos) {
              if (_watchedOwner != owner || _disposed || _operations.closed) {
                return;
              }
              _memos = List.unmodifiable(memos);
              _notify();
            },
            onError: (Object error) {
              if (_watchedOwner != owner || _disposed || _operations.closed) {
                return;
              }
              _error = error;
              _notify();
            },
          );
    }
  }

  Future<void> startVoice() async {
    if (voice == null ||
        _session == null ||
        navigationBlocked ||
        _operations.closed) {
      return;
    }
    _preparingVoice = true;
    _error = null;
    _notify();
    try {
      await _operations.run(() async {
        if (!await flush() || _operations.closed) {
          return;
        }
        if (_store case final PanicDraftStore store) {
          final id = await store.ensureDraft(_session!, _now());
          if (_operations.closed) {
            return;
          }
          _session = _session!.copyWith(draftNoteId: id);
          _queue();
          if (!await flush()) {
            return;
          }
          _watchVoice();
          _notify();
          await voice!.startFor(VoiceOwner.panic(id));
        } else {
          throw StateError('Panic audio storage unavailable');
        }
      });
    } catch (e) {
      _error = e;
    } finally {
      _preparingVoice = false;
      _notify();
    }
  }

  Future<void> _checkpointVoice(Future<void>? operation) async {
    await operation;
    if (editingPublished && !_operations.closed && _session != null) {
      _queue();
      await flush();
    }
  }

  Future<void> stopVoice() => _checkpointVoice(voice?.stop());
  Future<void> playVoice(String id) async => voice?.play(id);
  Future<void> recoverVoice() => _checkpointVoice(voice?.recover());
  Future<void> interruptVoice() => _checkpointVoice(voice?.interrupt());
  Future<bool> renameVoice(String id, String title) async {
    if (navigationBlocked ||
        _operations.closed ||
        voiceOwner == null ||
        voice == null) {
      return false;
    }
    return _operations.run(() async {
      if (!await flush()) {
        return false;
      }
      return voice!.renameFor(id, voiceOwner!, title);
    });
  }

  Future<bool> deleteVoice(String id) async {
    if (navigationBlocked ||
        _operations.closed ||
        voiceOwner == null ||
        voice == null) {
      return false;
    }
    return _operations.run(() async {
      if (!await flush()) {
        return false;
      }
      await voice!.removeFor(id, voiceOwner!);
      return true;
    });
  }

  Future<void> close() {
    if (_closing != null) {
      return _closing!;
    }
    final pending = _operations.close();
    _timer?.cancel();
    final subscription = _memoSubscription;
    _memoSubscription = null;
    final cancelling = subscription?.cancel();
    _saver.dispose();
    return _closing =
        () async {
          await pending;
          await cancelling;
          if (!await _saver.flush()) {
            throw _error ??
                StateError('A pánikjegyzet piszkozatát nem sikerült menteni.');
          }
          _saver.dispose();
          onClosed?.call(this);
        }().catchError((Object error, StackTrace stack) {
          _closing = null;
          Error.throwWithStackTrace(error, stack);
        });
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(close());
    _remaining.dispose();
    super.dispose();
  }
}
