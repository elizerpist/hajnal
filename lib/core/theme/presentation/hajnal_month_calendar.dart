import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../domain/style_roles.dart';
import '../hajnal_theme.dart';
import '../meeting_visual.dart';

class HajnalMonthCalendar extends StatelessWidget {
  const HajnalMonthCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.onMoveMonth,
    required this.onSelect,
    required this.markers,
    required this.markerLabel,
    this.dayExtent = 50,
    this.daySpacing = 5,
    this.showAdjacentDays = true,
    this.footer,
  });
  final DateTime month, selected;
  final ValueChanged<int> onMoveMonth;
  final ValueChanged<DateTime> onSelect;
  final Iterable<Color> Function(DateTime) markers;
  final String markerLabel;
  final double dayExtent, daySpacing;
  final bool showAdjacentDays;
  final Widget? footer;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final first = DateTime(month.year, month.month, 1);
    return Container(
      decoration: style.card(CardRole.large),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Előző hónap',
                onPressed: () => onMoveMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                DateFormat('y. MMMM', 'hu').format(month),
                style: style.text(TextRole.cardTitle),
              ),
              IconButton(
                tooltip: 'Következő hónap',
                onPressed: () => onMoveMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final day in const [
                  'H',
                  'K',
                  'Sze',
                  'Cs',
                  'P',
                  'Szo',
                  'V',
                ])
                  Text(day, style: MeetingVisual.small(style)),
              ],
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: showAdjacentDays
                ? 42
                : ((first.weekday -
                              1 +
                              DateUtils.getDaysInMonth(
                                month.year,
                                month.month,
                              ) +
                              6) ~/
                          7) *
                      7,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: dayExtent,
              mainAxisSpacing: daySpacing,
              crossAxisSpacing: daySpacing,
            ),
            itemBuilder: (context, index) {
              final date = DateTime(
                month.year,
                month.month,
                index - first.weekday + 2,
              );
              if (!showAdjacentDays && date.month != month.month) {
                return const SizedBox.shrink();
              }
              final tones = markers(date).toSet().take(3).toList();
              final marked = tones.isNotEmpty;
              final isSelected = DateUtils.isSameDay(selected, date);
              return Semantics(
                label:
                    '${DateFormat('y. MMMM d.', 'hu').format(date)}${marked ? ', $markerLabel' : ''}',
                selected: isSelected,
                button: true,
                child: InkWell(
                  onTap: () => onSelect(date),
                  child: Container(
                    decoration: style
                        .card(CardRole.small, selected: isSelected)
                        .copyWith(
                          color: isSelected
                              ? style.color('accent')
                              : style.color('surface'),
                          boxShadow: const [],
                        ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${date.day}',
                          style: MeetingVisual.calendarDay(style).copyWith(
                            color: isSelected
                                ? style.color('onAccent')
                                : date.month == month.month
                                ? null
                                : style.color('secondary'),
                          ),
                        ),
                        if (marked)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (final tone in tones)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 1,
                                  ),
                                  child: Icon(
                                    Icons.circle,
                                    size: 5,
                                    color: tone,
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
          if (footer != null) ...[const SizedBox(height: 16), footer!],
        ],
      ),
    );
  }
}
