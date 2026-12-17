import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/editor/presentation/hajnal_editor.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/history_visual.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../../../core/voice/presentation/voice_memos.dart';
import '../application/history_controller.dart';
import '../application/history_store.dart';
import 'history_event_appearance.dart';
import 'history_event_menu.dart';
import 'history_event_actions.dart';

Future<void> showHistoryEventReader(
  BuildContext context, {
  required HistoryEvent event,
  HistoryController? controller,
  VoiceCoordinator? voice,
  ValueChanged<int>? onReflection,
  ValueChanged<int>? onPanicNote,
  ValueChanged<int>? onPractice,
  void Function(int occurrenceId, int memoryId)? onMeeting,
  HistoryEventRename? onRename,
  Future<void> Function(HistoryEvent)? onDelete,
}) {
  final media = MediaQuery.of(context);
  final anchor = HistoryReaderAnchor.topOf(context) ?? media.padding.top;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxHeight: math.max(
        0,
        media.size.height - math.max(anchor, media.padding.top),
      ),
    ),
    backgroundColor: HajnalStyle.of(context).color('surface'),
    barrierColor: HajnalStyle.of(
      context,
    ).color('shadow').withValues(alpha: .28),
    shape: HistoryVisual.readerShape,
    builder: (_) => HistoryEventReader(
      event: event,
      controller: controller,
      voice: voice,
      onReflection: onReflection,
      onPanicNote: onPanicNote,
      onPractice: onPractice,
      onMeeting: onMeeting,
      onRename: onRename,
      onDelete: onDelete,
    ),
  );
}

/// The chapter supplies its real rendered card position without threading APIs
/// through each calendar and timeline renderer.
class HistoryReaderAnchor extends InheritedWidget {
  const HistoryReaderAnchor({
    super.key,
    required this.cardKey,
    required super.child,
  });
  final GlobalKey cardKey;
  static double? topOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<HistoryReaderAnchor>();
    final box = scope?.cardKey.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero).dy
        : null;
  }

  @override
  bool updateShouldNotify(HistoryReaderAnchor oldWidget) =>
      cardKey != oldWidget.cardKey;
}

class HistoryEventReader extends StatelessWidget {
  const HistoryEventReader({
    super.key,
    required this.event,
    this.controller,
    this.voice,
    this.onReflection,
    this.onPanicNote,
    this.onPractice,
    this.onMeeting,
    this.onRename,
    this.onDelete,
  });
  final HistoryEvent event;
  final HistoryController? controller;
  final VoiceCoordinator? voice;
  final ValueChanged<int>? onReflection, onPanicNote, onPractice;
  final void Function(int occurrenceId, int memoryId)? onMeeting;
  final HistoryEventRename? onRename;
  final Future<void> Function(HistoryEvent)? onDelete;

  @override
  Widget build(BuildContext context) {
    final source = controller;
    if (source == null) return _content(context, event);
    return ListenableBuilder(
      listenable: source,
      builder: (context, _) => _content(context, source.findEvent(event)),
    );
  }

  Widget _content(BuildContext context, HistoryEvent? current) {
    final style = HajnalStyle.of(context);
    final actions = current == null
        ? const HistoryEventActions()
        : HistoryEventActions.resolve(
            current,
            onReflection: onReflection,
            onPanicNote: onPanicNote,
            onPractice: onPractice,
            onMeeting: onMeeting,
            onRename: onRename,
            onDelete: onDelete,
          );
    final appearance = HistoryEventAppearance.of(
      (current ?? event).type,
      style,
    );
    final onEdit = actions.edit;
    void editCurrent() {
      Navigator.pop(context);
      onEdit?.call();
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: LayoutBuilder(
                builder: (context, constraints) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        key: const Key('history-reader-scroll'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(appearance.icon, color: appearance.ink),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        appearance.label,
                                        style: style.text(TextRole.helper),
                                      ),
                                      Text(
                                        MaterialLocalizations.of(
                                          context,
                                        ).formatFullDate(
                                          (current ?? event).date,
                                        ),
                                        style: style.text(TextRole.helper),
                                      ),
                                    ],
                                  ),
                                ),
                                if (current != null)
                                  HistoryEventMenu(
                                    event: current,
                                    onRename: actions.rename,
                                    onDelete: actions.delete,
                                    onEdit: onEdit == null ? null : editCurrent,
                                    onDeleted: () {
                                      if (context.mounted) {
                                        Navigator.pop(context);
                                      }
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              current == null
                                  ? 'A bejegyzés már nem érhető el.'
                                  : historyEventTitle(current, style),
                              style: style.text(TextRole.title1),
                            ),
                            const SizedBox(height: 16),
                            if (current != null) ...[
                              if (current.type ==
                                  HistoryEventType.practice) ...[
                                if (current.cardTitle?.trim().isNotEmpty ==
                                    true)
                                  Text(
                                    current.cardTitle!,
                                    style: style.text(TextRole.cardTitle),
                                  ),
                                if (current.cardText?.trim().isNotEmpty == true)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      current.cardText!,
                                      style: style.text(TextRole.body),
                                    ),
                                  ),
                                Text(
                                  current.practiceAnswerLabel,
                                  style: style.text(TextRole.body),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (current.type == HistoryEventType.note ||
                                  current.type == HistoryEventType.reflection ||
                                  current.type == HistoryEventType.practice)
                                HajnalEditorReader(
                                  fitContent: true,
                                  document: current.document,
                                  text: current.detail,
                                )
                              else
                                Text(
                                  current.detail,
                                  style: style.text(TextRole.body),
                                ),
                              if (current.note.isNotEmpty ||
                                  current.noteDocument != null) ...[
                                const SizedBox(height: 12),
                                Text(switch (current.type) {
                                  HistoryEventType.sponsor => 'Útravaló',
                                  HistoryEventType.meeting => 'Emlék',
                                  HistoryEventType.practice ||
                                  HistoryEventType.reflection =>
                                    'Gyakorlathoz fűzött jegyzet',
                                  _ => 'Jegyzet',
                                }, style: style.text(TextRole.cardTitle)),
                                HajnalEditorReader(
                                  fitContent: true,
                                  document: current.noteDocument,
                                  text: current.note,
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (voice != null && actions.voiceOwner != null)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: constraints.maxHeight * .4,
                        ),
                        child: VoiceMemosPanel.playback(
                          voice: voice!,
                          owner: actions.voiceOwner!,
                          play: voice!.play,
                          maxVisibleMemos: 3,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Bezárás'),
                ),
                if (onEdit != null)
                  FilledButton(
                    onPressed: editCurrent,
                    child: const Text('Szerkesztés'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
