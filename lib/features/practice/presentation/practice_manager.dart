import 'package:flutter/material.dart';
import '../../../core/artwork/practice_artwork.dart';
import '../../../core/theme/practice_visual.dart';
import '../../../core/theme/presentation/hajnal_context_menu.dart';
import '../../../core/theme/presentation/hajnal_rename_dialog.dart';
import '../application/practice_controller.dart';
import '../application/practice_store.dart';
import 'practice_editor.dart';

enum _CardAction { edit, rename, delete }

class PracticeManager extends StatefulWidget {
  const PracticeManager({
    super.key,
    required this.controller,
    this.selectionMode = false,
  });
  final PracticeController controller;
  final bool selectionMode;
  @override
  State<PracticeManager> createState() => _PracticeManagerState();
}

class _PracticeManagerState extends State<PracticeManager> {
  PracticeCard? editing;
  bool editor = false;

  void edit([PracticeCard? card]) => setState(() {
    editing = card;
    editor = true;
  });

  Future<void> _cardAction(PracticeCard card, _CardAction action) async {
    switch (action) {
      case _CardAction.edit:
        edit(card);
      case _CardAction.rename:
        await showDialog<void>(
          context: context,
          builder: (_) => HajnalRenameDialog(
            title: 'Kártya átnevezése',
            initialTitle: card.title ?? '',
            hint: 'Adj címet a kártyának.',
            requireTitle: true,
            inputKey: const Key('practice-rename-input'),
            onRename: (title) async {
              if (!await widget.controller.renameTitle(card.id, title)) {
                throw StateError('A kártya átnevezése nem sikerült.');
              }
            },
          ),
        );
      case _CardAction.delete:
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Kártya törlése'),
            content: Text('Törlöd ezt a kártyát: „${card.label}”?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Mégse'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(
                  foregroundColor: PracticeVisual.alert(context),
                ),
                child: const Text('Törlés'),
              ),
            ],
          ),
        );
        if (confirmed == true && mounted) {
          await widget.controller.remove(card.id);
        }
    }
  }

  Widget _preview(PracticeCard? active) => Material(
    key: const Key('practice-active-preview'),
    color: PracticeVisual.lavender(context),
    borderRadius: PracticeVisual.activeRadius,
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: SizedBox(
        height: 72 * MediaQuery.textScalerOf(context).scale(14) / 14,
        child: Row(
          children: [
            _Artwork(id: active?.id ?? 0),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MOST GYAKORLOM',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PracticeVisual.label(context),
                  ),
                  Text(
                    active?.label ?? 'Most nincs aktív gyakorlatod.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PracticeVisual.cardTitle(context),
                  ),
                  Text(
                    active?.text ?? 'Válassz egyet a kártyáid közül.',
                    key: const Key('practice-active-excerpt'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PracticeVisual.caption(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _row(PracticeCard card) {
    final active = card.status == 'active';
    return DecoratedBox(
      key: ValueKey('practice-card-${card.id}'),
      decoration: BoxDecoration(
        color: PracticeVisual.background(context),
        borderRadius: PracticeVisual.rowRadius,
        border: Border.all(color: PracticeVisual.border(context)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.selectionMode
                      ? () => Navigator.pop(context, card)
                      : null,
                  borderRadius: PracticeVisual.rowRadius,
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Row(
                        children: [
                          if (constraints.maxWidth >= 240) ...[
                            _Artwork(id: card.id),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  card.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: PracticeVisual.cardTitle(context),
                                ),
                                Text(
                                  card.sourceName ?? 'Saját kártya',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: PracticeVisual.caption(context),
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
              if (!widget.selectionMode)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: IconButton(
                          tooltip:
                              '${card.label} ${active ? 'szüneteltetése' : 'aktiválása'}',
                          style: PracticeVisual.iconButton(context),
                          onPressed: widget.controller.saving
                              ? null
                              : () => active
                                    ? widget.controller.pause(card.id)
                                    : widget.controller.activate(card.id),
                          icon: Icon(active ? Icons.pause : Icons.play_arrow),
                        ),
                      ),
                    ),
                    SizedBox(width: PracticeVisual.compactActionGap(context)),
                    Align(
                      alignment: Alignment.topRight,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: HajnalContextMenu<_CardAction>(
                          tooltip: '${card.label} műveletei',
                          enabled: !widget.controller.saving,
                          onSelected: (action) => _cardAction(card, action),
                          itemBuilder: (context) => [
                            hajnalContextMenuItem(
                              context,
                              value: _CardAction.edit,
                              label: 'Szerkesztés',
                              icon: Icons.edit_outlined,
                            ),
                            hajnalContextMenuItem(
                              context,
                              value: _CardAction.rename,
                              label: 'Átnevezés',
                              icon: Icons.drive_file_rename_outline,
                            ),
                            const PopupMenuDivider(),
                            hajnalContextMenuItem(
                              context,
                              value: _CardAction.delete,
                              label: 'Törlés',
                              icon: Icons.delete_outline,
                              destructive: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: PracticeVisual.background(context),
    shape: PracticeVisual.popupShape,
    insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 19),
    child: AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        if (editor) {
          return PracticeEditor(
            key: ValueKey(editing?.id ?? 0),
            controller: widget.controller,
            card: editing,
            onBack: () => setState(() => editor = false),
          );
        }
        final cards = widget.controller.cards;
        return SizedBox(
          width: 368,
          height: 784,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact =
                  constraints.maxHeight < 650 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.2;
              final contents = Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 17),
                child: Column(
                  mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ezt szeretném gyakorolni',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      color: PracticeVisual.ink(context),
                                    ),
                              ),
                              Text(
                                widget.selectionMode
                                    ? 'Válassz egy kártyát ehhez a bejegyzéshez.'
                                    : 'Válassz a kártyáid közül, vagy hozz létre újat.',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: PracticeVisual.muted(context),
                                    ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          tooltip: 'Bezárás',
                          style: PracticeVisual.iconButton(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _preview(widget.controller.active),
                    const SizedBox(height: 12),
                    Text(
                      'Kártyáim',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: PracticeVisual.ink(context),
                      ),
                    ),
                    const SizedBox(height: 7),
                    if (cards.isEmpty)
                      const Text('Még nincs kártyád.')
                    else
                      Flexible(
                        fit: compact ? FlexFit.loose : FlexFit.tight,
                        child: ListView.separated(
                          key: const PageStorageKey('practice-card-list'),
                          shrinkWrap: compact,
                          physics: compact
                              ? const NeverScrollableScrollPhysics()
                              : null,
                          padding: EdgeInsets.zero,
                          itemCount: cards.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 7),
                          itemBuilder: (_, i) => _row(cards[i]),
                        ),
                      ),
                    if (widget.controller.error != null)
                      const Text('A művelet nem sikerült. Próbáld újra.'),
                    const SizedBox(height: 7),
                    if (!widget.selectionMode)
                      FilledButton.tonal(
                        style: PracticeVisual.addButton(context),
                        onPressed: () => edit(),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Új kártya hozzáadása',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Icon(
                      Icons.spa_outlined,
                      color: PracticeVisual.accent(context),
                      size: 24,
                    ),
                    Text(
                      'Tiszta gondolatok. Derűsebb holnap.',
                      textAlign: TextAlign.center,
                      style: PracticeVisual.footer(context),
                    ),
                  ],
                ),
              );
              return compact
                  ? SingleChildScrollView(child: contents)
                  : contents;
            },
          ),
        );
      },
    ),
  );
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.id});
  final int id;
  @override
  Widget build(BuildContext context) => Container(
    width: 52,
    height: 52,
    decoration: BoxDecoration(
      color: PracticeVisual.artworkSurface(context, id),
      shape: BoxShape.circle,
    ),
    child: Image.asset(
      PracticeArtwork.forId(id).image,
      width: 44,
      height: 44,
      cacheWidth: (44 * MediaQuery.devicePixelRatioOf(context)).ceil(),
      cacheHeight: (44 * MediaQuery.devicePixelRatioOf(context)).ceil(),
    ),
  );
}
