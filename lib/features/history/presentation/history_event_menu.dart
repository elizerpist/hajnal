import 'package:flutter/material.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/presentation/hajnal_context_menu.dart';
import 'history_rename_dialog.dart';
import '../application/history_store.dart';
import 'history_deletion_dialog.dart';
import 'history_event_appearance.dart';

typedef HistoryEventRename =
    Future<void> Function(HistoryEvent event, String title);

enum _EventAction { rename, delete, edit }

class HistoryEventMenu extends StatelessWidget {
  const HistoryEventMenu({
    super.key,
    required this.event,
    this.onRename,
    this.onDelete,
    this.onDeleted,
    this.onEdit,
  });
  final HistoryEvent event;
  final HistoryEventRename? onRename;
  final Future<void> Function(HistoryEvent)? onDelete;
  final VoidCallback? onDeleted, onEdit;

  bool get canRename => onRename != null;
  bool get canDelete => onDelete != null;
  bool get hasActions => canRename || canDelete || onEdit != null;

  @override
  Widget build(BuildContext context) {
    if (!hasActions) return const SizedBox.shrink();
    final style = HajnalStyle.of(context);
    final appearance = HistoryEventAppearance.of(event.type, style);
    return HajnalContextMenu<_EventAction>(
      tooltip: 'Bejegyzés menüje',
      onSelected: (action) async {
        switch (action) {
          case _EventAction.edit:
            onEdit?.call();
          case _EventAction.rename:
            await showDialog<void>(
              context: context,
              builder: (_) => HistoryRenameDialog(
                title: 'Bejegyzés átnevezése',
                initialTitle: event.title ?? '',
                hint: appearance.label,
                onRename: (title) => onRename!(event, title),
              ),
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
      itemBuilder: (context) => [
        if (canRename)
          hajnalContextMenuItem(
            context,
            value: _EventAction.rename,
            label: 'Átnevezés',
            icon: Icons.edit_outlined,
          ),
        if (canRename && canDelete) const PopupMenuDivider(height: 1),
        if (canDelete)
          hajnalContextMenuItem(
            context,
            value: _EventAction.delete,
            label: 'Törlés',
            icon: Icons.delete_outline,
            destructive: true,
          ),
        if ((canRename || canDelete) && onEdit != null)
          const PopupMenuDivider(height: 1),
        if (onEdit != null)
          hajnalContextMenuItem(
            context,
            value: _EventAction.edit,
            label: 'Szerkesztés',
            icon: Icons.edit_note_outlined,
          ),
      ],
    );
  }
}
