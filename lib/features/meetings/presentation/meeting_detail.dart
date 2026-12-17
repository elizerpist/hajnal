import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/artwork/artwork_catalog.dart';
import '../../../core/editor/domain/editor_document.dart';
import '../../../core/editor/presentation/hajnal_editor.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/meeting_visual.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../../../core/voice/presentation/voice_memos.dart';
import '../application/meeting_store.dart';
import '../application/meeting_memory_controller.dart';
import '../application/meetings_controller.dart';

class MeetingDetailPage extends StatefulWidget {
  const MeetingDetailPage({
    super.key,
    required this.store,
    required this.occurrenceId,
    required this.voice,
    required this.openExternal,
    required this.onEdit,
    this.trackRoute,
  });
  final MeetingStore store;
  final int occurrenceId;
  final VoiceCoordinator? voice;
  final Future<void> Function(String) openExternal;
  final Future<void> Function() onEdit;
  final void Function(Future<void>)? trackRoute;
  @override
  State<MeetingDetailPage> createState() => _MeetingDetailPageState();
}

class _MeetingDetailPageState extends State<MeetingDetailPage> {
  late final c = MeetingDetailController(widget.store, widget.occurrenceId);
  @override
  void dispose() {
    final closing = c.close().whenComplete(c.dispose);
    widget.trackRoute?.call(closing);
    if (widget.trackRoute == null) unawaited(closing.catchError((Object _) {}));
    super.dispose();
  }

  Future<void> _openExternal(String value) async {
    try {
      await widget.openExternal(value);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A hivatkozás nem nyitható meg.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final s = HajnalStyle.of(context);
      final item = c.occurrence;
      if (item == null) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: c.error != null
                ? const Text('A gyűlés nem tölthető be.')
                : const CircularProgressIndicator(),
          ),
        );
      }
      final d = item.meeting;
      final started = !item.startsAt.isAfter(DateTime.now());
      final destination = d.online ? d.link : d.address;
      return Scaffold(
        appBar: AppBar(
          centerTitle: true,
          backgroundColor: s.color('selected'),
          title: const Text('Gyűlés'),
        ),
        body: DecoratedBox(
          decoration: MeetingVisual.detailBackground(s),
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 38,
                        child: Icon(
                          Icons.people_outline,
                          color: s.color('accent'),
                        ),
                      ),
                      const SizedBox(height: 15),
                      Text(
                        d.name,
                        style: s.text(TextRole.title1),
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        '${d.closed ? 'Zárt' : 'Nyitott'} · ${d.online ? 'Online' : 'Személyes'}',
                        style: s.text(TextRole.helper),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        style: ButtonStyle(
                          textStyle: WidgetStatePropertyAll(
                            s.text(TextRole.helper),
                          ),
                        ),
                        segments: const [
                          ButtonSegment(value: true, label: Text('Ott voltam')),
                          ButtonSegment(
                            value: false,
                            label: Text('Nem voltam ott'),
                          ),
                        ],
                        selected: {item.attended},
                        onSelectionChanged: started
                            ? (value) => c.setAttendance(value.first)
                            : null,
                      ),
                      if (!started)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'A jelenlét a gyűlés kezdete után jelölhető.',
                          ),
                        ),
                      if (started &&
                          (item.attended || item.memoryId != null) &&
                          item.periodId == null)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Ez az alkalom egyik időszakodhoz sem tartozik, ezért nem látható az idővonalon.',
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: s.card(CardRole.large),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      _MeetingInfoRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Dátum',
                        value: DateFormat(
                          'y. MMMM d., EEEE',
                          'hu',
                        ).format(item.day),
                      ),
                      _MeetingInfoRow(
                        icon: Icons.schedule,
                        label: 'Időpont',
                        value:
                            '${_time(item.startMinute)}–${_time(item.endMinute)}',
                      ),
                      _MeetingInfoRow(
                        icon: d.online ? Icons.computer : Icons.place_outlined,
                        label: d.online ? 'Online link' : 'Helyszín',
                        value: d.online
                            ? (d.link.isEmpty ? 'Nincs megadva' : d.link)
                            : [
                                d.location,
                                d.address,
                              ].where((e) => e.isNotEmpty).join(' · '),
                        onTap: destination.isEmpty
                            ? null
                            : () => unawaited(
                                _openExternal(
                                  d.online
                                      ? destination
                                      : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeQueryComponent(destination)}',
                                ),
                              ),
                      ),
                      _MeetingInfoRow(
                        icon: Icons.people_outline,
                        label: 'Forma',
                        value: d.online ? 'Online' : 'Személyes',
                        last: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: s.card(CardRole.large),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Amit magammal viszek',
                        style: s.text(TextRole.cardTitle),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.body.isEmpty
                            ? 'Mi maradt meg bennem ebből a gyűlésből?'
                            : item.body,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MeetingMemoryPage(
                              store: widget.store,
                              occurrenceId: widget.occurrenceId,
                              voice: widget.voice,
                              trackRoute: widget.trackRoute,
                            ),
                          ),
                        ),
                        child: const Text('Emlék és hangmemók'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: widget.onEdit,
                  child: const Text('Szerkesztés'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _MeetingInfoRow extends StatelessWidget {
  const _MeetingInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.last = false,
  });
  final IconData icon;
  final String label, value;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            child: Row(
              children: [
                Icon(icon, size: 19, color: style.color('accent')),
                const SizedBox(width: 16),
                SizedBox(
                  width: 82,
                  child: Text(label, style: MeetingVisual.itemBody(style)),
                ),
                Expanded(
                  child: Text(
                    value.isEmpty ? 'Nincs megadva' : value,
                    textAlign: TextAlign.end,
                    style: MeetingVisual.detailValue(style),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!last) Divider(height: 1, color: style.color('border')),
      ],
    );
  }
}

String _time(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class MeetingMemoryPage extends StatefulWidget {
  const MeetingMemoryPage({
    super.key,
    required this.store,
    required this.occurrenceId,
    required this.voice,
    this.expectedMemoryId,
    this.trackRoute,
  });
  final MeetingStore store;
  final int occurrenceId;
  final int? expectedMemoryId;
  final VoiceCoordinator? voice;
  final void Function(Future<void>)? trackRoute;
  @override
  State<MeetingMemoryPage> createState() => _MeetingMemoryPageState();
}

class _MeetingMemoryPageState extends State<MeetingMemoryPage>
    with WidgetsBindingObserver {
  late final MeetingMemoryController c = MeetingMemoryController(
    widget.store,
    widget.occurrenceId,
    widget.voice,
    expectedMemoryId: widget.expectedMemoryId,
  )..open();
  HajnalEditorController? editor;
  bool allowPop = false, closing = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(c.flush());
      unawaited(widget.voice?.interrupt());
    }
  }

  Future<void> close() async {
    if (closing) return;
    closing = true;
    await widget.voice?.interrupt();
    if (!await c.flush() || !mounted) {
      closing = false;
      return;
    }
    setState(() => allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    editor?.dispose();
    final closing = c.close().whenComplete(c.dispose);
    widget.trackRoute?.call(closing);
    if (widget.trackRoute == null) unawaited(closing.catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final item = c.occurrence;
      if (item == null || c.memoryId == null) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: c.error == null
                ? const CircularProgressIndicator()
                : const Text('Az emlék nem tölthető be.'),
          ),
        );
      }
      editor ??= HajnalEditorController(
        EditorDocument.open(item.bodyDocument, item.body),
      )..onBlur = () => unawaited(c.flush());
      final s = HajnalStyle.of(context);
      final voice = widget.voice;
      return PopScope(
        canPop: allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(close());
        },
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          appBar: AppBar(
            title: const Text('Gyűlés'),
            leading: BackButton(onPressed: close),
          ),
          body: HajnalEditorHost(
            controller: editor!,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                ClipRRect(
                  borderRadius: s.card(CardRole.large).borderRadius!,
                  child: Image.asset(
                    meetingMemoryArtwork,
                    height: 150,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  item.meeting.name,
                  textAlign: TextAlign.center,
                  style: s.text(TextRole.title1),
                ),
                Text(
                  '${DateFormat('y. MMMM d., EEEE', 'hu').format(item.day)} · ${_time(item.startMinute)}–${_time(item.endMinute)}',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text('Saját megjegyzés', style: s.text(TextRole.cardTitle)),
                Container(
                  decoration: s.card(CardRole.large),
                  child: HajnalEditor(
                    controller: editor!,
                    onChanged: c.update,
                    placeholder: 'Mi maradt meg ebből a gyűlésből?',
                  ),
                ),
                if (c.error != null)
                  const Text('A mentés nem sikerült. Próbáld újra.'),
                if (voice != null)
                  VoiceMemosPanel(
                    voice: voice,
                    owner: c.owner,
                    saving: false,
                    start: () => voice.startFor(c.owner),
                    stop: voice.stop,
                    play: voice.play,
                    remove: (id) => voice.removeFor(id, c.owner),
                    recover: voice.recover,
                  ),
                const SizedBox(height: 20),
                FilledButton(onPressed: close, child: const Text('Kész')),
              ],
            ),
          ),
        ),
      );
    },
  );
}
