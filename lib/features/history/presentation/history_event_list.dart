import 'package:flutter/material.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';
import '../application/history_store.dart';
import '../application/history_timeline_rows.dart';
import 'history_event_tile.dart';
import 'history_event_menu.dart';
import '../application/history_controller.dart';
import '../../../core/voice/application/voice_coordinator.dart';
export 'history_event_tile.dart' show historyDate;

class HistoryEventList extends StatelessWidget {
  const HistoryEventList({
    super.key,
    required this.events,
    this.active = true,
    this.scrollable = true,
    this.onPanicNote,
    this.onReflection,
    this.onMeeting,
    this.onPractice,
    this.onRename,
    this.controller,
    this.voice,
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
  final ValueChanged<int>? onPanicNote;
  final void Function(int occurrenceId, int memoryId)? onMeeting;
  final Future<void> Function(HistoryEvent)? onDelete;
  final ValueChanged<int>? onPractice;
  final HistoryEventRename? onRename;
  final HistoryController? controller;
  final VoiceCoordinator? voice;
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
        return HistoryEventTile(
          key: ValueKey(historyEventKey(event)),
          event: event,
          active: active,
          line: events.length > 1,
          first: index == 0,
          last: index == events.length - 1,
          filter: filter,
          onTypeTap: onTypeTap,
          onDelete: onDelete,
          onMeeting: onMeeting,
          onPractice: onPractice,
          onRename: onRename,
          controller: controller,
          voice: voice,
          onPanicNote: onPanicNote,
          onReflection: onReflection,
        );
      },
    );
  }
}
