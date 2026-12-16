import 'dart:async';
import 'package:flutter/material.dart';
import '../../practice/presentation/practice_snapshot_surface.dart';
import '../../../core/artwork/reflection_dawn.dart';
import '../../../core/editor/application/writing_focus_preferences.dart';
import '../../../core/editor/domain/editor_document.dart';
import '../../../core/editor/presentation/full_page_writing_shell.dart';
import '../../../core/editor/presentation/hajnal_editor.dart';
import '../../../core/editor/presentation/writing_editor_pane.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/reflection_visual.dart';
import '../application/practice_entry_controller.dart';

class PracticeEntryPage extends StatefulWidget {
  const PracticeEntryPage({
    super.key,
    required this.controller,
    required this.focusPreferences,
  });
  final PracticeEntryController controller;
  final WritingFocusPreferences focusPreferences;
  @override
  State<PracticeEntryPage> createState() => _PracticeEntryPageState();
}

class _PracticeEntryPageState extends State<PracticeEntryPage>
    with WidgetsBindingObserver {
  final _header = GlobalKey();
  final _scroll = ScrollController();
  final _titleFocus = FocusNode();
  TextEditingController? _title;
  HajnalEditorController? _editor;
  bool _allowPop = false, _closing = false;
  PracticeEntryController get c => widget.controller;
  Object get _owner => ('practice', c.entry!.id);
  WritingFocusMode get _mode => widget.focusPreferences.read(_owner);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(c.flush());
  }

  Future<void> _close({bool save = false}) async {
    if (_closing) return;
    _closing = true;
    if (save) _editor?.setReadOnly(true);
    if (!(save ? await c.save() : await c.flush()) || !mounted) {
      _closing = false;
      _editor?.setReadOnly(false);
      return;
    }
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(c.flush());
    _editor?.dispose();
    _title?.dispose();
    _titleFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([c, _titleFocus]),
    builder: (context, _) {
      final entry = c.entry;
      if (entry == null) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Text(
              c.error == null ? 'Betöltés…' : 'A gyakorlat nem tölthető be.',
            ),
          ),
        );
      }
      _title ??= TextEditingController(text: entry.title ?? '');
      _editor ??= HajnalEditorController(
        EditorDocument.open(entry.noteDocument, entry.note),
      );
      _editor!.onBlur = () => unawaited(c.flush());
      final style = HajnalStyle.of(context);
      final intro = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PracticeSnapshotSurface(
            cardId: entry.cardId,
            title: entry.snapshotTitle,
            text: entry.cardText,
          ),
          Text(
            practiceAnswerLabel(entry.answer),
            style: style.text(TextRole.helper),
          ),
        ],
      );
      return PopScope(
        canPop: _allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_close());
        },
        child: FullPageWritingShell(
          editor: _editor!,
          railEnabled: !_titleFocus.hasFocus,
          writingActive: true,
          focusMode: _mode,
          headerKey: _header,
          scrollController: _scroll,
          error: c.error,
          header: Padding(
            key: _header,
            padding: const EdgeInsets.fromLTRB(12, 4, 18, 0),
            child: Row(
              children: [
                BackButton(onPressed: () => unawaited(_close())),
                Expanded(
                  child: Text(
                    'Gyakorlat',
                    style: style.text(TextRole.cardTitle),
                  ),
                ),
                Text(
                  MaterialLocalizations.of(
                    context,
                  ).formatCompactDate(entry.date),
                  style: style.text(TextRole.helper),
                ),
                WritingFocusModeButton(
                  mode: _mode,
                  onPressed: () => setState(
                    () => widget.focusPreferences.write(
                      _owner,
                      WritingFocusMode.values[(_mode.index + 1) % 3],
                    ),
                  ),
                ),
              ],
            ),
          ),
          artwork: ReflectionDawn(
            practice: true,
            palette: ReflectionVisual.dawnFor(style),
          ),
          actions: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            child: WritingPrimaryAction(
              onPressed: c.saving ? null : () => unawaited(_close(save: true)),
              label: 'Mentés',
            ),
          ),
          bodyBuilder: (context, focus, progress) => WritingEditorPane(
            editor: _editor!,
            title: _title!,
            titleFocus: _titleFocus,
            focusMode: _mode,
            progress: progress,
            introduction: intro,
            editorVisible: entry.answer != 'not_applied',
            promptLabel: entry.answer == 'applied'
                ? 'Mikor sikerült, és mit tettél?'
                : null,
            promptHelper: entry.answer == 'applied'
                ? 'Akár egyetlen helyzet is elég.'
                : null,
            titleHint: 'Gyakorlat',
            saving: c.saving,
            prompts: const [],
            onClose: () => unawaited(_close()),
            onTitleChanged: (value) =>
                c.update(c.entry!.copyWith(title: value)),
            onChanged: (v) => c.update(
              c.entry!.copyWith(note: v.plainText, noteDocument: v.json),
            ),
          ),
        ),
      );
    },
  );
}
