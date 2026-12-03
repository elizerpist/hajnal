import '../../onboarding/application/date_picker.dart';
import '../application/time_picker.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/artwork/artwork_catalog.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/sponsor_visual.dart';
import '../application/contact_picker.dart';
import '../application/sponsor_controller.dart';
import '../application/sponsor_store.dart';

class SponsorDetailsPage extends StatefulWidget {
  const SponsorDetailsPage({
    super.key,
    required this.controller,
    required this.picker,
    this.datePicker,
    this.timePicker,
  });
  final SponsorController controller;
  final ContactPicker picker;
  final DatePicker? datePicker;
  final TimePicker? timePicker;
  @override
  State<SponsorDetailsPage> createState() => _SponsorDetailsPageState();
}

class _SponsorDetailsPageState extends State<SponsorDetailsPage> {
  late final TextEditingController name = TextEditingController(
    text: widget.controller.profile?.name ?? '',
  );
  late final FocusNode nameFocus = FocusNode();
  SponsorController get c => widget.controller;
  int selectedDay = 1;
  @override
  void initState() {
    super.initState();
    c.addListener(_sync);
  }

  void _sync() {
    if (!nameFocus.hasFocus && name.text != (c.profile?.name ?? '')) {
      name.text = c.profile?.name ?? '';
    }
  }

  @override
  void dispose() {
    c.removeListener(_sync);
    name.dispose();
    nameFocus.dispose();
    super.dispose();
  }

  Future<void> _perform(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A mentés nem sikerült. Próbáld újra.')),
        );
      }
    }
  }

  Future<void> _pick() async {
    try {
      final selected = await widget.picker.pick();
      if (!mounted || c.closed || selected == null) return;
      name.text = selected.name;
      await _perform(
        () => c.updateContact(name: selected.name, phone: selected.phone),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A névjegyválasztó nem érhető el.')),
        );
      }
    }
  }

  Future<void> _manualPhone() async {
    final input = TextEditingController(text: c.profile?.phone ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Telefonszám megadása'),
        content: TextField(
          controller: input,
          keyboardType: TextInputType.phone,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Telefonszám'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Mégse'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.text),
            child: const Text('Mentés'),
          ),
        ],
      ),
    );
    input.dispose();
    if (value != null && mounted) {
      await _perform(() => c.updateContact(phone: value));
    }
  }

  Future<void> _date() async {
    final now = DateTime.now();
    DateTime? date;
    if (widget.datePicker case final picker?) {
      final result = await picker.pick(c.profile?.sinceLocalDate ?? now, now);
      if (!mounted || c.closed) return;
      if (result case DatePicked(:final date)) {
        await _perform(() => c.updateContact(sinceLocalDate: date));
      } else if (result case DatePickFailed(:final message)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }
    date = await showDatePicker(
      context: context,
      initialDate: c.profile?.sinceLocalDate ?? now,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (date != null && mounted) {
      await _perform(() => c.updateContact(sinceLocalDate: date));
    }
  }

  Future<void> _time(SponsorTimeWindow value, bool start) async {
    final minutes = start ? value.startMinute : value.endMinute;
    int? minute;
    if (widget.timePicker case final picker?) {
      final result = await picker.pick(minutes == 1440 ? 1439 : minutes);
      if (!mounted || c.closed) return;
      if (result case TimePicked(:final minuteOfDay)) {
        minute = minuteOfDay;
      } else if (result case TimePickFailed(:final message)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } else {
      final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(
          hour: minutes == 1440 ? 23 : minutes ~/ 60,
          minute: minutes == 1440 ? 59 : minutes % 60,
        ),
      );
      if (picked != null) minute = picked.hour * 60 + picked.minute;
    }
    if (minute == null || !mounted || c.closed) return;
    final next = SponsorTimeWindow(
      weekday: value.weekday,
      startMinute: start ? minute : value.startMinute,
      endMinute: start ? value.endMinute : minute,
      enabled: value.enabled,
    );
    if (next.startMinute >= next.endMinute) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A kezdés legyen korábban a befejezésnél.'),
        ),
      );
      return;
    }
    await _perform(() => c.setAvailability(next));
  }

  String _clock(int value) =>
      '${(value ~/ 60).toString().padLeft(2, '0')}:${(value % 60).toString().padLeft(2, '0')}';

  SponsorTimeWindow _window(int day) =>
      c.availability.where((v) => v.weekday == day).firstOrNull ??
      SponsorTimeWindow(
        weekday: day,
        startMinute: 540,
        endMinute: 1080,
        enabled: false,
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final s = HajnalStyle.of(context);
      final p = c.profile;
      final anytime = p?.anytime ?? true;
      final selected = _window(selectedDay);
      const days = [
        'Hétfő',
        'Kedd',
        'Szerda',
        'Csütörtök',
        'Péntek',
        'Szombat',
        'Vasárnap',
      ];
      const shortDays = ['H', 'K', 'Sze', 'Cs', 'P', 'Szo', 'V'];
      final label = SponsorVisual.helperBold(s);
      final value = SponsorVisual.value(s);
      Widget dataRow(
        String title,
        String text,
        Widget trailing,
        VoidCallback action,
      ) => InkWell(
        onTap: action,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: label),
                    Text(text, style: value),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      );
      Widget timeField(String prefix, int minutes, bool start) => Expanded(
        child: OutlinedButton(
          key: Key(start ? 'sponsor-time-start' : 'sponsor-time-end'),
          onPressed: anytime || !selected.enabled
              ? null
              : () => _time(selected, start),
          style: OutlinedButton.styleFrom(
            foregroundColor: s.color('primary'),
            backgroundColor: s.color('selected').withValues(alpha: .5),
            side: BorderSide(color: s.color('border')),
            shape: SponsorVisual.timeShape,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 42),
          ),
          child: Row(
            children: [
              Text(prefix, style: SponsorVisual.timePrefix(s)),
              const SizedBox(width: 5),
              Expanded(
                child: Text(_clock(minutes), style: SponsorVisual.timeValue(s)),
              ),
              Icon(
                Icons.keyboard_arrow_down,
                size: 16,
                color: s.color('secondary'),
              ),
            ],
          ),
        ),
      );
      return Scaffold(
        backgroundColor: s.color('background'),
        appBar: AppBar(title: const Text('Szponzor adatai'), centerTitle: true),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            Center(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: SponsorVisual.portrait,
                    child: Image.asset(
                      sponsorAvatar,
                      width: 104,
                      height: 104,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filledTonal(
                      onPressed: _pick,
                      tooltip: 'Névjegyből frissítés',
                      icon: const Icon(Icons.contacts_outlined),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              decoration: s.card(CardRole.large),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: name,
                    focusNode: nameFocus,
                    textCapitalization: TextCapitalization.words,
                    style: value,
                    decoration: InputDecoration(
                      labelText: 'Név',
                      labelStyle: label,
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    ),
                    onChanged: (v) =>
                        unawaited(_perform(() => c.updateContact(name: v))),
                  ),
                  const Divider(height: 1),
                  dataRow(
                    'Telefonszám',
                    p?.phone.isNotEmpty == true ? p!.phone : 'Nincs megadva',
                    IconButton(
                      tooltip: 'Kézi bevitel',
                      onPressed: _manualPhone,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    _pick,
                  ),
                  const Divider(height: 1),
                  dataRow(
                    'Szponzorom mióta',
                    p?.sinceLocalDate == null
                        ? 'Nincs megadva'
                        : DateFormat.yMMMMd('hu').format(p!.sinceLocalDate!),
                    Icon(
                      Icons.calendar_today_outlined,
                      color: s.color('secondary'),
                    ),
                    _date,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: CircleAvatar(
                      backgroundColor: s.color('selected'),
                      child: Icon(
                        Icons.person_outline,
                        color: s.color('primary'),
                      ),
                    ),
                    title: Text(
                      'Névjegyből hozzáadás / frissítés',
                      style: s.text(TextRole.cardTitle),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _pick,
                  ),
                  const Divider(height: 1),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Mikor kereshetem?',
                          style: s.text(TextRole.cardTitle),
                        ),
                      ),
                      Semantics(
                        button: true,
                        selected: anytime,
                        label: 'Bármikor kereshetem',
                        child: TextButton(
                          onPressed: () => _perform(
                            () => c.updateContact(anytime: !anytime),
                          ),
                          style: TextButton.styleFrom(
                            backgroundColor: s.color(
                              anytime ? 'accent' : 'selected',
                            ),
                            foregroundColor: s.color(
                              anytime ? 'onAccent' : 'accent',
                            ),
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          child: const Text('∞  Bármikor'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      for (var index = 0; index < 7; index++) ...[
                        if (index != 0) const SizedBox(width: 4),
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final day = index + 1;
                              final window = _window(day);
                              final active = selectedDay == day;
                              final foreground = s.color(
                                active ? 'onAccent' : 'primary',
                              );
                              final summary = window.enabled
                                  ? '${_clock(window.startMinute).substring(0, 2)}–${_clock(window.endMinute).substring(0, 2)}'
                                  : '—';
                              return Semantics(
                                button: true,
                                selected: active,
                                label: '${days[index]}: $summary',
                                child: InkWell(
                                  key: Key('sponsor-day-$day'),
                                  onTap: () =>
                                      setState(() => selectedDay = day),
                                  borderRadius: SponsorVisual.day,
                                  child: Container(
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: s
                                          .color(active ? 'accent' : 'selected')
                                          .withValues(alpha: active ? 1 : .55),
                                      borderRadius: SponsorVisual.day,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          shortDays[index],
                                          style: SponsorVisual.dayLabel(
                                            s,
                                            foreground,
                                            summary: false,
                                          ),
                                        ),
                                        Text(
                                          summary,
                                          maxLines: 1,
                                          style: SponsorVisual.dayLabel(
                                            s,
                                            foreground,
                                            summary: true,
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
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          days[selectedDay - 1],
                          style: SponsorVisual.selectedDay(s),
                        ),
                      ),
                      Switch(
                        key: const Key('sponsor-day-enabled'),
                        value: selected.enabled,
                        onChanged: anytime
                            ? null
                            : (enabled) => _perform(
                                () => c.setAvailability(
                                  SponsorTimeWindow(
                                    weekday: selected.weekday,
                                    startMinute: selected.startMinute,
                                    endMinute: selected.endMinute,
                                    enabled: enabled,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      timeField('Tól', selected.startMinute, true),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text('–', style: value),
                      ),
                      timeField('Ig', selected.endMinute, false),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: s
                  .card(CardRole.small)
                  .copyWith(color: s.color('selected')),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.favorite_border,
                    color: s.color('accent'),
                    size: 30,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      '„Nem kell, hogy tökéletes legyek, csak őszinte.”',
                      style: SponsorVisual.subtitleBold(s),
                    ),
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
