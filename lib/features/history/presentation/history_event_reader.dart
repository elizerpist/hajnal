import 'package:flutter/material.dart';
import '../../../core/editor/presentation/hajnal_editor.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../../../core/voice/application/voice_ports.dart';
import '../../../core/voice/presentation/voice_memos.dart';
import '../application/history_controller.dart';
import '../application/history_store.dart';
import 'history_event_appearance.dart';
import 'history_event_menu.dart';

Future<void> showHistoryEventReader(
  BuildContext context, {
  required HistoryEvent event,
  HistoryController? controller,
  VoiceCoordinator? voice,
  ValueChanged<int>? onReflection,
  ValueChanged<int>? onPanicNote,
  ValueChanged<int>? onPractice,
  ValueChanged<int>? onMeeting,
  HistoryEventRename? onRename,
  Future<void> Function(HistoryEvent)? onDelete,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: HajnalStyle.of(context).color('surface'),
  barrierColor: HajnalStyle.of(context).color('shadow').withValues(alpha: .28),
  shape: HistoryVisual.readerShape,
  builder: (_) => HistoryEventReader(
    event: event,
    controller: controller,
    voice: voice,
    onReflection: onReflection,
    onPanicNote: onPanicNote,
    onPractice: onPractice,
    onMeeting: onMeeting,
    onRename: onRename,
    onDelete: onDelete,
  ),
);

class HistoryEventReader extends StatelessWidget {
  const HistoryEventReader({
    super.key,
    required this.event,
    this.controller,
    this.voice,
    this.onReflection,
    this.onPanicNote,
    this.onPractice,
    this.onMeeting,
    this.onRename,
    this.onDelete,
  });
  final HistoryEvent event;
  final HistoryController? controller;
  final VoiceCoordinator? voice;
  final ValueChanged<int>? onReflection, onPanicNote, onPractice, onMeeting;
  final HistoryEventRename? onRename;
  final Future<void> Function(HistoryEvent)? onDelete;

  @override
  Widget build(BuildContext context) {
    final source = controller;
    if (source == null) return _content(context, event);
    return ListenableBuilder(
      listenable: source,
      builder: (context, _) => _content(context, source.findEvent(event)),
    );
  }

  Widget _content(BuildContext context, HistoryEvent? current) {
    final style = HajnalStyle.of(context);
    VoidCallback? edit;
    VoiceOwner? owner;
    if (current != null) {
      if (current.reflectionId case final id?) {
        if (onReflection != null) edit = () => onReflection!(id);
        owner = VoiceOwner.reflection(id);
      } else if (current.noteId case final id?) {
        if (onPanicNote != null) edit = () => onPanicNote!(id);
        owner = VoiceOwner.panic(id);
      } else if (current.practiceEntryId case final id?) {
        if (onPractice != null) edit = () => onPractice!(id);
      } else if (current.meetingOccurrenceId case final id?) {
        if (onMeeting != null) edit = () => onMeeting!(id);
        if (current.meetingMemoryId case final memoryId?) {
          owner = VoiceOwner.meeting(memoryId);
        }
      }
    }
    final appearance = HistoryEventAppearance.of(
      (current ?? event).type,
      style,
    );
    final onEdit = edit;
    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .84,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(appearance.icon, color: appearance.ink),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          appearance.label,
                          style: style.text(TextRole.helper),
                        ),
                        Text(
                          MaterialLocalizations.of(
                            context,
                          ).formatFullDate((current ?? event).date),
                          style: style.text(TextRole.helper),
                        ),
                      ],
                    ),
                  ),
                  if (current != null)
                    HistoryEventMenu(
                      event: current,
                      onRename: onRename,
                      onDelete: onDelete,
                      onDeleted: () {
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  key: const Key('history-reader-scroll'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        current == null
                            ? 'A bejegyzés már nem érhető el.'
                            : historyEventTitle(current, style),
                        style: style.text(TextRole.title1),
                      ),
                      const SizedBox(height: 16),
                      if (current != null) ...[
                        if (current.type == HistoryEventType.practice) ...[
                          if (current.cardTitle?.trim().isNotEmpty == true)
                            Text(
                              current.cardTitle!,
                              style: style.text(TextRole.cardTitle),
                            ),
                          if (current.cardText?.trim().isNotEmpty == true)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                current.cardText!,
                                style: style.text(TextRole.body),
                              ),
                            ),
                          Text(
                            current.practiceAnswerLabel,
                            style: style.text(TextRole.body),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (current.type == HistoryEventType.note ||
                            current.type == HistoryEventType.reflection ||
                            current.type == HistoryEventType.practice)
                          HajnalEditorReader(
                            document: current.document,
                            text: current.detail,
                          )
                        else
                          Text(
                            current.detail,
                            style: style.text(TextRole.body),
                          ),
                        if (current.note.isNotEmpty ||
                            current.noteDocument != null) ...[
                          const SizedBox(height: 12),
                          Text(switch (current.type) {
                            HistoryEventType.sponsor => 'Útravaló',
                            HistoryEventType.meeting => 'Emlék',
                            HistoryEventType.practice ||
                            HistoryEventType.reflection =>
                              'Gyakorlathoz fűzött jegyzet',
                            _ => 'Jegyzet',
                          }, style: style.text(TextRole.cardTitle)),
                          HajnalEditorReader(
                            document: current.noteDocument,
                            text: current.note,
                          ),
                        ],
                        if (voice != null && owner != null) ...[
                          const SizedBox(height: 12),
                          VoiceMemosPanel.playback(
                            voice: voice!,
                            owner: owner,
                            play: voice!.play,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 12,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Bezárás'),
                  ),
                  if (onEdit != null)
                    FilledButton(
                      onPressed: () {
                        Navigator.pop(context);
                        onEdit();
                      },
                      child: Text(
                        current?.meetingOccurrenceId != null
                            ? 'Gyűlés megnyitása'
                            : 'Szerkesztés',
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
