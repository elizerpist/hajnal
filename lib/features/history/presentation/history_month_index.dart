import 'package:flutter/material.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';

/// The index emits only existing month targets; the viewport owns scrolling.
class HistoryMonthIndex extends StatefulWidget {
  const HistoryMonthIndex({
    super.key,
    required this.monthsByYear,
    required this.years,
    required this.selected,
    required this.onSelect,
  });
  final Map<int, List<DateTime>> monthsByYear;
  final List<int> years;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  @override
  State<HistoryMonthIndex> createState() => _HistoryMonthIndexState();
}

class _HistoryMonthIndexState extends State<HistoryMonthIndex> {
  static const _letters = [
    'J',
    'F',
    'M',
    'Á',
    'M',
    'J',
    'J',
    'A',
    'S',
    'O',
    'N',
    'D',
  ];
  DateTime? _dragged;
  void _drag(double y, double height, Set<DateTime> targets) {
    if (height <= 0) return;
    final month = DateTime(
      widget.selected.year,
      (y / height * 12).floor().clamp(0, 11) + 1,
    );
    if (month == _dragged) return;
    _dragged = month;
    if (targets.contains(month)) widget.onSelect(month);
  }

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final year = widget.selected.year;
    final targets = (widget.monthsByYear[year] ?? const <DateTime>[]).toSet();
    return Column(
      children: [
        if (widget.years.length > 1)
          PopupMenuButton<int>(
            key: const ValueKey('history-index-year'),
            tooltip: 'Hónapmutató éve: $year',
            icon: const Icon(Icons.more_vert),
            constraints: const BoxConstraints(minWidth: 160),
            initialValue: year,
            onSelected: (year) =>
                widget.onSelect(widget.monthsByYear[year]!.first),
            itemBuilder: (_) => [
              for (final value in widget.years)
                CheckedPopupMenuItem(
                  value: value,
                  checked: value == year,
                  child: Text('$value'),
                ),
            ],
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: (event) =>
                  _drag(event.localPosition.dy, constraints.maxHeight, targets),
              onVerticalDragUpdate: (event) =>
                  _drag(event.localPosition.dy, constraints.maxHeight, targets),
              onVerticalDragEnd: (_) => _dragged = null,
              onVerticalDragCancel: () => _dragged = null,
              child: Stack(
                children: [
                  Positioned(
                    left: 8.5,
                    top: constraints.maxHeight / 24,
                    bottom: constraints.maxHeight / 24,
                    width: 1,
                    child: ColoredBox(
                      color: style.color('accent').withValues(alpha: .25),
                    ),
                  ),
                  Column(
                    children: [
                      for (var number = 1; number <= 12; number++)
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final month = DateTime(year, number);
                              final enabled = targets.contains(month);
                              final selected = month == widget.selected;
                              return Semantics(
                                key: ValueKey('history-index-$year-$number'),
                                label:
                                    'Ugrás: ${MaterialLocalizations.of(context).formatMonthYear(month)}',
                                button: true,
                                enabled: enabled,
                                selected: selected,
                                onTap: enabled
                                    ? () => widget.onSelect(month)
                                    : null,
                                child: ExcludeSemantics(
                                  child: InkWell(
                                    onTap: enabled
                                        ? () => widget.onSelect(month)
                                        : null,
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 18,
                                          child: Center(
                                            child: Container(
                                              key: ValueKey(
                                                'history-index-dot-$year-$number',
                                              ),
                                              width: selected ? 8 : 4,
                                              height: selected ? 8 : 4,
                                              decoration:
                                                  HistoryVisual.indexDot(
                                                    style,
                                                    selected: selected,
                                                    enabled: enabled,
                                                  ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              _letters[number - 1],
                                              textAlign: TextAlign.center,
                                              maxLines: 1,
                                              style: HistoryVisual.indexLabel(
                                                style,
                                                selected,
                                                enabled: enabled,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
