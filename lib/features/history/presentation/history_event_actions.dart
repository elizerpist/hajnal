import 'package:flutter/foundation.dart';
import '../../../core/voice/application/voice_ports.dart';
import '../application/history_store.dart';
import 'history_event_menu.dart';

/// One type-to-owner mapping for the card menu and the open reader.
class HistoryEventActions {
  const HistoryEventActions({
    this.edit,
    this.voiceOwner,
    this.rename,
    this.delete,
  });
  final VoidCallback? edit;
  final VoiceOwner? voiceOwner;
  final HistoryEventRename? rename;
  final Future<void> Function(HistoryEvent)? delete;

  factory HistoryEventActions.resolve(
    HistoryEvent event, {
    ValueChanged<int>? onReflection,
    ValueChanged<int>? onPanicNote,
    ValueChanged<int>? onPractice,
    void Function(int occurrenceId, int memoryId)? onMeeting,
    HistoryEventRename? onRename,
    Future<void> Function(HistoryEvent)? onDelete,
  }) {
    VoidCallback? edit;
    VoiceOwner? voiceOwner;
    var renamable = false;
    var deletable = false;
    switch (event.type) {
      case HistoryEventType.reflection:
        if (event.reflectionId case final id?) {
          edit = onReflection == null ? null : () => onReflection(id);
          voiceOwner = VoiceOwner.reflection(id);
          renamable = deletable = true;
        }
      case HistoryEventType.note:
        if (event.noteId case final id?) {
          edit = onPanicNote == null ? null : () => onPanicNote(id);
          voiceOwner = VoiceOwner.panic(id);
          renamable = deletable = true;
        }
      case HistoryEventType.practice:
        if (event.practiceEntryId case final id?) {
          edit = onPractice == null ? null : () => onPractice(id);
          renamable = deletable = true;
        }
      case HistoryEventType.meeting:
        if (event.meetingOccurrenceId case final id?) {
          deletable = true;
          if (event.meetingMemoryId case final memoryId?) {
            edit = onMeeting == null ? null : () => onMeeting(id, memoryId);
            voiceOwner = VoiceOwner.meeting(memoryId);
          }
        }
      case HistoryEventType.sponsor:
        deletable = event.sponsorTopicId != null;
      case HistoryEventType.start:
      case HistoryEventType.close:
        break;
    }
    return HistoryEventActions(
      edit: edit,
      voiceOwner: voiceOwner,
      rename: renamable ? onRename : null,
      delete: deletable ? onDelete : null,
    );
  }
}
