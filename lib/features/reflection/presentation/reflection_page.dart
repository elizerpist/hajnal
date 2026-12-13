import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/artwork/reflection_dawn.dart';
import '../../../core/editor/domain/editor_document.dart';
import '../../../core/editor/presentation/hajnal_editor.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/reflection_visual.dart';
import '../application/reflection_controller.dart';
import 'voice_memos.dart';

class ReflectionPage extends StatefulWidget {
  const ReflectionPage({super.key, required this.controller});
  final ReflectionController controller;
  @override
  State<ReflectionPage> createState() => _ReflectionPageState();
}

class _ReflectionPageState extends State<ReflectionPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(widget.controller.flush());
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden ||
          state == AppLifecycleState.detached) {
        unawaited(widget.controller.interruptVoice());
      }
    }
  }

  int? _promptIndex;
  bool _noteExpanded = false;
  bool _allowPop = false;
  bool _closing = false;
  HajnalEditorController? text;
  HajnalEditorController? note;

  Future<void> _close(ReflectionController controller) async {
    if (_closing) return;
    _closing = true;
    final wasRecording =
        controller.voice?.recording == true || controller.voice?.busy == true;
    await controller.interruptVoice();
    if ((wasRecording && controller.voice?.error != null) ||
        !await controller.flush() ||
        !mounted) {
      _closing = false;
      return;
    }
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _finish(ReflectionController controller) async {
    text?.setReadOnly(true);
    note?.setReadOnly(true);
    await controller.interruptVoice();
    final saved = await controller.finish();
    if (!mounted) return;
    if (saved) {
      setState(() => _allowPop = true);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.pop(context);
    } else {
      text?.setReadOnly(false);
      note?.setReadOnly(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(widget.controller.flush());
    unawaited(widget.controller.interruptVoice());
    text?.dispose();
    note?.dispose();
    super.dispose();
  }

  static const _prompts = [
    'Melyik pillanathoz térsz vissza fejben?',
    'Mi segített ma akár csak egy kicsit?',
    'Volt valami, amire igent vagy nemet szerettél volna mondani?',
  ];
  static const _labels = [
    'Nagyon nehéz',
    'Nehéz',
    'Vegyes',
    'Rendben volt',
    'Jó volt',
  ];
  static const _icons = [
    Icons.sentiment_very_dissatisfied,
    Icons.sentiment_dissatisfied,
    Icons.sentiment_neutral,
    Icons.sentiment_satisfied,
    Icons.sentiment_very_satisfied,
  ];
  static const _observations = {
    'remembered': 'Eszembe jutott.',
    'attempted': 'Megpróbáltam alkalmazni.',
    'no_opportunity': 'Ma nem volt rá alkalom.',
  };

  bool get _blocked =>
      widget.controller.saving ||
      widget.controller.voice?.recording == true ||
      widget.controller.voice?.busy == true;

  Future<void> _advance() async {
    final c = widget.controller;
    if (_blocked) return;
    final count = c.entry!.snapshot == null ? 2 : 3;
    if (c.step < count - 1) {
      text?.focusNode.unfocus();
      note?.focusNode.unfocus();
      c.move(1);
    } else {
      await _finish(c);
    }
  }

  Widget _date(BuildContext context, HajnalStyle style) => Text(
    DateUtils.isSameDay(widget.controller.entry!.date, DateTime.now())
        ? 'A mai nap'
        : MaterialLocalizations.of(
            context,
          ).formatCompactDate(widget.controller.entry!.date),
    key: const Key('reflection-date'),
    style: style.text(TextRole.helper),
  );

  Widget _header(BuildContext context, HajnalStyle style, int count) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 18, 8),
    child: Column(
      children: [
        Row(
          children: [
            BackButton(
              color: style.color('accent'),
              onPressed: () => unawaited(_close(widget.controller)),
            ),
            Expanded(
              child: Text(
                'Napi reflexió',
                style: style.text(TextRole.cardTitle),
              ),
            ),
            if (widget.controller.step != 1) ...[
              const SizedBox(width: 8),
              Flexible(child: _date(context, style)),
            ],
          ],
        ),
        if (widget.controller.step == 1)
          Row(
            children: [
              const SizedBox(width: 12),
              Expanded(child: _date(context, style)),
              Flexible(
                flex: 2,
                child: TextButton(
                  onPressed: _blocked ? null : () => unawaited(_advance()),
                  child: Text(count == 3 ? 'Mentés és tovább' : 'Mentés'),
                ),
              ),
            ],
          ),
        Semantics(
          label: '${widget.controller.step + 1} / $count',
          child: Row(
            children: List.generate(
              count,
              (i) => Expanded(
                child: Container(
                  height: 4,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: style
                        .color('accent')
                        .withValues(
                          alpha: i <= widget.controller.step ? 1 : .18,
                        ),
                    borderRadius: ReflectionVisual.progressRadius,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _moods(BuildContext context, HajnalStyle style) => LayoutBuilder(
    builder: (context, constraints) {
      final labelStyle = ReflectionVisual.moodLabel(style, selected: true);
      final heights = _labels.map((label) {
        final painter = TextPainter(
          text: TextSpan(text: label, style: labelStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: math.max(1, constraints.maxWidth - 96));
        final height = painter.height;
        painter.dispose();
        return height;
      });
      final height = math.max(56.0, heights.reduce(math.max) + 24);
      return Column(
        children: List.generate(5, (i) {
          final selected = widget.controller.entry!.mood == i + 1;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              selected: selected,
              button: true,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: ValueKey('reflection-mood-${i + 1}'),
                  borderRadius:
                      style.card(CardRole.small).borderRadius as BorderRadius?,
                  onTap: widget.controller.saving
                      ? null
                      : () => widget.controller.update(
                          widget.controller.entry!.copyWith(
                            mood: i + 1,
                            clearMood: selected,
                          ),
                        ),
                  child: Ink(
                    decoration: style.card(CardRole.small, selected: selected),
                    height: height,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Icon(_icons[i], color: ReflectionVisual.moodColors[i]),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _labels[i],
                            style: ReflectionVisual.moodLabel(
                              style,
                              selected: selected,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 24,
                          child: selected
                              ? Icon(Icons.check, color: style.color('accent'))
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      );
    },
  );

  Widget _practice(HajnalStyle style) {
    final c = widget.controller;
    final entry = c.entry!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Mai gyakorlat', style: style.text(TextRole.helper)),
        const SizedBox(height: 4),
        Text(
          entry.snapshot!.title ?? 'A mai gyakorlatom',
          style: style.text(TextRole.cardTitle),
        ),
        const SizedBox(height: 8),
        Text(entry.snapshot!.text, style: style.text(TextRole.body)),
        const SizedBox(height: 24),
        Text(
          'Hogyan találkoztál vele ma?',
          style: style.text(TextRole.cardTitle),
        ),
        const SizedBox(height: 8),
        for (final option in _observations.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: entry.observation == option.key
                  ? style.color('selected')
                  : Colors.transparent,
              borderRadius:
                  style.card(CardRole.small).borderRadius as BorderRadius?,
              child: ListTile(
                key: ValueKey('reflection-observation-${option.key}'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                leading: Icon(
                  entry.observation == option.key
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: style.color('accent'),
                ),
                title: Text(option.value, style: style.text(TextRole.body)),
                onTap: c.saving
                    ? null
                    : () => c.update(
                        c.entry!.copyWith(
                          observation: option.key,
                          clearObservation: entry.observation == option.key,
                        ),
                      ),
              ),
            ),
          ),
        if (!_noteExpanded && entry.note.trim().isEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _noteExpanded = true),
              icon: const Icon(Icons.add),
              label: const Text('Hozzáfűzök valamit'),
            ),
          )
        else ...[
          const SizedBox(height: 12),
          Text('Hozzáfűzök valamit', style: style.text(TextRole.helper)),
          HajnalEditor(
            controller: note!,
            placeholder: 'Írj, ha szeretnél…',
            onChanged: (v) => c.update(
              c.entry!.copyWith(note: v.plainText, noteDocument: v.json),
            ),
          ),
        ],
      ],
    );
  }

  Widget _choices(HajnalStyle style) => CustomScrollView(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.controller.step == 0
                    ? '01 / HANGULAT'
                    : '03 / GYAKORLAT',
                style: style
                    .text(TextRole.helper)
                    .copyWith(color: style.color('accent')),
              ),
              const SizedBox(height: 12),
              Text(
                widget.controller.step == 0
                    ? 'Hogyan érezted magad ma?'
                    : 'Amit gyakorlok',
                style: style.text(TextRole.title1),
              ),
              const SizedBox(height: 12),
              if (widget.controller.step == 0) ...[
                Text(
                  'Válaszd, ami most a legközelebb áll hozzád.',
                  style: style.text(TextRole.body),
                ),
                const SizedBox(height: 24),
                _moods(context, style),
              ] else
                _practice(style),
            ],
          ),
        ),
      ),
      SliverLayoutBuilder(
        builder: (context, constraints) {
          // Decoration only consumes spare space; content and actions always scroll.
          final spare =
              constraints.viewportMainAxisExtent -
              constraints.precedingScrollExtent -
              150 * MediaQuery.textScalerOf(context).scale(1);
          return SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (spare > 64)
                  SizedBox(
                    height: math.min(148, spare),
                    width: double.infinity,
                    child: ReflectionDawn(
                      practice: widget.controller.step == 2,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DecoratedBox(
                        decoration: ReflectionVisual.primaryButton(style),
                        child: FilledButton(
                          style: style
                              .button(ButtonRole.primary)
                              .copyWith(
                                backgroundColor: const WidgetStatePropertyAll(
                                  Colors.transparent,
                                ),
                              ),
                          onPressed: _blocked
                              ? null
                              : () => unawaited(_advance()),
                          child: Text(
                            widget.controller.step == 0
                                ? 'Tovább'
                                : 'Befejezés',
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _blocked
                            ? null
                            : () => unawaited(_advance()),
                        child: const Text('Kihagyom'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ],
  );

  Widget _writing(HajnalStyle style) {
    final c = widget.controller;
    final heading = Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Napi jegyzet', style: style.text(TextRole.title1)),
          if (_promptIndex == null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _setPrompt(0),
                child: const Text('Adj egy kérdést'),
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    _prompts[_promptIndex!],
                    style: style.text(TextRole.helper),
                  ),
                ),
                IconButton(
                  tooltip: 'Másik kérdés',
                  onPressed: () =>
                      _setPrompt((_promptIndex! + 1) % _prompts.length),
                  icon: const Icon(Icons.refresh),
                ),
                IconButton(
                  tooltip: 'Kérdés elrejtése',
                  onPressed: () => _setPrompt(null),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
        ],
      ),
    );
    Widget editor() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: AbsorbPointer(
        absorbing: c.saving,
        child: HajnalEditor(
          controller: text!,
          expands: true,
          placeholder: 'Kezdj el írni…',
          onChanged: (v) => c.update(
            c.entry!.copyWith(text: v.plainText, textDocument: v.json),
          ),
        ),
      ),
    );
    final memos = c.voice == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: VoiceMemosSection(
              controller: c,
              reflectionId: c.entry!.id,
              compact: true,
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * .4),
            child: SingleChildScrollView(child: heading),
          ),
          Expanded(child: editor()),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * .3),
            child: SingleChildScrollView(child: memos),
          ),
        ],
      ),
    );
  }

  void _setPrompt(int? index) {
    setState(() => _promptIndex = index);
    text?.revealCaret?.call();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.controller,
      if (widget.controller.voice != null) widget.controller.voice!,
    ]),
    builder: (context, _) {
      final c = widget.controller;
      final entry = c.entry;
      if (entry == null) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: c.error == null
                ? const CircularProgressIndicator()
                : const Text('A reflexió nem tölthető be.'),
          ),
        );
      }
      text ??= HajnalEditorController(
        EditorDocument.open(entry.textDocument, entry.text),
      );
      note ??= HajnalEditorController(
        EditorDocument.open(entry.noteDocument, entry.note),
      );
      text!.onBlur = () => unawaited(c.flush());
      note!.onBlur = () => unawaited(c.flush());
      final style = HajnalStyle.of(context);
      final count = entry.snapshot == null ? 2 : 3;
      return PopScope(
        canPop: _allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_close(c));
        },
        child: Scaffold(
          backgroundColor: style.color('background'),
          resizeToAvoidBottomInset: false,
          body: SafeArea(
            bottom: false,
            child: HajnalEditorHost(
              controller: c.step == 2 ? note! : text!,
              compactRail: c.step == 1,
              railLeading: c.step == 1 && c.voice != null
                  ? ReflectionVoiceButton(controller: c)
                  : null,
              child: LayoutBuilder(
                builder: (context, constraints) => Column(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * .55,
                      ),
                      child: SingleChildScrollView(
                        child: _header(context, style, count),
                      ),
                    ),
                    if (c.error != null)
                      Text(
                        'A mentés nem sikerült. Próbáld újra.',
                        style: style.text(TextRole.helper),
                      ),
                    Expanded(
                      child: c.step == 1 ? _writing(style) : _choices(style),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
