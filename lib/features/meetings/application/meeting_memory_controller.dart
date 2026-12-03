import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/editor/application/draft_saver.dart';
import '../../../core/editor/domain/editor_document.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../../../core/voice/application/voice_ports.dart';
import 'meeting_store.dart';

class MeetingMemoryController extends ChangeNotifier {
  MeetingMemoryController(this.store, this.occurrenceId, this.voice) {
    saver = DraftSaver<EditorDocument>(
      (value) async {
        await store.saveMemory(
          occurrenceId,
          value.plainText,
          value.json,
          expectedMemoryId: memoryId!,
        );
      },
      onError: (e) {
        error = e;
        if (!_closed) notifyListeners();
      },
      onSaved: () {
        error = null;
        if (!_closed) notifyListeners();
      },
    );
  }
  final MeetingStore store;
  final int occurrenceId;
  final VoiceCoordinator? voice;
  late final DraftSaver<EditorDocument> saver;
  MeetingOccurrence? occurrence;
  int? memoryId;
  Object? error;
  bool _closed = false;
  Future<void>? _opening, _closing;
  Future<void> open() => _opening ??= _open();
  Future<void> _open() async {
    try {
      memoryId = await store.ensureMemory(occurrenceId);
      occurrence = await store.getOccurrence(occurrenceId);
      await voice?.recover();
    } catch (e) {
      error = e;
    }
    if (!_closed) notifyListeners();
  }

  void update(EditorDocument value) {
    if (!_closed) saver.schedule(value);
  }

  Future<bool> flush() async {
    await _opening;
    return saver.flush();
  }

  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    _closed = true;
    await _opening;
    try {
      await voice?.interrupt();
    } finally {
      await saver.flush();
      saver.dispose();
    }
  }

  VoiceOwner get owner => VoiceOwner.meeting(memoryId!);
}
