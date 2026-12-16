import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';
import '../application/history_store.dart';
import '../application/history_timeline_rows.dart';
import 'history_event_list.dart';
import 'history_event_tile.dart';
import 'history_event_menu.dart';
import '../application/history_controller.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import 'history_month_index.dart';

enum HistoryListLayout {
  original('Eredeti'),
  monthBand('Hónapsáv'),
  dateSpine('Dátumgerinc'),
  monthIndex('Hónapmutató');

  const HistoryListLayout(this.label);
  final String label;
}

class HistoryTimeline extends StatefulWidget {
  const HistoryTimeline({
    super.key,
    required this.events,
    required this.rows,
    required this.layout,
    this.active = true,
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
  final List<HistoryEvent> events;
  final HistoryTimelineRows rows;
  final HistoryListLayout layout;
  final bool active;
  final HistoryEventType? filter;
  final ValueChanged<HistoryEventType>? onTypeTap;
  final ValueChanged<int>? onReflection, onMeeting, onPanicNote;
  final Future<void> Function(HistoryEvent)? onDelete;
  final ValueChanged<int>? onPractice;
  final HistoryEventRename? onRename;
  final HistoryController? controller;
  final VoiceCoordinator? voice;
  @override
  State<HistoryTimeline> createState() => _HistoryTimelineState();
}

class _HistoryTimelineState extends State<HistoryTimeline> {
  final _scroll = ItemScrollController();
  final _positions = ItemPositionsListener.create();
  HistoryTimelineRows get _index => widget.rows;
  DateTime? _month;

  @override
  void initState() {
    super.initState();
    _month = _index.months.firstOrNull;
    _positions.itemPositions.addListener(_followMonth);
  }

  @override
  void didUpdateWidget(covariant HistoryTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.rows, oldWidget.rows)) {
      if (!_index.months.contains(_month)) _month = _index.months.firstOrNull;
      WidgetsBinding.instance.addPostFrameCallback((_) => _followMonth());
    }
  }

  void _followMonth() {
    int? first;
    for (final item in _positions.itemPositions.value) {
      if (item.itemTrailingEdge > 0 &&
          item.itemLeadingEdge < 1 &&
          item.index < _index.rows.length &&
          (first == null || item.index < first)) {
        first = item.index;
      }
    }
    if (!mounted || first == null) return;
    final month = _index.rows[first].month;
    if (month != _month) setState(() => _month = month);
  }

  void _jump(DateTime month) {
    final target = _index.monthStarts[month];
    if (target == null || !_scroll.isAttached) return;
    _scroll.jumpTo(index: target);
  }

  @override
  void dispose() {
    _positions.itemPositions.removeListener(_followMonth);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.events.isEmpty) {
      return HistoryEventList(events: widget.events, filter: widget.filter);
    }
    final style = HajnalStyle.of(context);
    final band = widget.layout == HistoryListLayout.monthBand;
    final indexed = widget.layout == HistoryListLayout.monthIndex;
    final local = Localizations.localeOf(context).toLanguageTag();
    return Column(
      key: ValueKey('history-timeline-${widget.layout.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (band || indexed)
          Container(
            key: const ValueKey('history-current-month'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: band ? HistoryVisual.monthBand(style) : null,
            child: Text(
              MaterialLocalizations.of(context).formatMonthYear(_month!),
              style: HistoryVisual.monthTitle(style),
            ),
          ),
        if (band || indexed) const SizedBox(height: 8),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) =>
                      ScrollablePositionedList.builder(
                        key: const Key('history-positioned-list'),
                        itemScrollController: _scroll,
                        itemPositionsListener: _positions,
                        itemCount: _index.rows.length,
                        addAutomaticKeepAlives: false,
                        // A short final month must also be able to reach the top.
                        padding: EdgeInsets.only(
                          bottom: indexed ? constraints.maxHeight : 16,
                        ),
                        itemBuilder: (context, index) {
                          final row = _index.rows[index];
                          final spine =
                              widget.layout == HistoryListLayout.dateSpine;
                          Widget child;
                          switch (row.kind) {
                            case HistoryTimelineRowKind.month:
                              child = (band || indexed)
                                  ? const SizedBox(height: 4)
                                  : Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      child: Text(
                                        MaterialLocalizations.of(
                                          context,
                                        ).formatMonthYear(row.date),
                                        style: HistoryVisual.monthTitle(style),
                                      ),
                                    );
                            case HistoryTimelineRowKind.day:
                              child = spine
                                  ? const SizedBox.shrink()
                                  : Padding(
                                      padding: const EdgeInsets.only(
                                        top: 14,
                                        bottom: 8,
                                      ),
                                      child: Text(
                                        DateFormat(
                                          'MMMM d. · EEEE',
                                          local,
                                        ).format(row.date),
                                        style: HistoryVisual.dayTitle(style),
                                      ),
                                    );
                            case HistoryTimelineRowKind.event:
                              child = Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: HistoryEventTile(
                                  key: ValueKey(historyEventKey(row.event!)),
                                  event: row.event!,
                                  active: widget.active,
                                  showDate: false,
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
                                ),
                              );
                              if (spine) {
                                child = Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: HistoryVisual.spineWidth(context),
                                      child: row.firstInDay
                                          ? Semantics(
                                              header: true,
                                              label: MaterialLocalizations.of(
                                                context,
                                              ).formatFullDate(row.date),
                                              child: ExcludeSemantics(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      '${row.date.day}',
                                                      style:
                                                          HistoryVisual.dayNumber(
                                                            style,
                                                          ),
                                                    ),
                                                    Text(
                                                      DateFormat(
                                                        'E',
                                                        local,
                                                      ).format(row.date),
                                                      style:
                                                          HistoryVisual.caption(
                                                            style,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            )
                                          : null,
                                    ),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.only(left: 8),
                                        decoration: BoxDecoration(
                                          border: Border(
                                            left: BorderSide(
                                              color: style
                                                  .color('accent')
                                                  .withValues(alpha: .4),
                                            ),
                                          ),
                                        ),
                                        child: child,
                                      ),
                                    ),
                                  ],
                                );
                              }
                          }
                          return KeyedSubtree(
                            key: ValueKey(('timeline-row', row.key)),
                            child: child,
                          );
                        },
                      ),
                ),
              ),
              if (indexed) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: HistoryVisual.monthIndexWidth(context),
                  child: HistoryMonthIndex(
                    monthsByYear: _index.monthsByYear,
                    years: _index.years,
                    selected: _month!,
                    onSelect: _jump,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
