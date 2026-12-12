import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';

/// The index emits month intents; the viewport owns all actual scrolling.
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
  DateTime? _dragged;
  void _drag(double y, double height, List<DateTime> months) {
    final index = (y / height * months.length).floor().clamp(
      0,
      months.length - 1,
    );
    final month = months[index];
    if (month == _dragged) return;
    _dragged = month;
    widget.onSelect(month);
  }

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final months = widget.monthsByYear[widget.selected.year]!;
    final local = Localizations.localeOf(context).toLanguageTag();
    return Column(
      children: [
        if (widget.years.length > 1)
          PopupMenuButton<int>(
            key: const ValueKey('history-index-year'),
            tooltip: 'Hónapmutató éve',
            initialValue: widget.selected.year,
            onSelected: (year) =>
                widget.onSelect(widget.monthsByYear[year]!.first),
            itemBuilder: (_) => [
              for (final year in widget.years)
                CheckedPopupMenuItem(
                  value: year,
                  checked: year == widget.selected.year,
                  child: Text('$year'),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${widget.selected.year}',
                    style: HistoryVisual.caption(style),
                  ),
                  const Icon(Icons.arrow_drop_down, size: 12),
                ],
              ),
            ),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: months.length > 1
                  ? (event) => _drag(
                      event.localPosition.dy,
                      constraints.maxHeight,
                      months,
                    )
                  : null,
              onVerticalDragUpdate: months.length > 1
                  ? (event) => _drag(
                      event.localPosition.dy,
                      constraints.maxHeight,
                      months,
                    )
                  : null,
              onVerticalDragEnd: months.length > 1
                  ? (_) => _dragged = null
                  : null,
              onVerticalDragCancel: months.length > 1
                  ? () => _dragged = null
                  : null,
              child: Column(
                children: [
                  for (final month in months)
                    Expanded(
                      child: Semantics(
                        key: ValueKey(
                          'history-index-${month.year}-${month.month}',
                        ),
                        label:
                            'Ugrás: ${MaterialLocalizations.of(context).formatMonthYear(month)}',
                        button: true,
                        selected: month == widget.selected,
                        onTap: () => widget.onSelect(month),
                        child: ExcludeSemantics(
                          child: InkWell(
                            onTap: () => widget.onSelect(month),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                border: Border(
                                  left: BorderSide(
                                    width: month == widget.selected ? 3 : 1,
                                    color: style
                                        .color('accent')
                                        .withValues(
                                          alpha: month == widget.selected
                                              ? 1
                                              : .3,
                                        ),
                                  ),
                                ),
                              ),
                              child: Text(
                                DateFormat('MMM', local).format(month),
                                maxLines: 1,
                                style: HistoryVisual.indexLabel(
                                  style,
                                  month == widget.selected,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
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
