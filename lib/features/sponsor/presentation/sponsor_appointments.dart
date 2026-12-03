import '../application/time_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/artwork/artwork_catalog.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';
import '../../../core/theme/meeting_visual.dart';
import '../../../core/theme/presentation/hajnal_month_calendar.dart';
import '../../../core/theme/presentation/hajnal_view_switch.dart';
import '../application/sponsor_controller.dart';
import '../application/sponsor_store.dart';

class SponsorAppointmentsPage extends StatefulWidget {
  const SponsorAppointmentsPage({
    super.key,
    required this.controller,
    this.timePicker,
  });
  final SponsorController controller;
  final TimePicker? timePicker;

  @override
  State<SponsorAppointmentsPage> createState() =>
      _SponsorAppointmentsPageState();
}

class _SponsorAppointmentsPageState extends State<SponsorAppointmentsPage> {
  late DateTime selected = DateUtils.dateOnly(DateTime.now());
  late DateTime month = DateTime(selected.year, selected.month);
  bool calendar = true;
  bool saving = false;

  Future<void> _add() async {
    if (saving) return;
    final controller = widget.controller;
    final today = DateUtils.dateOnly(DateTime.now());
    if (selected.isBefore(today)) return;
    final windows = controller.availability.where(
      (w) => w.weekday == selected.weekday && w.enabled,
    );
    if (controller.profile?.anytime == false && windows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A szponzor ezen a napon nem elérhető.')),
      );
      return;
    }
    final initialMinute = controller.profile?.anytime == false
        ? windows.first.startMinute
        : 18 * 60;
    int? minute;
    if (widget.timePicker case final picker?) {
      final result = await picker.pick(initialMinute);
      if (!mounted || controller.closed) return;
      if (result case TimePicked(:final minuteOfDay)) {
        minute = minuteOfDay;
      } else if (result case TimePickFailed(:final message)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } else {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(
          hour: initialMinute ~/ 60,
          minute: initialMinute % 60,
        ),
      );
      if (time != null) minute = time.hour * 60 + time.minute;
    }
    if (minute == null || !mounted || controller.closed) return;
    setState(() => saving = true);
    try {
      await controller.saveAppointment(selected, minute);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Az időpontot elmentettük.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Az időpont nem menthető. Ellenőrizd az elérhetőséget.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String _time(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final style = HajnalStyle.of(context);
      final now = DateTime.now();
      final today = DateUtils.dateOnly(now);
      final groups = widget.controller.appointmentGroups(now, selected);
      final selectedItems = groups.onDay;
      final future = groups.upcoming;
      final past = groups.past;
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
                      sponsorArtwork,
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
                                  'Legközelebb',
                                  style: style.text(TextRole.title1),
                                ),
                                Text(
                                  'Idő, ami neked is jó.',
                                  style: style.text(TextRole.cardSubtitle),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 20,
                            top: 12,
                            child: HajnalViewSwitch(
                              firstLabel: 'Lista mód',
                              secondLabel: 'Naptár mód',
                              firstIcon: Icons.menu,
                              secondIcon: Icons.calendar_today_outlined,
                              secondSelected: calendar,
                              onChanged: (v) => setState(() => calendar = v),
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
                        if (widget.controller.error != null)
                          const Text('Az időpontok nem tölthetők be.'),
                        if (calendar) ...[
                          HajnalMonthCalendar(
                            month: month,
                            selected: selected,
                            dayExtent: 38,
                            daySpacing: 4,
                            showAdjacentDays: false,
                            onMoveMonth: (n) => setState(
                              () => month = DateUtils.addMonthsToMonthDate(
                                month,
                                n,
                              ),
                            ),
                            onSelect: (date) => setState(() {
                              selected = DateUtils.dateOnly(date);
                              month = DateTime(date.year, date.month);
                            }),
                            markerLabel: 'szponzori alkalom',
                            markers: (date) => groups.days.contains(date)
                                ? [HistoryVisual.sponsorIcon]
                                : const [],
                            footer: SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: saving || selected.isBefore(today)
                                    ? null
                                    : _add,
                                child: const Text('Új találkozó erre a napra'),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            decoration: style.card(CardRole.large),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DateFormat(
                                    'y. MMMM d., EEEE',
                                    'hu',
                                  ).format(selected),
                                  style: style.text(TextRole.cardTitle),
                                ),
                                Text(
                                  selectedItems.isEmpty
                                      ? 'Ezen a napon még nincs rögzített alkalom.'
                                      : '${selectedItems.length} alkalom ezen a napon',
                                  style: style.text(TextRole.helper),
                                ),
                                for (final item in selectedItems)
                                  _AppointmentCard(
                                    item: item,
                                    time: _time(item.minute),
                                  ),
                              ],
                            ),
                          ),
                        ] else ...[
                          InkWell(
                            onTap: () => setState(() => calendar = true),
                            child: Container(
                              decoration: style.card(CardRole.large),
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    color: style.color('accent'),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Következő beszélgetés',
                                          style: style.text(TextRole.helper),
                                        ),
                                        Text(
                                          future.isEmpty
                                              ? 'Még nincs időpont'
                                              : '${DateFormat('y. MMMM d.', 'hu').format(future.first.localDate)} · ${_time(future.first.minute)}',
                                          style: style.text(TextRole.cardTitle),
                                        ),
                                        Text(
                                          future.isEmpty
                                              ? 'A naptárban választhatsz egyet.'
                                              : '${widget.controller.profile?.name ?? ''} · közös idő',
                                          style: style.text(TextRole.helper),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right,
                                    color: style.color('accent'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Korábbi alkalmak',
                                  style: style.text(TextRole.cardTitle),
                                ),
                              ),
                              Text(
                                '${past.length} alkalom',
                                style: style.text(TextRole.helper),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (past.isEmpty)
                            Text(
                              'Még nincs korábbi időpont.',
                              style: style.text(TextRole.helper),
                            ),
                          for (final item in past)
                            _AppointmentCard(
                              item: item,
                              time: _time(item.minute),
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

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({required this.item, required this.time});
  final SponsorAppointment item;
  final String time;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: style.card(CardRole.content),
      child: Row(
        children: [
          SizedBox(
            width: 50,
            child: Column(
              children: [
                Text(
                  DateFormat('EEE', 'hu').format(item.localDate),
                  style: style.text(TextRole.helper),
                ),
                Text(
                  '${item.localDate.day}',
                  style: style.text(TextRole.cardTitle),
                ),
                Text(
                  DateFormat('MMM', 'hu').format(item.localDate),
                  style: style.text(TextRole.helper),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Beszélgetés a szponzorommal',
                  style: style.text(TextRole.cardTitle),
                ),
                Text(
                  '$time · Előre egyeztetett időpont',
                  style: style.text(TextRole.helper),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
