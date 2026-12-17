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
  final ValueChanged<int>? onReflection, onPanicNote;
  final void Function(int occurrenceId, int memoryId)? onMeeting;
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
    final menu = HistoryEventMenu(
      event: event,
      onRename: onRename,
      onDelete: onDelete,
    );
    final compact = historyEventPreview(event);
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
                    decoration: showDate
                        ? style
                              .card(CardRole.content)
                              .copyWith(borderRadius: HistoryVisual.eventCorner)
                        : null,
                    child: Stack(
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            12,
                            14,
                            menu.hasActions ? 48 : 12,
                            14,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      eventTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: HistoryVisual.eventTitle(style),
                                    ),
                                  ),
                                  if (showDate) ...[
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        historyDate(context, event.date),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.end,
                                        style: HistoryVisual.caption(style),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                compact,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: HistoryVisual.eventDetail(style),
                              ),
                            ],
                          ),
                        ),
                        if (menu.hasActions)
                          Positioned(
                            top: 0,
                            right: 0,
                            width: 48,
                            height: 48,
                            child: menu,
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
