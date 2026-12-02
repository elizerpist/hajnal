import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/editor/application/draft_saver.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../../../core/dictation/application/dictation_coordinator.dart';
import 'reflection_store.dart';

class ReflectionController extends ChangeNotifier {
  ReflectionController(this._store, {this.voice, this.dictation}) {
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
  final VoiceCoordinator? voice;
  final DictationCoordinator? dictation;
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
  bool get dictating =>
      dictation?.phase == DictationPhase.starting ||
      dictation?.phase == DictationPhase.recording ||
      dictation?.phase == DictationPhase.transcribing;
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
      await voice?.recover();
    } catch (e) {
      _error = e;
    }
    _notify();
  }

  Future<void> openById(int id) async {
    try {
      _entry = await _store.openById(id);
      await voice?.recover();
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

  Future<void> startVoice() async {
    if (entry != null && !saving) await voice?.start(entry!.id);
  }

  Future<void> playVoice(String id) async => voice?.play(id);
  Future<void> recoverVoice() async => voice?.recover();
  Future<void> stopVoice() async => voice?.stop();
  Future<void> interruptVoice() async => voice?.interrupt();
  Future<bool> deleteVoice(String id) async {
    if (saving || entry == null || voice == null) return false;
    _saving = true;
    _error = null;
    _notify();
    try {
      if (!await flush()) return false;
      final completed = await voice!.removeMemo(id, entry!.id);
      _entry = entry!.copyWith(completed: completed);
      return true;
    } catch (e) {
      _error = e;
      return false;
    } finally {
      _saving = false;
      _notify();
    }
  }

  Future<bool> finish() async {
    if (saving ||
        entry == null ||
        dictating ||
        voice?.recording == true ||
        voice?.busy == true) {
      return false;
    }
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
