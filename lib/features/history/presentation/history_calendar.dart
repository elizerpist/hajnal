import 'package:flutter/material.dart';
import '../../../core/calendar/application/calendar_navigation.dart';
import '../../../core/calendar/presentation/calendar_month_navigator.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../application/history_store.dart';
import 'history_event_list.dart';
import 'history_event_appearance.dart';
import 'history_event_menu.dart';
import '../application/history_controller.dart';
import '../../../core/voice/application/voice_coordinator.dart';

class HistoryCalendar extends StatefulWidget {
  const HistoryCalendar({
    super.key,
    required this.events,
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
    required this.initialDate,
    this.active = true,
    this.today,
    this.firstDate,
    this.lastDate,
  });
  final List<HistoryEvent> events;
  final ValueChanged<int>? onReflection;
  final ValueChanged<int>? onPanicNote;
  final void Function(int occurrenceId, int memoryId)? onMeeting;
  final Future<void> Function(HistoryEvent)? onDelete;
  final ValueChanged<int>? onPractice;
  final HistoryEventRename? onRename;
  final HistoryController? controller;
  final VoiceCoordinator? voice;
  final HistoryEventType? filter;
  final ValueChanged<HistoryEventType>? onTypeTap;
  final DateTime initialDate;
  final DateTime? today;
  final DateTime? firstDate, lastDate;
  final bool active;
  @override
  State<HistoryCalendar> createState() => _HistoryCalendarState();
}

class _HistoryCalendarState extends State<HistoryCalendar> {
  DateTime get _firstDate =>
      DateUtils.dateOnly(widget.firstDate ?? DateTime(1));
  DateTime get _lastDate =>
      DateUtils.dateOnly(widget.lastDate ?? DateTime(9999, 12, 31));
  DateTime _clampDay(DateTime value) {
    final day = DateUtils.dateOnly(value);
    if (day.isBefore(_firstDate)) return _firstDate;
    if (day.isAfter(_lastDate)) return _lastDate;
    return day;
  }

  late DateTime selected = _clampDay(widget.initialDate);
  CalendarNavigation get _navigation =>
      CalendarNavigation(firstDate: _firstDate, lastDate: _lastDate);
  late DateTime month = _navigation.clampMonth(selected);
  late Map<DateTime, List<HistoryEvent>> _eventsByDay;

  @override
  void initState() {
    super.initState();
    _indexEvents();
  }

  @override
  void didUpdateWidget(covariant HistoryCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.events != widget.events) _indexEvents();
    selected = _clampDay(selected);
    month = _navigation.clampMonth(month);
  }

  void _indexEvents() {
    final grouped = <DateTime, List<HistoryEvent>>{};
    for (final event in widget.events) {
      (grouped[DateUtils.dateOnly(event.date)] ??= []).add(event);
    }
    _eventsByDay = grouped;
  }

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final local = MaterialLocalizations.of(context);
    final firstOffset = DateUtils.firstDayOffset(
      month.year,
      month.month,
      local,
    );
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final cells = ((firstOffset + days + 6) ~/ 7) * 7;
    final selectedEvents = _eventsByDay[selected] ?? const <HistoryEvent>[];
    final weekday = local.narrowWeekdays;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: style.card(CardRole.content),
          child: CalendarMonthNavigator(
            keyPrefix: 'history-calendar',
            omitUnavailableMonths: true,
            month: month,
            firstDate: _navigation.firstMonth,
            lastDate: _navigation.lastMonth,
            onMonthChanged: (next) => setState(() => month = next),
            child: Column(
              children: [
                Row(
                  children: List.generate(
                    7,
                    (i) => Expanded(
                      child: Center(
                        child: Text(
                          weekday[(local.firstDayOfWeekIndex + i) % 7],
                          style: style.text(TextRole.helper),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                    mainAxisExtent: 48 * (scale < 1 ? 1 : scale),
                  ),
                  itemCount: cells,
                  itemBuilder: (context, index) {
                    final date = DateTime(
                      month.year,
                      month.month,
                      index - firstOffset + 1,
                    );
                    final inMonth = date.month == month.month;
                    final enabled =
                        !date.isBefore(_firstDate) && !date.isAfter(_lastDate);
                    final isSelected = DateUtils.isSameDay(date, selected);
                    final hasEvent = _eventsByDay.containsKey(date);
                    final isToday = DateUtils.isSameDay(
                      date,
                      widget.today ?? DateTime.now(),
                    );
                    return Semantics(
                      enabled: enabled,
                      selected: isSelected,
                      button: true,
                      label:
                          '${local.formatFullDate(date)}${isToday ? ', ma' : ''}',
                      child: InkWell(
                        onTap: !enabled
                            ? null
                            : () => setState(() {
                                selected = date;
                                month = _navigation.clampMonth(date);
                              }),
                        key: ValueKey(
                          'history-day-${date.year}-${date.month}-${date.day}',
                        ),
                        customBorder: const CircleBorder(),
                        child: LayoutBuilder(
                          builder: (context, constraints) => Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                key: ValueKey(
                                  'history-marker-${date.year}-${date.month}-${date.day}',
                                ),
                                width: (style.spacing('dayDiameter') * scale)
                                    .clamp(0, constraints.maxWidth),
                                height: (style.spacing('dayDiameter') * scale)
                                    .clamp(0, constraints.maxWidth),
                                alignment: Alignment.center,
                                decoration: style.calendarMarker(
                                  selected: isSelected,
                                  today: isToday,
                                ),
                                child: Text(
                                  '${date.day}',
                                  style: style
                                      .text(TextRole.helper)
                                      .copyWith(
                                        color: isSelected
                                            ? style.color('onAccent')
                                            : style.color(
                                                inMonth && enabled
                                                    ? 'primary'
                                                    : 'secondary',
                                              ),
                                      ),
                                ),
                              ),
                              if (hasEvent)
                                Row(
                                  key: ValueKey(
                                    'history-dot-${date.year}-${date.month}-${date.day}',
                                  ),
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (final type
                                        in _eventsByDay[date]!
                                            .map((e) => e.type)
                                            .toSet())
                                      Container(
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 1,
                                        ),
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: HistoryEventAppearance.of(
                                            type,
                                            style,
                                            active: widget.active,
                                          ).ink,
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Aznapi események', style: style.text(TextRole.cardTitle)),
        Text(
          '${selectedEvents.length} esemény',
          style: style.text(TextRole.helper),
        ),
        const SizedBox(height: 8),
        HistoryEventList(
          events: selectedEvents,
          active: widget.active,
          filter: widget.filter,
          onTypeTap: widget.onTypeTap,
          onPanicNote: widget.onPanicNote,
          onReflection: widget.onReflection,
          onMeeting: widget.onMeeting,
          onPractice: widget.onPractice,
          onRename: widget.onRename,
          controller: widget.controller,
          voice: widget.voice,
          onDelete: widget.onDelete,
          scrollable: false,
        ),
      ],
    );
  }
}
