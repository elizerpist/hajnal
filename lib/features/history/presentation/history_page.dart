import 'package:flutter/material.dart';
import '../../../core/artwork/artwork_catalog.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_components.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';
import '../application/history_controller.dart';
import '../application/history_store.dart';
import '../application/history_timeline_rows.dart';
import 'history_calendar.dart';
import 'history_event_list.dart';
import 'history_deletion_dialog.dart';
import 'history_event_appearance.dart';
import 'history_switch.dart';
import 'history_timeline.dart';
import '../../../core/voice/application/voice_coordinator.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({
    super.key,
    required this.controller,
    this.onPanicNote,
    this.onReflection,
    this.onMeeting,
    this.onPractice,
    this.voice,
  });
  final HistoryController controller;
  final ValueChanged<int>? onReflection;
  final ValueChanged<int>? onPanicNote;
  final ValueChanged<int>? onMeeting;
  final ValueChanged<int>? onPractice;
  final VoiceCoordinator? voice;
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  PageController? _pages;
  bool _calendar = false;
  HistoryListLayout _layout = HistoryListLayout.original;

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final c = widget.controller;
      if (c.loading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (c.error != null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Az idővonal nem tölthető be.')),
        );
      }
      if (c.periods.isEmpty) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Még nincs időszak.')),
        );
      }
      final index = c.periods
          .indexWhere((p) => p.id == c.selectedId)
          .clamp(0, c.periods.length - 1);
      _pages ??= PageController(initialPage: index);
      if (_pages!.hasClients &&
          _pages!.page?.round() != index &&
          !(_pages!.position.isScrollingNotifier.value)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              _pages!.hasClients &&
              !_pages!.position.isScrollingNotifier.value) {
            _pages!.jumpToPage(index);
          }
        });
      }
      return Scaffold(
        backgroundColor: HajnalStyle.of(context).color('background'),
        body: Stack(
          children: [
            PageView.builder(
              key: const Key('history-pager'),
              controller: _pages,
              itemCount: c.periods.length,
              onPageChanged: (index) {
                if (index >= 0 && index < c.periods.length) {
                  c.select(c.periods[index].id);
                }
              },
              itemBuilder: (context, index) {
                final period = c.periods[index];
                return _HistoryChapter(
                  key: ValueKey(period.id),
                  controller: c,
                  period: period,
                  calendar: _calendar,
                  layout: _layout,
                  onPanicNote: widget.onPanicNote,
                  onReflection: widget.onReflection,
                  onMeeting: widget.onMeeting,
                  onPractice: widget.onPractice,
                  voice: widget.voice,
                );
              },
            ),
            if (!_calendar)
              Positioned(
                top: HistoryVisual.infoTopFor(context) - 48,
                right: 20,
                child: PopupMenuButton<HistoryListLayout>(
                  tooltip: 'Lista elrendezése',
                  initialValue: _layout,
                  onSelected: (layout) => setState(() => _layout = layout),
                  icon: const Icon(Icons.view_list_outlined),
                  itemBuilder: (_) => [
                    for (final layout in HistoryListLayout.values)
                      CheckedPopupMenuItem(
                        value: layout,
                        checked: layout == _layout,
                        child: Text(layout.label),
                      ),
                  ],
                ),
              ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              left: 8,
              right: 20,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HajnalNavigationIcon(
                    icon: Icons.arrow_back,
                    label: 'Vissza',
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Történetem',
                          style: HistoryVisual.heroTitle(
                            HajnalStyle.of(context),
                          ),
                        ),
                        Text(
                          'Fejezeteim és emlékeim',
                          style: HajnalStyle.of(context).text(TextRole.helper),
                        ),
                      ],
                    ),
                  ),
                  HajnalViewSwitch(
                    firstLabel: 'Idővonal',
                    secondLabel: 'Naptár',
                    firstIcon: Icons.menu,
                    secondIcon: Icons.calendar_today_outlined,
                    secondSelected: _calendar,
                    onChanged: (value) => setState(() => _calendar = value),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _HistoryChapter extends StatefulWidget {
  const _HistoryChapter({
    super.key,
    required this.controller,
    required this.period,
    required this.calendar,
    required this.layout,
    this.onPanicNote,
    this.onReflection,
    this.onMeeting,
    this.onPractice,
    this.voice,
  });
  final HistoryController controller;
  final HistoryPeriod period;
  final bool calendar;
  final HistoryListLayout layout;
  final ValueChanged<int>? onReflection;
  final ValueChanged<int>? onPanicNote;
  final ValueChanged<int>? onMeeting;
  final ValueChanged<int>? onPractice;
  final VoiceCoordinator? voice;
  @override
  State<_HistoryChapter> createState() => _HistoryChapterState();
}

class _HistoryChapterState extends State<_HistoryChapter> {
  bool _expanded = false;
  List<HistoryEvent>? _indexedEvents;
  HistoryTimelineRows? _timelineRows;

  HistoryTimelineRows _rows(List<HistoryEvent> events) {
    if (!identical(events, _indexedEvents)) {
      _indexedEvents = events;
      _timelineRows = HistoryTimelineRows(events);
    }
    return _timelineRows!;
  }

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final p = widget.period;
    final c = widget.controller;
    final events = c.visibleEvents(p);
    final filter = c.filter;
    final infoTop = HistoryVisual.infoTopFor(context);
    final introduction = <Widget>[
      ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: HistoryVisual.cardMaxHeight(
            context,
            infoTop,
            events.length,
          ),
        ),
        child: SingleChildScrollView(
          child: AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 280),
            alignment: Alignment.topCenter,
            child: Container(
              key: const Key('history-period-card'),
              constraints: const BoxConstraints(minHeight: 102),
              decoration: style
                  .card(CardRole.content)
                  .copyWith(borderRadius: HistoryVisual.infoCorner),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () => setState(() => _expanded = !_expanded),
                    borderRadius: HistoryVisual.infoCorner,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.isScrollFixture
                                      ? 'LEZÁRT TESZTIDŐSZAK'
                                      : p.active
                                      ? 'JELENLEGI IDŐSZAK'
                                      : 'LEZÁRT IDŐSZAK',
                                  style: HistoryVisual.heading(style),
                                ),
                                Text(
                                  '${widget.controller.days(p)} nap tiszta',
                                  style: HistoryVisual.periodDays(style),
                                ),
                                Text(
                                  '${historyDate(context, p.start)} – ${p.active ? 'jelenleg' : historyDate(context, p.closedAt!.toLocal())}',
                                  style: style.text(TextRole.helper),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 27,
                                backgroundColor: style.color('selected'),
                                child: Icon(
                                  Icons.eco_outlined,
                                  color: style.color('accent'),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 64,
                                    child: Text(
                                      'Számokban',
                                      textAlign: TextAlign.center,
                                      style: HistoryVisual.caption(style),
                                    ),
                                  ),
                                  Icon(
                                    _expanded
                                        ? Icons.keyboard_arrow_up
                                        : Icons.keyboard_arrow_down,
                                    size: 12,
                                    color: style.color('secondary'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_expanded)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Divider(),
                          Text(
                            'Idővonalam számokban',
                            style: style.text(TextRole.helper),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final type in HistoryEventType.filterable)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 7),
                                    child: _HistoryMetric(
                                      type: type,
                                      count: switch (type) {
                                        HistoryEventType.note => p.notes.length,
                                        HistoryEventType.practice =>
                                          p.practices.length,
                                        HistoryEventType.reflection =>
                                          p.reflections.length,
                                        HistoryEventType.meeting =>
                                          p.meetings.length,
                                        HistoryEventType.sponsor =>
                                          p.sponsorTopics.length,
                                        _ => 0,
                                      },
                                      selected: type == filter,
                                      onTap: () => c.toggleFilter(type),
                                    ),
                                  ),
                                ),
                              if (!p.active && c.deletion != null) ...[
                                IconButton(
                                  tooltip: 'Időszak törlése',
                                  icon: const Icon(Icons.delete_outline),
                                  color: HistoryVisual.deletionIcon,
                                  onPressed: () => confirmHistoryDeletion(
                                    context,
                                    title: 'Időszak törlése?',
                                    message:
                                        '${historyDate(context, p.start)} – ${historyDate(context, p.closedAt!.toLocal())}\n\nAz időszak és valamennyi hozzá tartozó jegyzet, reflexió, gyűlésrészvétel, szponzorral megbeszélt téma, Gyakorlat és hangmemó végleg törlődik. A gyűlések ütemezése megmarad.',
                                    action: 'Időszak törlése',
                                    onConfirm: () =>
                                        widget.controller.deletePeriod(p.id),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 28),
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Az utam pillanatai',
                  style: style.text(TextRole.cardTitle),
                ),
                Text(
                  filter == null
                      ? '${events.length} esemény'
                      : '${events.length} esemény · ${HistoryEventAppearance.of(filter, style).label}',
                  style: style.text(TextRole.helper),
                ),
              ],
            ),
          ),
          if (filter != null)
            IconButton(
              icon: const Icon(Icons.filter_alt_off_outlined),
              tooltip: 'Szűrés törlése',
              onPressed: () => c.toggleFilter(filter),
            )
          else
            Icon(Icons.bar_chart, color: style.color('secondary')),
        ],
      ),
      const SizedBox(height: 12),
    ];
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: HistoryVisual.heroHeight,
          child: ShaderMask(
            shaderCallback: (bounds) =>
                HistoryVisual.heroFade.createShader(bounds),
            blendMode: BlendMode.dstIn,
            child: Opacity(
              opacity: p.active ? 1 : .68,
              child: ColorFiltered(
                colorFilter: p.active
                    ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                    : HistoryVisual.grayscale,
                child: Image.asset(
                  historyArtwork,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(18, infoTop, 18, 0),
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.calendar &&
                    widget.layout != HistoryListLayout.original)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight * .4,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: introduction,
                      ),
                    ),
                  )
                else
                  ...introduction,
                Expanded(
                  child: widget.calendar
                      ? HistoryCalendar(
                          key: ValueKey('calendar-${p.id}'),
                          events: events,
                          active: p.active,
                          filter: filter,
                          onTypeTap: c.toggleFilter,
                          onDelete: c.deletion == null ? null : c.deleteEvent,
                          onMeeting: widget.onMeeting,
                          onPractice: p.isScrollFixture
                              ? null
                              : widget.onPractice,
                          voice: widget.voice,
                          controller: c,
                          onRename: c.renaming == null || p.isScrollFixture
                              ? null
                              : c.renameEvent,
                          onPanicNote: p.isScrollFixture
                              ? null
                              : widget.onPanicNote,
                          onReflection: p.isScrollFixture
                              ? null
                              : widget.onReflection,
                          today: widget.controller.now(),
                          initialDate: p.active
                              ? widget.controller.now()
                              : p.start,
                        )
                      : widget.layout != HistoryListLayout.original
                      ? HistoryTimeline(
                          key: ValueKey((p.id, filter, widget.layout)),
                          events: events,
                          layout: widget.layout,
                          rows: _rows(events),
                          active: p.active,
                          filter: filter,
                          onTypeTap: widget.controller.toggleFilter,
                          onDelete: c.deletion == null ? null : c.deleteEvent,
                          onMeeting: widget.onMeeting,
                          onPractice: p.isScrollFixture
                              ? null
                              : widget.onPractice,
                          voice: widget.voice,
                          controller: c,
                          onRename: c.renaming == null || p.isScrollFixture
                              ? null
                              : c.renameEvent,
                          onPanicNote: p.isScrollFixture
                              ? null
                              : widget.onPanicNote,
                          onReflection: p.isScrollFixture
                              ? null
                              : widget.onReflection,
                        )
                      : HistoryEventList(
                          events: events,
                          active: p.active,
                          key: ValueKey((p.id, filter)),
                          filter: filter,
                          onTypeTap: widget.controller.toggleFilter,
                          onDelete: c.deletion == null ? null : c.deleteEvent,
                          onMeeting: widget.onMeeting,
                          onPractice: p.isScrollFixture
                              ? null
                              : widget.onPractice,
                          voice: widget.voice,
                          controller: c,
                          onRename: c.renaming == null || p.isScrollFixture
                              ? null
                              : c.renameEvent,
                          onPanicNote: p.isScrollFixture
                              ? null
                              : widget.onPanicNote,
                          onReflection: p.isScrollFixture
                              ? null
                              : widget.onReflection,
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HistoryMetric extends StatelessWidget {
  const _HistoryMetric({
    required this.type,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final HistoryEventType type;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final appearance = HistoryEventAppearance.of(type, style);
    return Container(
      key: ValueKey(('history-metric', type)),
      width: 80,
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 5),
      decoration: style.card(CardRole.content),
      child: Column(
        children: [
          HistoryEventIcon(
            appearance: appearance,
            circular: false,
            selected: selected,
            onTap: onTap,
          ),
          Text('$count', style: style.text(TextRole.cardTitle)),
          Text(
            type == HistoryEventType.sponsor ? 'Szponzor' : appearance.label,
            textAlign: TextAlign.center,
            style: HistoryVisual.caption(style),
          ),
        ],
      ),
    );
  }
}
