import 'package:flutter/material.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/editor/presentation/hajnal_editor.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';
import '../application/history_store.dart';
import 'history_event_appearance.dart';
import 'history_deletion_dialog.dart';

String historyDate(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatCompactDate(date);

/// The event card and its actions have one owner in every timeline and calendar.
class HistoryEventTile extends StatelessWidget {
  const HistoryEventTile({
    super.key,
    required this.event,
    this.active = true,
    this.showDate = true,
    this.line = false,
    this.first = false,
    this.last = false,
    this.filter,
    this.onTypeTap,
    this.onReflection,
    this.onMeeting,
    this.onDelete,
  });
  final HistoryEvent event;
  final bool active, showDate, line, first, last;
  final HistoryEventType? filter;
  final ValueChanged<HistoryEventType>? onTypeTap;
  final ValueChanged<int>? onReflection, onMeeting;
  final Future<void> Function(HistoryEvent)? onDelete;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final appearance = HistoryEventAppearance.of(
      event.type,
      style,
      active: active,
    );
    final title = event.title?.trim();
    final eventTitle = title == null || title.isEmpty
        ? appearance.label
        : title;
    final toggle = onTypeTap;
    final content = Stack(
      children: [
        if (line)
          Positioned(
            left: HistoryVisual.eventLineLeft,
            top: first ? HistoryVisual.nodeSize : 0,
            bottom: last ? HistoryVisual.nodeSize : 0,
            width: 2,
            child: ColoredBox(
              color: style.color('accent').withValues(alpha: .5),
            ),
          ),
        Row(
          children: [
            HistoryEventIcon(
              appearance: appearance,
              circular: true,
              selected: filter == event.type,
              onTap:
                  toggle != null &&
                      HistoryEventType.filterable.contains(event.type)
                  ? () => toggle(event.type)
                  : null,
            ),
            SizedBox(width: showDate ? 10 : 0),
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: HistoryVisual.eventCorner,
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(eventTitle),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              MaterialLocalizations.of(
                                context,
                              ).formatFullDate(event.date),
                            ),
                            const SizedBox(height: 12),
                            if (event.type == HistoryEventType.note ||
                                event.type == HistoryEventType.reflection)
                              HajnalEditorReader(
                                document: event.document,
                                text: event.detail,
                              )
                            else
                              Text(event.detail),
                            if (event.note.isNotEmpty ||
                                event.noteDocument != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                event.type == HistoryEventType.sponsor
                                    ? 'Útravaló'
                                    : 'Gyakorlathoz fűzött jegyzet',
                              ),
                              HajnalEditorReader(
                                document: event.noteDocument,
                                text: event.note,
                              ),
                            ],
                          ],
                        ),
                      ),
                      actions: [
                        if (event.meetingOccurrenceId != null &&
                            onMeeting != null)
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                              onMeeting!(event.meetingOccurrenceId!);
                            },
                            child: const Text('Gyűlés megnyitása'),
                          ),
                        if (event.reflectionId != null && onReflection != null)
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                              onReflection!(event.reflectionId!);
                            },
                            child: const Text('Szerkesztés'),
                          ),
                        if (onDelete != null &&
                            (event.noteId != null ||
                                event.reflectionId != null ||
                                event.meetingOccurrenceId != null ||
                                event.sponsorTopicId != null))
                          TextButton(
                            onPressed: () async {
                              final deleted = await confirmHistoryDeletion(
                                context,
                                title: '${appearance.label} törlése?',
                                message: event.meetingOccurrenceId != null
                                    ? 'A részvétel visszavonódik, de a gyűlés és a szöveges és hangos emlékek megmaradnak.'
                                    : event.reflectionId != null
                                    ? 'A napi reflexió és a hozzá tartozó hangmemók végleg törlődnek.'
                                    : event.sponsorTopicId != null
                                    ? 'A téma és az útravaló végleg törlődik.'
                                    : 'Ez a pánikjegyzet végleg törlődik.',
                                action: 'Törlés',
                                onConfirm: () => onDelete!(event),
                              );
                              if (deleted && context.mounted) {
                                Navigator.pop(context);
                              }
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.error,
                            ),
                            child: const Text('Törlés'),
                          ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Bezárás'),
                        ),
                      ],
                    ),
                  ),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 64),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: showDate
                        ? style
                              .card(CardRole.content)
                              .copyWith(borderRadius: HistoryVisual.eventCorner)
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                eventTitle,
                                style: HistoryVisual.eventTitle(style),
                              ),
                            ),
                            if (showDate)
                              Text(
                                historyDate(context, event.date),
                                style: HistoryVisual.caption(style),
                              ),
                          ],
                        ),
                        Text(
                          event.detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: HistoryVisual.eventDetail(style),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
    if (showDate) return content;
    return Container(
      decoration: style
          .card(CardRole.content)
          .copyWith(borderRadius: HistoryVisual.eventCorner),
      child: content,
    );
  }
}
