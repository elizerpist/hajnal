import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/artwork/artwork_catalog.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/meeting_visual.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../application/meeting_store.dart';
import '../application/meetings_controller.dart';
import 'meeting_detail.dart';
import 'meeting_form.dart';

class MeetingsPage extends StatefulWidget {
  const MeetingsPage({
    super.key,
    required this.controller,
    required this.voice,
    required this.openExternal,
    this.trackRoute,
  });
  final MeetingsController controller;
  final VoiceCoordinator? voice;
  final Future<void> Function(String) openExternal;
  final void Function(Future<void>)? trackRoute;
  @override
  State<MeetingsPage> createState() => _MeetingsPageState();
}

class _MeetingsPageState extends State<MeetingsPage> {
  MeetingsController get c => widget.controller;
  Future<void> _edit([MeetingOccurrence? item]) async {
    final result = await Navigator.of(context).push<MeetingDraft>(
      MaterialPageRoute(
        builder: (_) => MeetingForm(day: c.selected, initial: item?.meeting),
      ),
    );
    if (result == null || !mounted) return;
    try {
      await c.save(result, id: item?.meetingId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('A gyűlés mentése nem sikerült. Próbáld újra.'),
          ),
        );
      }
    }
  }

  Future<void> _open(MeetingOccurrence item) async {
    try {
      final id = await c.occurrenceId(item);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MeetingDetailPage(
            store: c.store,
            occurrenceId: id,
            voice: widget.voice,
            openExternal: widget.openExternal,
            onEdit: () => _edit(item),
            trackRoute: widget.trackRoute,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A gyűlés nem nyitható meg.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final style = HajnalStyle.of(context);
      final selected = c.selectedMeetings;
      return Scaffold(
        backgroundColor: style.color('background'),
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 287,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      meetingsArtwork,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -.38),
                    ),
                    DecoratedBox(decoration: MeetingVisual.heroFade(style)),
                  ],
                ),
              ),
              CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 154,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned(
                            left: 4,
                            top: 0,
                            child: BackButton(color: style.color('primary')),
                          ),
                          Positioned(
                            left: 26,
                            top: 42,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Gyűlések',
                                  style: style.text(TextRole.title1),
                                ),
                                Text(
                                  'Közösség. Támogatás.',
                                  style: style.text(TextRole.cardSubtitle),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 20,
                            top: 12,
                            child: Container(
                              decoration: style.card(CardRole.small),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Lista mód',
                                    isSelected: !c.calendar,
                                    style: IconButton.styleFrom(
                                      backgroundColor: style.color(
                                        c.calendar ? 'surface' : 'accent',
                                      ),
                                      foregroundColor: style.color(
                                        c.calendar ? 'accent' : 'onAccent',
                                      ),
                                    ),
                                    onPressed: () => c.switchView(false),
                                    icon: const Icon(Icons.menu),
                                  ),
                                  IconButton(
                                    tooltip: 'Naptár mód',
                                    isSelected: c.calendar,
                                    style: IconButton.styleFrom(
                                      backgroundColor: style.color(
                                        c.calendar ? 'accent' : 'surface',
                                      ),
                                      foregroundColor: style.color(
                                        c.calendar ? 'onAccent' : 'accent',
                                      ),
                                    ),
                                    onPressed: () => c.switchView(true),
                                    icon: const Icon(
                                      Icons.calendar_today_outlined,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 30),
                    sliver: SliverList.list(
                      children: [
                        if (c.error != null)
                          const Text('A gyűlések nem tölthetők be.'),
                        if (c.calendar) ...[
                          _Calendar(c: c),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      DateFormat(
                                        'y. MMMM d., EEEE',
                                        'hu',
                                      ).format(c.selected),
                                      style: style.text(TextRole.cardTitle),
                                    ),
                                    Text(
                                      selected.isEmpty
                                          ? 'Még nincs gyűlés erre a napra'
                                          : '${selected.length} gyűlés ezen a napon',
                                      style: style.text(TextRole.body),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton.filled(
                                tooltip: 'Új gyűlés hozzáadása erre a napra',
                                onPressed: _edit,
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                          if (selected.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'Ezen a napon nincs gyűlés. A + gombbal hozzáadhatsz egyet.',
                                textAlign: TextAlign.center,
                                style: style.text(TextRole.helper),
                              ),
                            ),
                          for (final item in selected)
                            _MeetingCard(item: item, onTap: () => _open(item)),
                        ] else ...[
                          Container(
                            decoration: style.card(CardRole.large),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Gyűléseim',
                                        style: style.text(TextRole.cardTitle),
                                      ),
                                    ),
                                    Text(
                                      'nyugodt áttekintés',
                                      style: MeetingVisual.small(style),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    Expanded(
                                      child: _Count(
                                        '${c.pastMeetings.where((e) => e.attended).length}',
                                        'látogatott',
                                        color: MeetingVisual.open,
                                      ),
                                    ),
                                    Expanded(
                                      child: _Count(
                                        '${c.occurrences.where((e) => e.day.year == c.now().year && e.day.month == c.now().month).length}',
                                        'ebben a hónapban',
                                      ),
                                    ),
                                    Expanded(
                                      child: _Count(
                                        '${c.upcoming.length}',
                                        'közelgő',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _Tab(
                                  label: 'Közelgő (${c.upcoming.length})',
                                  selected: !c.past,
                                  onTap: () => c.selectPast(false),
                                ),
                              ),
                              Expanded(
                                child: _Tab(
                                  label: 'Múltbeli (${c.pastMeetings.length})',
                                  selected: c.past,
                                  onTap: () => c.selectPast(true),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.past
                                      ? 'Múltbeli gyűléseim'
                                      : 'Közelgő gyűléseim',
                                  style: style.text(TextRole.cardTitle),
                                ),
                              ),
                              Text(
                                '${(c.past ? c.pastMeetings : c.upcoming).length} alkalom',
                                style: style.text(TextRole.helper),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if ((c.past ? c.pastMeetings : c.upcoming).isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(18),
                              child: Text('Nincs megjeleníthető gyűlés.'),
                            ),
                          for (final item
                              in c.past ? c.pastMeetings : c.upcoming)
                            _MeetingCard(item: item, onTap: () => _open(item)),
                          if (c.past)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                TextButton(
                                  onPressed: () => c.movePastPage(1),
                                  child: const Text('Korábbi alkalmak'),
                                ),
                                if (c.pastPage > 0)
                                  TextButton(
                                    onPressed: () => c.movePastPage(-1),
                                    child: const Text('Újabb alkalmak'),
                                  ),
                              ],
                            ),
                          OutlinedButton.icon(
                            onPressed: _edit,
                            icon: const Icon(Icons.add),
                            label: const Text('Új gyűlés'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Calendar extends StatelessWidget {
  const _Calendar({required this.c});
  final MeetingsController c;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final first = DateTime(c.month.year, c.month.month, 1);
    final start = first.subtract(Duration(days: first.weekday - 1));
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
                onPressed: () => c.moveMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                DateFormat('y. MMMM', 'hu').format(c.month),
                style: style.text(TextRole.cardTitle),
              ),
              IconButton(
                tooltip: 'Következő hónap',
                onPressed: () => c.moveMonth(1),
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
            itemCount: 42,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 50,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
            ),
            itemBuilder: (context, index) {
              final date = start.add(Duration(days: index));
              final tones = c.occurrences
                  .where((e) => DateUtilsDay.same(e.day, date))
                  .map(
                    (e) => MeetingVisual.tone(
                      isOnline: e.meeting.online,
                      isClosed: e.meeting.closed,
                    ),
                  )
                  .toSet()
                  .take(3)
                  .toList();
              final marked = tones.isNotEmpty;
              final selected = DateUtilsDay.same(c.selected, date);
              return Semantics(
                label:
                    '${DateFormat('y. MMMM d.', 'hu').format(date)}${marked ? ', gyűlés' : ''}',
                selected: selected,
                button: true,
                child: InkWell(
                  onTap: () => c.select(date),
                  child: Container(
                    decoration: style
                        .card(CardRole.small, selected: selected)
                        .copyWith(
                          color: selected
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
                            color: selected
                                ? style.color('onAccent')
                                : date.month == c.month.month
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
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            children: [
              _Legend('Nyitott', MeetingVisual.open),
              _Legend('Zárt', MeetingVisual.closed),
              _Legend('Online', MeetingVisual.online),
            ],
          ),
        ],
      ),
    );
  }
}

class _MeetingCard extends StatelessWidget {
  const _MeetingCard({required this.item, required this.onTap});
  final MeetingOccurrence item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = HajnalStyle.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: s.card(CardRole.large),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 69,
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 5,
                ),
                decoration: s.card(CardRole.small, selected: true),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      DateFormat('EEE', 'hu').format(item.day),
                      style: MeetingVisual.small(s),
                    ),
                    Text('${item.day.day}', style: s.text(TextRole.cardTitle)),
                    Text(
                      DateFormat('MMM', 'hu').format(item.day),
                      style: MeetingVisual.small(s),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 4,
                height: 68,
                decoration: BoxDecoration(
                  color: MeetingVisual.tone(
                    isOnline: item.meeting.online,
                    isClosed: item.meeting.closed,
                  ),
                  borderRadius: s.card(CardRole.small).borderRadius,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.meeting.name, style: MeetingVisual.itemTitle(s)),
                    Text(
                      '${_time(item.startMinute)} · ${item.meeting.online
                          ? 'Online'
                          : item.meeting.location.isEmpty
                          ? 'Helyszín egyeztetés alatt'
                          : item.meeting.location}',
                      style: MeetingVisual.itemBody(s),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        _Tag(item.meeting.closed ? 'Zárt' : 'Nyitott'),
                        _Tag(item.meeting.online ? 'Online' : 'Személyes'),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

String _time(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class _Legend extends StatelessWidget {
  const _Legend(this.label, this.color);
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.circle, size: 8, color: color),
      const SizedBox(width: 4),
      Text(label, style: MeetingVisual.small(HajnalStyle.of(context))),
    ],
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);
  final String label;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return DecoratedBox(
      decoration: style
          .card(CardRole.small, selected: true)
          .copyWith(border: null, boxShadow: const []),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          label,
          style: MeetingVisual.small(
            style,
          ).copyWith(color: style.color('accent')),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.number, this.label, {this.color});
  final String number, label;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return Column(
      children: [
        SizedBox(
          width: 51,
          height: 51,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: .22,
                    strokeWidth: 5,
                    backgroundColor: style.color('selected'),
                    color: color ?? style.color('accent'),
                  ),
                ),
              ),
              Text(number, style: style.text(TextRole.cardTitle)),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          textAlign: TextAlign.center,
          style: MeetingVisual.small(style),
        ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: selected
        ? HajnalStyle.of(context).button(ButtonRole.primary)
        : HajnalStyle.of(context).button(ButtonRole.secondary),
    child: Text(label, textAlign: TextAlign.center),
  );
}
