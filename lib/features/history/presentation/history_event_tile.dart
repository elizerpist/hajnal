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
import 'history_event_actions.dart';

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
    final actions = HistoryEventActions.resolve(
      event,
      onReflection: onReflection,
      onPanicNote: onPanicNote,
      onPractice: onPractice,
      onMeeting: onMeeting,
      onRename: onRename,
      onDelete: onDelete,
    );
    final menu = HistoryEventMenu(
      event: event,
      onRename: actions.rename,
      onDelete: actions.delete,
      onEdit: actions.edit,
    );
    final compact = historyEventPreview(event);
    return Stack(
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
        Material(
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
              constraints: const BoxConstraints(
                minHeight: HistoryVisual.eventMinimumHeight,
              ),
              decoration: style
                  .card(CardRole.content)
                  .copyWith(borderRadius: HistoryVisual.eventCorner),
              child: LayoutBuilder(
                builder: (context, constraints) => IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      Center(
                        child: SizedBox(
                          key: const Key('history-event-divider'),
                          height: 32,
                          width: 1,
                          child: ColoredBox(color: style.color('border')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                eventTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: HistoryVisual.eventTitle(style),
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
                      ),
                      if (menu.hasActions || showDate)
                        ConstrainedBox(
                          key: const Key('history-event-actions'),
                          constraints: BoxConstraints(
                            minWidth: HistoryVisual.eventTarget,
                            maxWidth: constraints.maxWidth / 2,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              SizedBox.square(
                                dimension: HistoryVisual.eventTarget,
                                child: menu.hasActions ? menu : null,
                              ),
                              if (showDate)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Text(
                                    historyDate(context, event.date),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: HistoryVisual.caption(style),
                                  ),
                                ),
                            ],
                          ),
                        )
                      else
                        const SizedBox(width: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
