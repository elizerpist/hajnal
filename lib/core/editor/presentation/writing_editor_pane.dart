import '../domain/editor_document.dart';
import 'package:flutter/material.dart';
import '../application/writing_focus_preferences.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/domain/style_roles.dart';
import 'hajnal_editor.dart';
import 'full_page_writing_shell.dart';

class WritingEditorPane extends StatefulWidget {
  const WritingEditorPane({
    super.key,
    required this.editor,
    required this.title,
    required this.titleFocus,
    required this.focusMode,
    required this.progress,
    required this.saving,
    required this.onTitleChanged,
    required this.onChanged,
    required this.onClose,
    required this.prompts,
    this.editorVisible = true,
    this.titleHint = 'Napi jegyzet',
    this.introduction,
    this.promptLabel,
    this.promptHelper,
    this.focusAction,
    this.memos,
    this.voiceButton,
    this.voiceActive = false,
    this.protectHorizontalInput = false,
  });
  final HajnalEditorController editor;
  final TextEditingController title;
  final FocusNode titleFocus;
  final WritingFocusMode focusMode;
  final double progress;
  final bool saving, voiceActive, editorVisible;
  final bool protectHorizontalInput;
  final ValueChanged<String> onTitleChanged;
  final ValueChanged<EditorDocument> onChanged;
  final VoidCallback onClose;
  final List<String> prompts;
  final String titleHint;
  final Widget? memos, voiceButton, focusAction, introduction;
  final String? promptLabel, promptHelper;
  @override
  State<WritingEditorPane> createState() => _WritingEditorPaneState();
}

class _WritingEditorPaneState extends State<WritingEditorPane> {
  int? _promptIndex;
  final _titleKey = GlobalKey();
  // A background pager must never claim a drag that began in an input region.
  Widget _input(Widget child) => !widget.protectHorizontalInput
      ? child
      : GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: (_) {},
          child: child,
        );
  Widget _focusReveal({required double progress, required Widget child}) =>
      WritingFocusReveal(progress: progress, child: child);
  Widget _titleField(HajnalStyle style, {required double progress}) => _input(
    KeyedSubtree(
      key: _titleKey,
      child: TextField(
        key: const Key('reflection-title'),
        controller: widget.title,
        focusNode: widget.titleFocus,
        enabled: !widget.saving,
        maxLines: 1,
        style: TextStyle.lerp(
          style.text(TextRole.title1),
          style.text(TextRole.cardTitle),
          progress,
        ),
        decoration: InputDecoration(
          hintText: widget.titleHint,
          border: InputBorder.none,
          isDense: true,
        ),
        textInputAction: TextInputAction.next,
        onSubmitted: (_) => widget.editor.focusNode.requestFocus(),
        onChanged: widget.onTitleChanged,
      ),
    ),
  );
  void _setPrompt(int? index) {
    setState(() => _promptIndex = index);
    widget.editor.revealCaret?.call();
  }

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final progress = widget.progress;
    final morph = widget.focusMode == WritingFocusMode.morph;
    final heading = Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.introduction != null)
            _focusReveal(progress: progress, child: widget.introduction!),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (morph)
                SizedBox(
                  width: 48 * progress,
                  height: 48,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.centerLeft,
                      minWidth: 48,
                      maxWidth: 48,
                      child: Visibility(
                        visible: progress > 0,
                        maintainState: true,
                        child: BackButton(onPressed: () => widget.onClose()),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: _titleField(style, progress: morph ? progress : 0),
              ),
              SizedBox(
                width: (morph ? 64 : 48) * progress,
                height: 48,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.centerRight,
                    minWidth: morph ? 64 : 48,
                    maxWidth: morph ? 64 : 48,
                    child: Visibility(
                      visible: progress > 0,
                      maintainState: true,
                      child:
                          widget.focusAction ??
                          (morph
                              ? TextButton(
                                  onPressed: () => FocusManager
                                      .instance
                                      .primaryFocus
                                      ?.unfocus(),
                                  child: const Text('Kész'),
                                )
                              : IconButton(
                                  tooltip: 'Gépelés bezárása',
                                  onPressed: () => FocusManager
                                      .instance
                                      .primaryFocus
                                      ?.unfocus(),
                                  icon: const Icon(
                                    Icons.keyboard_hide_outlined,
                                  ),
                                )),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (widget.prompts.isNotEmpty)
            _focusReveal(
              progress: progress,
              child: _promptIndex == null
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => _setPrompt(0),
                        child: const Text('Adj egy kérdést'),
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            widget.prompts[_promptIndex!],
                            style: style.text(TextRole.helper),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Másik kérdés',
                          onPressed: () => _setPrompt(
                            (_promptIndex! + 1) % widget.prompts.length,
                          ),
                          icon: const Icon(Icons.refresh),
                        ),
                        IconButton(
                          tooltip: 'Kérdés elrejtése',
                          onPressed: () => _setPrompt(null),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
            ),
          if (widget.promptLabel != null)
            _focusReveal(
              progress: progress,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.promptLabel!,
                    style: style.text(TextRole.cardTitle),
                  ),
                  if (widget.promptHelper != null)
                    Text(
                      widget.promptHelper!,
                      style: style.text(TextRole.helper),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    Widget editor() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: _input(
        AbsorbPointer(
          absorbing: widget.saving,
          child: HajnalEditor(
            controller: widget.editor,
            expands: true,
            placeholder: 'Kezdj el írni…',
            onChanged: widget.onChanged,
          ),
        ),
      ),
    );
    final memos = _input(widget.memos ?? const SizedBox.shrink());
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 250;
        Widget content() => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    constraints.maxHeight *
                    ((widget.introduction != null
                            ? .82
                            : compact
                            ? .22
                            : .3) +
                        (widget.introduction != null ? .18 : .7) * progress),
              ),
              child: SingleChildScrollView(child: heading),
            ),
            Expanded(
              child: Visibility(
                visible: widget.editorVisible,
                maintainState: true,
                replacement: const SizedBox.expand(),
                child: editor(),
              ),
            ),
            _focusReveal(
              progress: progress,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * .25,
                ),
                child: SingleChildScrollView(child: memos),
              ),
            ),
          ],
        );
        if (widget.voiceButton == null) return content();
        final fab = Padding(
          key: const Key('reflection-voice-fab-area'),
          padding: const EdgeInsets.fromLTRB(24, 8, 16, 12),
          child: _input(widget.voiceButton!),
        );
        // The same element tree preserves editor state across IME layout changes.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: content()),
            _focusReveal(
              progress: widget.voiceActive ? 0 : progress,
              child: Align(alignment: Alignment.centerRight, child: fab),
            ),
          ],
        );
      },
    );
  }
}
