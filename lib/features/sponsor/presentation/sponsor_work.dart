import '../../onboarding/application/date_picker.dart';
import '../application/time_picker.dart';
import 'package:flutter/material.dart';
import '../../../core/editor/domain/editor_document.dart';
import '../../../core/editor/presentation/hajnal_editor.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/sponsor_visual.dart';
import '../application/contact_picker.dart';
import '../application/sponsor_controller.dart';
import '../application/sponsor_store.dart';
import 'sponsor_details.dart';
import 'sponsor_shared.dart';

class SponsorWorkPage extends StatefulWidget {
  const SponsorWorkPage({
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
  State<SponsorWorkPage> createState() => _SponsorWorkPageState();
}

class _SponsorWorkPageState extends State<SponsorWorkPage> {
  bool takeaways = false, adding = false, savingTitle = false;
  final title = TextEditingController();
  SponsorController get c => widget.controller;
  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  Future<void> _saveTitle([SponsorTopic? topic]) async {
    final value = title.text.trim();
    if (value.isEmpty || savingTitle) return;
    setState(() => savingTitle = true);
    try {
      await c.saveTopic(value, id: topic?.id);
      if (mounted) {
        setState(() {
          adding = false;
          title.clear();
        });
      }
    } catch (_) {
      if (mounted) _error('A téma mentése nem sikerült.');
    } finally {
      if (mounted) setState(() => savingTitle = false);
    }
  }

  void _error(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> _editTitle(SponsorTopic topic) async {
    final input = TextEditingController(text: topic.title);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Téma szerkesztése'),
        content: TextField(
          controller: input,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Téma'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Mégse'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.text.trim()),
            child: const Text('Mentés'),
          ),
        ],
      ),
    );
    input.dispose();
    if (value == null || value.isEmpty || !mounted) return;
    try {
      await c.saveTopic(value, id: topic.id);
    } catch (_) {
      if (mounted) _error('A téma mentése nem sikerült.');
    }
  }

  Future<void> _delete([SponsorTopic? topic]) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(topic == null ? 'Témalista törlése?' : 'Téma törlése?'),
        content: Text(
          topic == null
              ? 'Mindkét listából törlődnek a témák.'
              : 'A téma és a hozzá tartozó idővonali esemény is törlődik.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Mégse'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Törlés'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      if (topic == null) {
        await c.clearTopics();
      } else {
        await c.deleteTopic(topic.id);
      }
    } catch (_) {
      if (mounted) _error('A törlés nem sikerült.');
    }
  }

  Widget _tab(String label, bool selected, VoidCallback onTap, HajnalStyle s) =>
      Material(
        color: selected ? s.color('accent') : s.color('surface'),
        borderRadius: SponsorVisual.tab,
        child: InkWell(
          borderRadius: SponsorVisual.tab,
          onTap: onTap,
          child: SizedBox(
            height: 38,
            child: Center(
              child: Text(
                label,
                style: SponsorVisual.helperBold(s).copyWith(
                  color: selected ? s.color('surface') : s.color('accent'),
                ),
              ),
            ),
          ),
        ),
      );

  void _openEditor([SponsorTopic? topic]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => SponsorTakeawayEditor(controller: c, topic: topic),
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final s = HajnalStyle.of(context);
      final pending = c.topics.where((t) => t.discussedAtUtc == null).toList();
      final done = c.topics.where((t) => t.discussedAtUtc != null).toList();
      final items = takeaways ? done : pending;
      return SponsorHeroScaffold(
        title: 'Közös\nmunkánk',
        fill: true,
        backRight: true,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
              decoration: s.card(CardRole.large),
              child: Row(
                children: [
                  Expanded(
                    child: SponsorProfileRow(
                      controller: c,
                      compact: true,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => SponsorDetailsPage(
                            controller: c,
                            picker: widget.picker,
                            datePicker: widget.datePicker,
                            timePicker: widget.timePicker,
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Szponzor hívása',
                    onPressed: () => sponsorContactAction(
                      context,
                      c.call(c.profile?.phone ?? ''),
                    ),
                    icon: const Icon(Icons.call_outlined),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Üzenet a szponzornak',
                    onPressed: () => sponsorContactAction(
                      context,
                      c.sms(c.profile?.phone ?? ''),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline),
                  ),
                  IconButton(
                    tooltip: 'Szponzor adatai',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => SponsorDetailsPage(
                          controller: c,
                          picker: widget.picker,
                          datePicker: widget.datePicker,
                          timePicker: widget.timePicker,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            Container(
              decoration: s.card(CardRole.small),
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  Expanded(
                    child: _tab(
                      'Megbeszélendő (${pending.length})',
                      !takeaways,
                      () => setState(() => takeaways = false),
                      s,
                    ),
                  ),
                  Expanded(
                    child: _tab(
                      'Útravalóim (${done.length})',
                      takeaways,
                      () => setState(() => takeaways = true),
                      s,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            Expanded(
              child: Stack(
                children: [
                  ListView(
                    padding: const EdgeInsets.only(bottom: 76),
                    children: [
                      Container(
                        decoration: s.card(CardRole.large),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    takeaways ? 'Útravalóim' : 'Megbeszélendő',
                                    style: s.text(TextRole.cardTitle),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      takeaways
                                          ? 'Amit magammal viszek'
                                          : 'A következő beszélgetéshez',
                                      style: SponsorVisual.listHint(s),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'További lehetőségek',
                                    onSelected: (_) => _delete(),
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'clear',
                                        child: Text('Témalista törlése'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            if (items.isEmpty && !adding)
                              Padding(
                                padding: const EdgeInsets.all(18),
                                child: Text(
                                  takeaways
                                      ? 'Még nincs útravaló.'
                                      : 'Még nincs megbeszélendő témád.',
                                  style: s.text(TextRole.helper),
                                ),
                              ),
                            for (final topic in items)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                horizontalTitleGap: 2,
                                leading: IconButton(
                                  tooltip: takeaways
                                      ? 'Útravaló megnyitása'
                                      : 'Átbeszélve',
                                  icon: Icon(
                                    takeaways
                                        ? Icons.spa_outlined
                                        : Icons.check_box_outline_blank,
                                    color: s.color('accent'),
                                  ),
                                  onPressed: () => _openEditor(topic),
                                ),
                                title: Text(
                                  topic.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SponsorVisual.listTitle(s),
                                ),
                                onTap: () => takeaways
                                    ? _openEditor(topic)
                                    : _editTitle(topic),
                                trailing: IconButton(
                                  tooltip: 'Törlés',
                                  onPressed: () => _delete(topic),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ),
                            if (adding && !takeaways)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.check_box_outline_blank),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: TextField(
                                        controller: title,
                                        autofocus: true,
                                        decoration: const InputDecoration(
                                          hintText: 'Miről szeretnél beszélni?',
                                        ),
                                        onSubmitted: (_) => _saveTitle(),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: savingTitle
                                          ? null
                                          : _saveTitle,
                                      tooltip: 'Mentés',
                                      icon: const Icon(Icons.check),
                                    ),
                                    IconButton(
                                      onPressed: () => setState(() {
                                        adding = false;
                                        title.clear();
                                      }),
                                      tooltip: 'Mégse',
                                      icon: const Icon(Icons.close),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: FilledButton.icon(
                      onPressed: () {
                        if (takeaways) {
                          _openEditor();
                        } else {
                          setState(() => adding = true);
                        }
                      },
                      icon: const Icon(Icons.add),
                      label: Text(takeaways ? 'Új útravaló' : 'Új téma'),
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

class SponsorTakeawayEditor extends StatefulWidget {
  const SponsorTakeawayEditor({
    super.key,
    required this.controller,
    this.topic,
  });
  final SponsorController controller;
  final SponsorTopic? topic;
  @override
  State<SponsorTakeawayEditor> createState() => _SponsorTakeawayEditorState();
}

class _SponsorTakeawayEditorState extends State<SponsorTakeawayEditor> {
  late final TextEditingController title = TextEditingController(
    text: widget.topic?.title ?? '',
  );
  late EditorDocument document = EditorDocument.open(
    widget.topic?.takeawayDocument,
    widget.topic?.takeaway ?? '',
  );
  late final HajnalEditorController editor = HajnalEditorController(document);
  bool busy = false;
  int? createdTopicId;
  @override
  void dispose() {
    title.dispose();
    editor.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (busy || title.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      var topic = widget.topic;
      if (topic == null) {
        final id = createdTopicId ??= await widget.controller.saveTopic(
          title.text.trim(),
        );
        await widget.controller.saveTopic(title.text.trim(), id: id);
        await widget.controller.discussTopic(
          id,
          document.plainText,
          document.json,
        );
      } else if (topic.discussedAtUtc == null) {
        if (title.text.trim() != topic.title) {
          await widget.controller.saveTopic(title.text.trim(), id: topic.id);
        }
        await widget.controller.discussTopic(
          topic.id,
          document.plainText,
          document.json,
        );
      } else {
        await widget.controller.updateTakeaway(
          topic.id,
          title.text.trim(),
          document.plainText,
          document.json,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A mentés nem sikerült. Az átbeszéléshez aktív időszak szükséges.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = HajnalStyle.of(context);
    return Scaffold(
      backgroundColor: s.color('background'),
      appBar: AppBar(
        title: Text(
          widget.topic?.discussedAtUtc == null ? 'Átbeszélve' : 'Útravaló',
        ),
      ),
      body: HajnalEditorHost(
        controller: editor,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              decoration: s.card(CardRole.large),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Téma', style: s.text(TextRole.cardTitle)),
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(hintText: 'Téma címe'),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Útravaló (opcionális)',
                    style: s.text(TextRole.cardTitle),
                  ),
                  const SizedBox(height: 8),
                  HajnalEditor(
                    controller: editor,
                    onChanged: (value) => document = value,
                    placeholder: 'Részletek, emlékeztető, saját gondolat...',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy ? null : _save,
              child: Text(
                widget.topic?.discussedAtUtc == null ? 'Átbeszélve' : 'Mentés',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
