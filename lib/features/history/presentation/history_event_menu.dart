import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../application/history_store.dart';
import 'history_deletion_dialog.dart';
import 'history_event_appearance.dart';

typedef HistoryEventRename =
    Future<void> Function(HistoryEvent event, String title);

enum _EventAction { rename, delete }

class HistoryEventMenu extends StatelessWidget {
  const HistoryEventMenu({
    super.key,
    required this.event,
    this.onRename,
    this.onDelete,
    this.onDeleted,
  });
  final HistoryEvent event;
  final HistoryEventRename? onRename;
  final Future<void> Function(HistoryEvent)? onDelete;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final canRename =
        onRename != null &&
        (event.noteId != null ||
            event.reflectionId != null ||
            event.practiceEntryId != null);
    final canDelete =
        onDelete != null &&
        (canRename ||
            event.noteId != null ||
            event.reflectionId != null ||
            event.practiceEntryId != null ||
            event.meetingOccurrenceId != null ||
            event.sponsorTopicId != null);
    if (!canRename && !canDelete) return const SizedBox.shrink();
    final style = HajnalStyle.of(context);
    final destructiveInk = Theme.of(context).colorScheme.error;
    final appearance = HistoryEventAppearance.of(event.type, style);
    return PopupMenuButton<_EventAction>(
      tooltip: 'Bejegyzés menüje',
      icon: const Icon(Icons.more_vert),
      onSelected: (action) async {
        switch (action) {
          case _EventAction.rename:
            await showDialog<void>(
              context: context,
              builder: (_) => _RenameDialog(event: event, onRename: onRename!),
            );
          case _EventAction.delete:
            final deleted = await confirmHistoryDeletion(
              context,
              title: '${appearance.label} törlése?',
              message: event.meetingOccurrenceId != null
                  ? 'A részvétel visszavonódik, de a gyűlés és a szöveges és hangos emlékek megmaradnak.'
                  : event.reflectionId != null
                  ? 'A napi reflexió és a hozzá tartozó hangmemók végleg törlődnek.'
                  : event.practiceEntryId != null
                  ? 'Ez a gyakorlási bejegyzés végleg törlődik. A kártya és a napi reflexió megmarad.'
                  : event.sponsorTopicId != null
                  ? 'A téma és az útravaló végleg törlődik.'
                  : 'Ez a pánikjegyzet és a hozzá tartozó hangmemók végleg törlődnek.',
              action: 'Törlés',
              onConfirm: () => onDelete!(event),
            );
            if (deleted) onDeleted?.call();
        }
      },
      itemBuilder: (_) => [
        if (canRename)
          const PopupMenuItem(
            value: _EventAction.rename,
            child: ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text('Átnevezés'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        if (canRename && canDelete) const PopupMenuDivider(),
        if (canDelete)
          PopupMenuItem(
            value: _EventAction.delete,
            child: ListTile(
              leading: Icon(Icons.delete_outline, color: destructiveInk),
              title: Text(
                'Törlés',
                style: style
                    .text(TextRole.body)
                    .copyWith(color: destructiveInk),
              ),
              contentPadding: EdgeInsets.zero,
            ),
          ),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.event, required this.onRename});
  final HistoryEvent event;
  final HistoryEventRename onRename;
  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _title = TextEditingController(text: widget.event.title ?? '');
  bool _busy = false, _failed = false;
  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.onRename(widget.event, _title.text);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: const Text('Bejegyzés átnevezése'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('history-rename-input'),
            controller: _title,
            autofocus: true,
            readOnly: _busy,
            decoration: InputDecoration(
              labelText: 'Cím',
              hintText: HistoryEventAppearance.of(
                widget.event.type,
                HajnalStyle.of(context),
              ).label,
            ),
            onSubmitted: (_) => unawaited(_save()),
          ),
          if (_failed)
            const Text(
              'Az átnevezés nem sikerült. A cím megmaradt, próbáld újra.',
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Mégse'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Mentés…' : 'Mentés'),
        ),
      ],
    ),
  );
}
