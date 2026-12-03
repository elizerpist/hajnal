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

class HistoryEventList extends StatelessWidget {
  const HistoryEventList({
    super.key,
    required this.events,
    this.active = true,
    this.scrollable = true,
    this.onReflection,
    this.onMeeting,
    this.filter,
    this.onTypeTap,
    this.onDelete,
  });
  final List<HistoryEvent> events;
  final bool scrollable;
  final bool active;
  final HistoryEventType? filter;
  final ValueChanged<HistoryEventType>? onTypeTap;
  final ValueChanged<int>? onReflection;
  final ValueChanged<int>? onMeeting;
  final Future<void> Function(HistoryEvent)? onDelete;
  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return Center(
        child: Text(
          filter == null
              ? 'Ezen a napon nincs esemény.'
              : 'Ebben a nézetben nincs ilyen esemény.',
        ),
      );
    }
    final style = HajnalStyle.of(context);
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 16),
      shrinkWrap: !scrollable,
      physics: scrollable ? null : const NeverScrollableScrollPhysics(),
      itemCount: events.length,
      addAutomaticKeepAlives: false,
      separatorBuilder: (_, _) => SizedBox(
        height: 7,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: HistoryVisual.eventLineLeft),
            child: ColoredBox(
              color: style.color('accent').withValues(alpha: .5),
              child: const SizedBox(width: 2, height: 7),
            ),
          ),
        ),
      ),
      itemBuilder: (context, index) {
        final event = events[index];
        final appearance = HistoryEventAppearance.of(
          event.type,
          style,
          active: active,
        );
        final toggle = onTypeTap;
        return Stack(
          key: ValueKey((
            event.type,
            event.noteId ??
                event.reflectionId ??
                event.meetingOccurrenceId ??
                event.sponsorTopicId,
          )),
          children: [
            if (events.length > 1)
              Positioned(
                left: HistoryVisual.eventLineLeft,
                top: index == 0 ? HistoryVisual.nodeSize : 0,
                bottom: index == events.length - 1 ? HistoryVisual.nodeSize : 0,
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
                const SizedBox(width: 10),
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: HistoryVisual.eventCorner,
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(appearance.label),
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
                            if (event.reflectionId != null &&
                                onReflection != null)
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
                        decoration: style
                            .card(CardRole.content)
                            .copyWith(borderRadius: HistoryVisual.eventCorner),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    appearance.label,
                                    style: HistoryVisual.eventTitle(style),
                                  ),
                                ),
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
      },
    );
  }
}
