import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../application/meeting_store.dart';

class MeetingForm extends StatefulWidget {
  const MeetingForm({super.key, required this.day, this.initial});
  final DateTime day;
  final MeetingDraft? initial;
  @override
  State<MeetingForm> createState() => _MeetingFormState();
}

class _MeetingFormState extends State<MeetingForm> {
  final name = TextEditingController();
  final location = TextEditingController();
  final address = TextEditingController();
  final link = TextEditingController();
  late DateTime day;
  late int start, end;
  late bool weekly, online, closed;
  late Set<int> weekdays;
  String? error;
  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    name.text = d?.name ?? '';
    location.text = d?.location ?? '';
    address.text = d?.address ?? '';
    link.text = d?.link ?? '';
    day = d?.startDay ?? widget.day;
    start = d?.startMinute ?? 1080;
    end = d?.endMinute ?? 1140;
    weekdays = {...?d?.weekdays};
    weekly = weekdays.isNotEmpty;
    online = d?.online ?? false;
    closed = d?.closed ?? false;
  }

  @override
  void dispose() {
    name.dispose();
    location.dispose();
    address.dispose();
    link.dispose();
    super.dispose();
  }

  Future<void> pickDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (value != null && mounted) setState(() => day = value);
  }

  Future<void> pickTime(bool beginning) async {
    final old = beginning ? start : end;
    final value = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: old ~/ 60, minute: old % 60),
    );
    if (value != null && mounted) {
      setState(() {
        if (beginning) {
          start = value.hour * 60 + value.minute;
        } else {
          end = value.hour * 60 + value.minute;
        }
      });
    }
  }

  void save() {
    if (name.text.trim().isEmpty ||
        start >= end ||
        (weekly && weekdays.isEmpty)) {
      setState(
        () => error =
            'Adj meg nevet, érvényes időpontot és heti ismétlésnél legalább egy napot.',
      );
      return;
    }
    final url = link.text.trim();
    if (online &&
        url.isNotEmpty &&
        (!['http', 'https'].contains(Uri.tryParse(url)?.scheme) ||
            !(Uri.tryParse(url)?.hasAuthority ?? false))) {
      setState(() => error = 'A link http:// vagy https:// kezdetű legyen.');
      return;
    }
    Navigator.pop(
      context,
      MeetingDraft(
        name: name.text.trim(),
        startDay: day,
        startMinute: start,
        endMinute: end,
        weekdays: weekly ? Set.unmodifiable(weekdays) : const {},
        online: online,
        location: location.text.trim(),
        address: address.text.trim(),
        link: url,
        closed: closed,
      ),
    );
  }

  String time(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) {
    final s = HajnalStyle.of(context);
    Widget field(
      String label,
      TextEditingController controller, {
      String? hint,
      TextInputType? keyboard,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label, hintText: hint),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null ? 'Új gyűlés' : 'Gyűlés szerkesztése',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              decoration: s.card(CardRole.large),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  field('Gyűlés neve', name, hint: 'Pl. Új Kezdet'),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Dátum'),
                    subtitle: Text(DateFormat('y. MMMM d.', 'hu').format(day)),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: pickDate,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Kezdés'),
                          subtitle: Text(time(start)),
                          onTap: () => pickTime(true),
                        ),
                      ),
                      Expanded(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Befejezés'),
                          subtitle: Text(time(end)),
                          onTap: () => pickTime(false),
                        ),
                      ),
                    ],
                  ),
                  const Text('Ismétlődés'),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Egyszeri')),
                      ButtonSegment(value: true, label: Text('Heti')),
                    ],
                    selected: {weekly},
                    onSelectionChanged: (v) => setState(() {
                      weekly = v.first;
                      if (weekly && weekdays.isEmpty) weekdays.add(day.weekday);
                    }),
                  ),
                  if (weekly)
                    Wrap(
                      spacing: 4,
                      children: [
                        for (var i = 1; i <= 7; i++)
                          FilterChip(
                            label: Text(
                              const ['H', 'K', 'Sze', 'Cs', 'P', 'Szo', 'V'][i -
                                  1],
                            ),
                            selected: weekdays.contains(i),
                            onSelected: (v) => setState(
                              () => v ? weekdays.add(i) : weekdays.remove(i),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  const Text('Forma'),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Személyes')),
                      ButtonSegment(value: true, label: Text('Online')),
                    ],
                    selected: {online},
                    onSelectionChanged: (v) => setState(() => online = v.first),
                  ),
                  const SizedBox(height: 12),
                  if (online)
                    field(
                      'Online link',
                      link,
                      hint: 'https://...',
                      keyboard: TextInputType.url,
                    )
                  else ...[
                    field('Helyszín neve', location, hint: 'Pl. Közösségi Ház'),
                    field(
                      'Cím',
                      address,
                      hint: 'Pl. Budapest, Baross utca 12.',
                    ),
                  ],
                  DropdownButtonFormField<bool>(
                    initialValue: closed,
                    decoration: const InputDecoration(labelText: 'Nyitottság'),
                    items: const [
                      DropdownMenuItem(value: false, child: Text('Nyitott')),
                      DropdownMenuItem(value: true, child: Text('Zárt')),
                    ],
                    onChanged: (v) => setState(() => closed = v ?? false),
                  ),
                ],
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  error!,
                  style: s
                      .text(TextRole.helper)
                      .copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(onPressed: save, child: const Text('Mentés')),
          ],
        ),
      ),
    );
  }
}
