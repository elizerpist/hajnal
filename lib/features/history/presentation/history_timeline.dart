import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';
import '../../../core/theme/presentation/hajnal_context_menu.dart';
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
  final ValueChanged<int>? onReflection, onPanicNote;
  final void Function(int occurrenceId, int memoryId)? onMeeting;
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
  DateTime? _jumpMonth;
  ScrollableState? _viewport;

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
      _jumpMonth = null;
      if (!_index.months.contains(_month)) _month = _index.months.firstOrNull;
      WidgetsBinding.instance.addPostFrameCallback((_) => _followMonth());
    }
  }

  void _followMonth() {
    ItemPosition? first, last;
    var requestedVisible = false;
    for (final item in _positions.itemPositions.value) {
      if (item.itemTrailingEdge > 0 &&
          item.itemLeadingEdge < 1 &&
          item.index < _index.rows.length) {
        if (first == null || item.index < first.index) first = item;
        if (item.index == _index.rows.length - 1) last = item;
        if (_index.rows[item.index].month == _jumpMonth) {
          requestedVisible = true;
        }
      }
    }
    if (!mounted || first == null) return;
    var month = _index.rows[first.index].month;
    final position = _viewport?.mounted == true ? _viewport!.position : null;
    if (last != null &&
        position != null &&
        position.hasContentDimensions &&
        position.extentAfter == 0) {
      // Positioned-list item edges are rounded and can exceed 1 at the real end.
      final allFit = position.maxScrollExtent == position.minScrollExtent;
      // The physical bottom can show an earlier month above a short final one.
      if (requestedVisible) {
        month = _jumpMonth!;
      } else if (allFit) {
        month = _month ?? month;
      } else {
        month = _index.months.last;
      }
    }
    if (month != _month) setState(() => _month = month);
  }

  void _jump(DateTime month) {
    final target = _index.monthStarts[month];
    if (target == null || !_scroll.isAttached) return;
    setState(() {
      _month = month;
      _jumpMonth = month;
    });
    _scroll.jumpTo(index: target);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewport = _viewport;
      if (!mounted || viewport == null || !viewport.mounted) return;
      final position = viewport.position;
      if (!position.hasContentDimensions) return;
      final endpoint = position.pixels.clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (endpoint != position.pixels) position.jumpTo(endpoint);
    });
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    MaterialLocalizations.of(context).formatMonthYear(_month!),
                    style: HistoryVisual.monthTitle(style),
                  ),
                ),
                if (indexed)
                  HajnalContextMenu<int>(
                    key: const ValueKey('history-index-year'),
                    tooltip: 'Hónapmutató éve: ${_month!.year}',
                    icon: Icon(
                      Icons.keyboard_arrow_down,
                      color: style.color('accent'),
                    ),
                    onSelected: (year) =>
                        _jump(_index.monthsByYear[year]!.first),
                    itemBuilder: (context) => [
                      for (var i = 0; i < _index.years.length; i++) ...[
                        if (i > 0) const PopupMenuDivider(height: 1),
                        hajnalContextMenuItem(
                          context,
                          value: _index.years[i],
                          label: '${_index.years[i]}',
                          icon: _index.years[i] == _month!.year
                              ? Icons.check
                              : Icons.calendar_today_outlined,
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        if (band || indexed) const SizedBox(height: 8),
        Expanded(
          child: SafeArea(
            top: false,
            left: false,
            right: false,
            bottom: indexed,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: (notification) {
                      if (notification.depth == 0) {
                        _viewport = Scrollable.maybeOf(notification.context);
                      }
                      return false;
                    },
                    child: NotificationListener<ScrollStartNotification>(
                      onNotification: (notification) {
                        if (notification.depth == 0 &&
                            notification.dragDetails != null) {
                          _jumpMonth = null;
                        }
                        return false;
                      },
                      child: ScrollConfiguration(
                        behavior: ScrollConfiguration.of(
                          context,
                        ).copyWith(overscroll: false),
                        child: ScrollablePositionedList.builder(
                          key: const Key('history-positioned-list'),
                          itemScrollController: _scroll,
                          itemPositionsListener: _positions,
                          itemCount: _index.rows.length,
                          addAutomaticKeepAlives: false,
                          physics: indexed
                              ? const BouncingScrollPhysics(
                                  parent: AlwaysScrollableScrollPhysics(),
                                )
                              : null,
                          padding: indexed
                              ? EdgeInsets.zero
                              : const EdgeInsets.only(bottom: 16),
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
                                          style: HistoryVisual.monthTitle(
                                            style,
                                          ),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: HistoryVisual.spineWidth(
                                          context,
                                        ),
                                        child: row.firstInDay
                                            ? Semantics(
                                                header: true,
                                                label: MaterialLocalizations.of(
                                                  context,
                                                ).formatFullDate(row.date),
                                                child: ExcludeSemantics(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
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
                                          padding: const EdgeInsets.only(
                                            left: 8,
                                          ),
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
                  ),
                ),
                if (indexed) ...[
                  const SizedBox(width: 4),
                  SizedBox(
                    width: HistoryVisual.monthIndexWidth(context),
                    child: HistoryMonthIndex(
                      monthsByYear: _index.monthsByYear,
                      selected: _month!,
                      onSelect: _jump,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
