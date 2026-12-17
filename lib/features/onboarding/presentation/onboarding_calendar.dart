import 'package:flutter/material.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/calendar/application/calendar_navigation.dart';
import '../../../core/calendar/presentation/calendar_month_navigator.dart';
import '../../../core/calendar/presentation/calendar_gesture_surface.dart';
import '../../../core/theme/hajnal_theme.dart';

class OnboardingCalendar extends StatefulWidget {
  const OnboardingCalendar({
    super.key,
    required this.date,
    required this.today,
    required this.onChanged,
  });
  final DateTime date, today;
  final ValueChanged<DateTime> onChanged;
  @override
  State<OnboardingCalendar> createState() => _OnboardingCalendarState();
}

class _OnboardingCalendarState extends State<OnboardingCalendar> {
  late DateTime displayedMonth;
  final _daysScroll = ScrollController();
  DateTime get today => DateUtils.dateOnly(widget.today);
  DateTime get lastMonth => DateTime(today.year, today.month);
  CalendarNavigation get _navigation =>
      CalendarNavigation(firstDate: DateTime(1), lastDate: today);

  double _dayTouch(BuildContext context) {
    final style = HajnalStyle.of(context);
    final text = style.definitions.texts[TextRole.body]!;
    final needed =
        MediaQuery.textScalerOf(context).scale(text.size) * text.lineHeight +
        style.spacing('dayOutline') * 4 +
        4;
    return needed < style.spacing('touch') ? style.spacing('touch') : needed;
  }

  @override
  void initState() {
    super.initState();
    displayedMonth = _navigation.clampMonth(widget.date);
  }

  @override
  void dispose() {
    _daysScroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant OnboardingCalendar old) {
    super.didUpdateWidget(old);
    displayedMonth = _navigation.clampMonth(displayedMonth);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (DateUtils.dateOnly(widget.date).isAfter(today))
        const Text('A kezdőnap a mai dátumnál későbbi. Válassz új napot.'),
      CalendarMonthNavigator(
        month: displayedMonth,
        firstDate: DateTime(1),
        lastDate: today,
        onMonthChanged: (month) => setState(() => displayedMonth = month),
        onToday: () {
          setState(() => displayedMonth = lastMonth);
          widget.onChanged(today);
        },
        child: _days(context),
      ),
    ],
  );

  Widget _days(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    final offset = DateUtils.firstDayOffset(
      displayedMonth.year,
      displayedMonth.month,
      l,
    );
    final count = DateUtils.getDaysInMonth(
      displayedMonth.year,
      displayedMonth.month,
    );
    final rows = (offset + count + 6) ~/ 7;
    final touch = _dayTouch(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth < touch * 7
            ? touch * 7
            : constraints.maxWidth;
        final overflow = width > constraints.maxWidth;
        return Scrollbar(
          controller: _daysScroll,
          thumbVisibility: overflow,
          interactive: true,
          child: SingleChildScrollView(
            controller: _daysScroll,
            scrollDirection: Axis.horizontal,
            child: Padding(
              padding: EdgeInsets.only(bottom: overflow ? 16 : 0),
              child: CalendarGestureSurface(
                onMove: (move) => setState(
                  () => displayedMonth = _navigation.move(displayedMonth, move),
                ),
                child: SizedBox(
                  width: width,
                  child: Column(
                    key: const Key('calendar-days'),
                    children: [
                      Row(
                        children: [
                          for (var i = 0; i < 7; i++)
                            Expanded(
                              child: Center(
                                child: Text(
                                  l.narrowWeekdays[(i + l.firstDayOfWeekIndex) %
                                      7],
                                ),
                              ),
                            ),
                        ],
                      ),
                      for (var row = 0; row < rows; row++)
                        Row(
                          children: [
                            for (var col = 0; col < 7; col++)
                              Expanded(
                                child: _dayCell(
                                  context,
                                  row * 7 + col - offset + 1,
                                  count,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _dayCell(BuildContext context, int day, int count) {
    final style = HajnalStyle.of(context);
    final touch = _dayTouch(context);
    if (day < 1 || day > count) return SizedBox(height: touch);
    final date = DateTime(displayedMonth.year, displayedMonth.month, day);
    final selected = DateUtils.isSameDay(date, widget.date);
    final isToday = DateUtils.isSameDay(date, today);
    final enabled = !date.isAfter(today);
    final text = style.definitions.texts[TextRole.body]!;
    final textSize =
        MediaQuery.textScalerOf(context).scale(text.size) * text.lineHeight;
    final minimum = textSize + style.spacing('dayOutline') * 2;
    final diameter =
        (style.spacing('dayDiameter') < minimum
                ? minimum
                : style.spacing('dayDiameter'))
            .clamp(0.0, touch - style.spacing('dayOutline') * 2);
    return SizedBox(
      height: touch,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: MaterialLocalizations.of(context).formatFullDate(date),
        child: InkWell(
          key: Key('calendar-day-${date.year}-${date.month}-${date.day}'),
          onTap: enabled ? () => widget.onChanged(date) : null,
          customBorder: const CircleBorder(),
          child: Center(
            child: Container(
              width: diameter,
              height: diameter,
              alignment: Alignment.center,
              decoration: style.calendarMarker(
                selected: selected,
                today: isToday,
              ),
              child: Text(
                '$day',
                style: style
                    .text(TextRole.body)
                    .copyWith(
                      color: selected
                          ? style.color('onAccent')
                          : style.color(enabled ? 'primary' : 'secondary'),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
