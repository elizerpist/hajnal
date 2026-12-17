import 'package:flutter/material.dart';
import '../../../core/editor/application/writing_title.dart';
import '../../../core/theme/presentation/hajnal_context_menu.dart';
import '../application/history_controller.dart';
import '../application/history_store.dart';
import 'history_deletion_dialog.dart';
import 'history_event_tile.dart' show historyDate;
import 'history_rename_dialog.dart';

String historyPeriodLabel(HistoryPeriod period) =>
    normalizedWritingTitle(period.name) ??
    (period.isScrollFixture
        ? 'LEZÁRT TESZTIDŐSZAK'
        : period.active
        ? 'Jelenlegi időszak'
        : 'Lezárt időszak');

enum _PeriodAction { rename, delete }

class HistoryPeriodMenu extends StatelessWidget {
  const HistoryPeriodMenu({
    super.key,
    required this.period,
    required this.controller,
  });
  final HistoryPeriod period;
  final HistoryController controller;

  @override
  Widget build(BuildContext context) {
    final canRename = controller.periodRenaming != null;
    final canDelete = !period.active && controller.deletion != null;
    return HajnalContextMenu<_PeriodAction>(
      tooltip: 'Időszak menüje',
      onSelected: (action) async {
        switch (action) {
          case _PeriodAction.rename:
            if (!canRename) return;
            await showDialog<void>(
              context: context,
              builder: (_) => HistoryRenameDialog(
                title: 'Időszak átnevezése',
                initialTitle: period.name ?? '',
                hint: period.active ? 'Jelenlegi időszak' : 'Lezárt időszak',
                onRename: (title) => controller.renamePeriod(period.id, title),
              ),
            );
          case _PeriodAction.delete:
            if (!canDelete) return;
            String warning;
            try {
              warning = await controller.hiddenPeriodDeletionWarning(period.id);
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Az időszak tételei nem ellenőrizhetők. Próbáld újra.',
                    ),
                  ),
                );
              }
              return;
            }
            if (!context.mounted) return;
            await confirmHistoryDeletion(
              context,
              title: 'Időszak törlése?',
              message:
                  '${historyDate(context, period.start)} – ${historyDate(context, period.closedAt!.toLocal())}\n\nAz időszak és valamennyi hozzá tartozó jegyzet, reflexió, gyűlésrészvétel, szponzorral megbeszélt téma, Gyakorlat és hangmemó végleg törlődik. A gyűlések ütemezése megmarad.${warning.isEmpty ? '' : '\n\n$warning'}',
              action: 'Időszak törlése',
              onConfirm: () => controller.deletePeriod(period.id),
            );
        }
      },
      itemBuilder: (context) => [
        hajnalContextMenuItem(
          context,
          value: _PeriodAction.rename,
          label: 'Átnevezés',
          icon: Icons.edit_outlined,
          enabled: canRename,
        ),
        const PopupMenuDivider(height: 1),
        hajnalContextMenuItem(
          context,
          value: _PeriodAction.delete,
          label: 'Törlés',
          icon: Icons.delete_outline,
          destructive: true,
          enabled: canDelete,
        ),
      ],
    );
  }
}
