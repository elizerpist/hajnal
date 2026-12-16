import 'package:flutter/material.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';
import '../application/history_store.dart';
import 'history_event_appearance.dart';
import '../application/history_controller.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import 'history_event_reader.dart';
import 'history_event_menu.dart';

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
    this.onPanicNote,
    this.onReflection,
    this.onMeeting,
    this.onPractice,
    this.onRename,
    this.controller,
    this.voice,
    this.onDelete,
  });
  final HistoryEvent event;
  final bool active, showDate, line, first, last;
  final HistoryEventType? filter;
  final ValueChanged<HistoryEventType>? onTypeTap;
  final ValueChanged<int>? onReflection, onMeeting, onPanicNote;
  final Future<void> Function(HistoryEvent)? onDelete;
  final ValueChanged<int>? onPractice;
  final HistoryEventRename? onRename;
  final HistoryController? controller;
  final VoiceCoordinator? voice;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final appearance = HistoryEventAppearance.of(
      event.type,
      style,
      active: active,
    );
    final eventTitle = historyEventTitle(event, style);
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
                  onTap: () => showHistoryEventReader(
                    context,
                    event: event,
                    controller: controller,
                    voice: voice,
                    onPanicNote: onPanicNote,
                    onReflection: onReflection,
                    onPractice: onPractice,
                    onMeeting: onMeeting,
                    onRename: onRename,
                    onDelete: onDelete,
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
                            HistoryEventMenu(
                              event: event,
                              onRename: onRename,
                              onDelete: onDelete,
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
