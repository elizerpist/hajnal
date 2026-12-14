import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/gestures.dart';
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
    _shownStep = widget.controller.step;
    _pages = PageController(initialPage: _shownStep);
    widget.controller.addListener(_syncStep);
    _titleFocus.addListener(_titleFocusChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _traceGesture(6);
      _resetSwipe(immediate: true);
      unawaited(widget.controller.flush());
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden ||
          state == AppLifecycleState.detached) {
        unawaited(widget.controller.interruptVoice());
      }
    }
  }

  final _outerScroll = ScrollController();
  double _normalScrollOffset = 0;
  bool _imeWasVisible = false;
  bool _writingImeSession = false;
  final _headerKey = GlobalKey();
  double _headerHeight = 100;
  final _seekTrackKey = GlobalKey();
  final _titleKey = GlobalKey();
  final _titleFocus = FocusNode();
  TextEditingController? _title;
  late final PageController _pages;
  late int _shownStep;

  void _syncStep() {
    final step = widget.controller.step;
    if (step == _shownStep) return;
    _shownStep = step;
    _resetSwipe(settle: false);
    _settlePage(step);
  }

  void _settlePage(int step) {
    if (!_pages.hasClients) return;
    _traceGesture(5, settling: true);
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _pages.jumpToPage(step);
    } else {
      unawaited(
        _pages
            .animateToPage(
              step,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
            )
            .whenComplete(() {
              if (mounted) _traceGesture(5, settling: false);
            }),
      );
    }
  }

  int? _promptIndex;
  bool _noteExpanded = false;
  int? _noteCardId;
  bool _allowPop = false;
  bool _closing = false;
  double _swipeDistance = 0;
  bool _swipeBlocked = false;
  int? _swipePointer;
  int _imePhase = 0;
  double _imeInset = 0;
  double _focusProgress = 0;

  // Codes: down/start/update/end/cancel/settle/lifecycle/IME; owners: wizard=1, seek=2, child=3, system edge=4.
  void _traceGesture(
    int code, {
    int? pointer,
    int? owner,
    bool? settling,
    bool? hitbox,
  }) {
    widget.controller.voice?.diagnostics.interaction(
      code,
      pointer: pointer ?? _swipePointer,
      ownerCode: owner,
      imePhase: _imePhase,
      blockedReasons: widget.controller.navigationBlockReasons,
      page: widget.controller.step,
      settling: settling,
      hitbox: hitbox,
      imeInset: _imeInset,
      imeProgress: _focusProgress,
    );
  }

  void _resetSwipe({bool settle = true, bool immediate = false}) {
    _swipePointer = null;
    _swipeDistance = 0;
    _swipeBlocked = false;
    if (!settle || !_pages.hasClients) return;
    if (immediate) {
      _pages.jumpToPage(widget.controller.step);
    } else {
      _settlePage(widget.controller.step);
    }
  }

  HajnalEditorController? text;
  HajnalEditorController? note;

  Future<void> _close(ReflectionController controller) async {
    if (_closing) return;
    _resetSwipe(immediate: true);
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
    widget.controller.removeListener(_syncStep);
    _pages.dispose();
    _outerScroll.dispose();
    unawaited(widget.controller.flush());
    unawaited(widget.controller.interruptVoice());
    text?.dispose();
    note?.dispose();
    _titleFocus.removeListener(_titleFocusChanged);
    _title?.dispose();
    _titleFocus.dispose();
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

  bool get _blocked => widget.controller.navigationBlocked;

  bool _startsInSeek(PointerEvent event) {
    final box = _seekTrackKey.currentContext?.findRenderObject();
    return box is RenderBox &&
        box.attached &&
        box.hasSize &&
        (Offset.zero & box.size).contains(box.globalToLocal(event.position));
  }

  void _titleFocusChanged() {
    if (_titleFocus.hasFocus) return;
    final title = _title;
    if (title != null && title.text.trim().isEmpty) title.clear();
    unawaited(widget.controller.flush());
  }

  Future<void> _selectStep(int index) async {
    final c = widget.controller;
    _resetSwipe(settle: false);
    if (index == c.step) return;
    if (_blocked) {
      _settlePage(c.step);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            c.voice?.recording == true || c.voice?.busy == true
                ? 'Előbb állítsd le a hangfelvételt.'
                : 'Várd meg a mentés befejezését.',
          ),
        ),
      );
      return;
    }
    final navigation = c.navigateTo(index);
    text?.focusNode.unfocus();
    note?.focusNode.unfocus();
    _titleFocus.unfocus();
    final changed = await navigation;
    if (!mounted) return;
    if (!changed) _settlePage(c.step);
    final header = _headerKey.currentContext;
    if (changed && header != null && header.mounted) {
      await Scrollable.ensureVisible(header);
    }
  }

  Future<void> _advance() async {
    final c = widget.controller;
    if (_blocked) return;
    if (c.step < 2) {
      await _selectStep(c.step + 1);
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

  Widget _header(BuildContext context, HajnalStyle style) => Padding(
    key: _headerKey,
    padding: const EdgeInsets.fromLTRB(12, 4, 18, 0),
    child: Column(
      children: [
        Row(
          children: [
            BackButton(
              color: style.color('accent'),
              onPressed: () => unawaited(_close(widget.controller)),
            ),
            Expanded(
              flex: 3,
              child: Text(
                'Napi reflexió',
                style: style.text(TextRole.cardTitle),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(flex: 2, child: _date(context, style)),
            IconButton(
              tooltip:
                  'Fókusznézet: ${widget.controller.focusMode.label} (${widget.controller.focusMode.index + 1}/3)',
              onPressed: widget.controller.cycleFocusMode,
              icon: Badge(
                backgroundColor: style.color('selected'),
                textColor: style.color('accent'),
                label: Text('${widget.controller.focusMode.index + 1}'),
                child: const Icon(Icons.view_compact_alt_outlined),
              ),
            ),
          ],
        ),
        Row(
          children: List.generate(3, (i) {
            final c = widget.controller;
            final active = c.step == i;
            final label = const ['Hangulat', 'Írás', 'Gyakorlat'][i];
            final color = style
                .color('accent')
                .withValues(
                  alpha: active
                      ? 1
                      : c.visitedSteps.contains(i)
                      ? .5
                      : .16,
                );
            return Expanded(
              child: Semantics(
                key: Key('reflection-step-$i'),
                label: '$label, ${i + 1} / 3',
                selected: active,
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: Container(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: ReflectionVisual.progressRadius,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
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

  Widget _savedPractice(
    HajnalStyle style, {
    required Key key,
    required String title,
    required String question,
    required String? observation,
    required String noteText,
    required String? document,
  }) => Padding(
    key: key,
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: style.text(TextRole.cardTitle)),
        if (question.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(question, style: style.text(TextRole.body)),
        ],
        if (observation != null) ...[
          const SizedBox(height: 8),
          Text(
            _observations[observation] ?? observation,
            style: style.text(TextRole.body),
          ),
        ],
        if (noteText.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          HajnalEditorReader(
            key: ValueKey((key, document, noteText)),
            text: noteText,
            document: document,
          ),
        ],
      ],
    ),
  );

  Widget _practice(HajnalStyle style) {
    final c = widget.controller;
    final entry = c.entry!;
    if (c.practiceError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'A gyakorlat nem tölthető be. Próbáld újra.',
            style: style.text(TextRole.body),
          ),
          TextButton(
            onPressed: c.navigationBlocked ? null : c.reloadPractice,
            child: const Text('Újrapróbálás'),
          ),
        ],
      );
    }
    final view = c.practiceView;
    if (view == null) return const Center(child: CircularProgressIndicator());
    final card = view.activeCard;
    final answer = c.practiceAnswer;
    final previous = view.answers
        .where((a) => !view.live || a.cardId != card?.id)
        .toList();
    final legacy =
        entry.snapshot != null ||
        entry.observation != null ||
        entry.note.trim().isNotEmpty;
    final showLegacy =
        legacy &&
        (!view.live ||
            entry.observation != null ||
            entry.note.trim().isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (view.live && card != null && answer != null) ...[
          Text('Mai gyakorlat', style: style.text(TextRole.helper)),
          const SizedBox(height: 4),
          Text(
            card.title ?? 'A mai gyakorlatom',
            style: style.text(TextRole.cardTitle),
          ),
          const SizedBox(height: 8),
          Text(card.text, style: style.text(TextRole.body)),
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
                color: answer.observation == option.key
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
                    answer.observation == option.key
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: style.color('accent'),
                  ),
                  title: Text(option.value, style: style.text(TextRole.body)),
                  onTap: c.saving
                      ? null
                      : () {
                          final current = c.practiceAnswer;
                          if (current == null ||
                              current.cardId != answer.cardId) {
                            return;
                          }
                          c.updatePractice(
                            current.copyWith(
                              observation: option.key,
                              clearObservation:
                                  current.observation == option.key,
                            ),
                          );
                        },
                ),
              ),
            ),
          if (!_noteExpanded && answer.note.trim().isEmpty)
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
              key: ValueKey(answer.cardId),
              controller: note!,
              placeholder: 'Írj, ha szeretnél…',
              onChanged: (v) {
                final current = c.practiceAnswer;
                if (current == null || current.cardId != answer.cardId) {
                  return;
                }
                c.updatePractice(
                  current.copyWith(note: v.plainText, noteDocument: v.json),
                );
              },
            ),
          ],
        ] else if (view.live)
          Text('Nincs aktív gyakorlatod.', style: style.text(TextRole.body)),
        if (!view.live || previous.isNotEmpty || showLegacy) ...[
          const SizedBox(height: 24),
          Text(
            view.live ? 'Korábbi válaszaim' : 'Ezt gyakoroltam',
            style: style.text(TextRole.helper),
          ),
          if (previous.isEmpty && !showLegacy)
            Text(
              'Erre a napra nincs elmentett gyakorlatválasz.',
              style: style.text(TextRole.body),
            ),
          for (final saved in previous)
            _savedPractice(
              style,
              key: ValueKey('practice-answer-${saved.cardId}'),
              title: saved.title ?? 'Korábbi gyakorlat',
              question: saved.cardText,
              observation: saved.observation,
              noteText: saved.note,
              document: saved.noteDocument,
            ),
          if (showLegacy)
            _savedPractice(
              style,
              key: const ValueKey('practice-legacy'),
              title:
                  entry.snapshot?.title ??
                  'Korábbi gyakorlat (azonosító nélkül)',
              question: entry.snapshot?.text ?? '',
              observation: entry.observation,
              noteText: entry.note,
              document: entry.noteDocument,
            ),
        ],
      ],
    );
  }

  Widget _choices(HajnalStyle style, {required bool practice}) =>
      CustomScrollView(
        primary: false,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    practice ? '03 / GYAKORLAT' : '01 / HANGULAT',
                    style: style
                        .text(TextRole.helper)
                        .copyWith(color: style.color('accent')),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    practice ? 'Amit gyakorlok' : 'Hogyan érezted magad ma?',
                    style: style.text(TextRole.title1),
                  ),
                  const SizedBox(height: 12),
                  if (!practice) ...[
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
        ],
      );

  Widget _actions(HajnalStyle style) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          key: const Key('reflection-primary-action'),
          decoration: ReflectionVisual.primaryButton(style),
          child: FilledButton(
            style: style
                .button(ButtonRole.primary)
                .copyWith(
                  backgroundColor: const WidgetStatePropertyAll(
                    Colors.transparent,
                  ),
                ),
            onPressed: _blocked ? null : () => unawaited(_advance()),
            child: Text(
              widget.controller.step == 0
                  ? 'Tovább'
                  : widget.controller.step == 1
                  ? 'Mentés és tovább'
                  : 'Befejezés',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        TextButton(
          onPressed: _blocked ? null : () => unawaited(_advance()),
          child: const Text('Kihagyom'),
        ),
      ],
    ),
  );

  Widget _writing(
    HajnalStyle style, {
    required bool focus,
    required double progress,
  }) {
    final c = widget.controller;
    final morph = c.focusMode == ReflectionFocusMode.morph;
    final heading = Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                        child: BackButton(
                          onPressed: () => unawaited(_close(c)),
                        ),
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
                      child: morph
                          ? TextButton(
                              onPressed: () =>
                                  FocusManager.instance.primaryFocus?.unfocus(),
                              child: const Text('Kész'),
                            )
                          : IconButton(
                              tooltip: 'Gépelés bezárása',
                              onPressed: () =>
                                  FocusManager.instance.primaryFocus?.unfocus(),
                              icon: const Icon(Icons.keyboard_hide_outlined),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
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
              seekTrackKey: _seekTrackKey,
            ),
          );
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
                    ((compact ? .22 : .3) + .7 * progress),
              ),
              child: SingleChildScrollView(child: heading),
            ),
            Expanded(child: editor()),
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
        if (c.voice == null) return content();
        final fab = Padding(
          key: const Key('reflection-voice-fab-area'),
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 12),
          child: ReflectionVoiceButton(controller: c),
        );
        // The same element tree preserves editor state across IME layout changes.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: content()),
            _focusReveal(
              progress: c.voice!.recording || c.voice!.busy ? 0 : progress,
              child: Align(alignment: Alignment.centerRight, child: fab),
            ),
          ],
        );
      },
    );
  }

  Widget _focusReveal({required double progress, required Widget child}) =>
      ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1 - progress,
          child: Visibility(
            visible: progress < 1,
            maintainState: true,
            child: IgnorePointer(
              ignoring: progress > 0,
              child: ExcludeSemantics(excluding: progress > 0, child: child),
            ),
          ),
        ),
      );

  Widget _titleField(HajnalStyle style, {required double progress}) =>
      KeyedSubtree(
        key: _titleKey,
        child: TextField(
          key: const Key('reflection-title'),
          controller: _title,
          focusNode: _titleFocus,
          enabled: !widget.controller.saving,
          maxLines: 1,
          style: TextStyle.lerp(
            style.text(TextRole.title1),
            style.text(TextRole.cardTitle),
            progress,
          ),
          decoration: const InputDecoration(
            hintText: 'Napi jegyzet',
            border: InputBorder.none,
            isDense: true,
          ),
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => text?.focusNode.requestFocus(),
          onChanged: (value) => widget.controller.update(
            widget.controller.entry!.copyWith(
              title: value.trim().isEmpty ? '' : value,
            ),
          ),
        ),
      );

  void _setPrompt(int? index) {
    setState(() => _promptIndex = index);
    text?.revealCaret?.call();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.controller,
      _titleFocus,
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
      _title ??= TextEditingController(
        text: (entry.title?.trim().isEmpty ?? true) ? '' : entry.title,
      );
      text ??= HajnalEditorController(
        EditorDocument.open(entry.textDocument, entry.text),
      );
      if (note == null || _noteCardId != c.practiceAnswer?.cardId) {
        final previousNote = note;
        _noteCardId = c.practiceAnswer?.cardId;
        _noteExpanded = false;
        note = HajnalEditorController(
          EditorDocument.open(
            c.practiceAnswer?.noteDocument,
            c.practiceAnswer?.note ?? '',
          ),
        );
        if (previousNote != null) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => previousNote.dispose(),
          );
        }
      }
      text!.onBlur = () => unawaited(c.flush());
      note!.onBlur = () => unawaited(c.flush());
      final style = HajnalStyle.of(context);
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
              keyboardOnlyRail: true,
              railEnabled: !_titleFocus.hasFocus,
              child: Builder(
                builder: (context) {
                  final transition = HajnalImeVisibility.transitionOf(context);
                  final traceIme =
                      _imePhase != transition.phase.index ||
                      _imeInset != transition.inset;
                  if (traceIme) {
                    _imePhase = transition.phase.index;
                    _imeInset = transition.inset;
                  }
                  if (!transition.active) {
                    _writingImeSession = false;
                  } else if (c.step == 1) {
                    _writingImeSession = true;
                  }
                  final focus =
                      _writingImeSession && HajnalImeVisibility.of(context);
                  if (focus != _imeWasVisible) {
                    _imeWasVisible = focus;
                    if (focus && _outerScroll.hasClients) {
                      _normalScrollOffset = _outerScroll.offset;
                    } else if (!focus) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted &&
                            !_imeWasVisible &&
                            _outerScroll.hasClients) {
                          _outerScroll.jumpTo(
                            _normalScrollOffset.clamp(
                              0,
                              _outerScroll.position.maxScrollExtent,
                            ),
                          );
                        }
                      });
                    }
                  }
                  final headerBox = _headerKey.currentContext
                      ?.findRenderObject();
                  if (headerBox is RenderBox &&
                      headerBox.hasSize &&
                      headerBox.size.height > 0) {
                    _headerHeight = headerBox.size.height;
                  }
                  final headerHeight = _headerHeight;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    final box = _headerKey.currentContext?.findRenderObject();
                    if (box is RenderBox &&
                        box.hasSize &&
                        box.size.height > 0 &&
                        box.size.height != _headerHeight) {
                      setState(() => _headerHeight = box.size.height);
                    }
                  });
                  // Header and title share the same actual IME displacement.
                  final imeProgress =
                      (transition.inset / math.max(1, headerHeight)).clamp(
                        0.0,
                        1.0,
                      );
                  final headerTravel =
                      !_writingImeSession ||
                          c.focusMode == ReflectionFocusMode.fixedHeader
                      ? 0.0
                      : headerHeight * imeProgress;
                  _focusProgress = imeProgress;
                  if (traceIme) _traceGesture(7);
                  return RawGestureDetector(
                    key: const Key('reflection-page-swipe'),
                    behavior: HitTestBehavior.translucent,
                    gestures: {
                      _ReflectionHorizontalDragRecognizer:
                          GestureRecognizerFactoryWithHandlers<
                            _ReflectionHorizontalDragRecognizer
                          >(
                            () => _ReflectionHorizontalDragRecognizer(),
                            (recognizer) => recognizer
                              ..screenWidth = MediaQuery.sizeOf(context).width
                              ..excludesStart = _startsInSeek
                              ..onPointerDecision = (event, owner) {
                                _traceGesture(
                                  0,
                                  pointer: event.pointer,
                                  owner: owner,
                                  hitbox: owner == 2,
                                );
                              }
                              ..onPointerStart = (event) {
                                _resetSwipe(immediate: true);
                                _swipePointer = event.pointer;
                              }
                              ..onStart = (details) {
                                if (_swipePointer == null) return;
                                _traceGesture(1, owner: 1);
                                _swipeDistance =
                                    details.globalPosition.dx -
                                    recognizer.startX;
                                _swipeBlocked = _blocked;
                              }
                              ..onUpdate = (details) {
                                if (_swipePointer == null) return;
                                _swipeDistance += details.primaryDelta ?? 0;
                                _swipeBlocked = _swipeBlocked || _blocked;
                                _traceGesture(2, owner: 1);
                                if (!_swipeBlocked && _pages.hasClients) {
                                  final width =
                                      _pages.position.viewportDimension;
                                  final offset =
                                      (c.step * width - _swipeDistance).clamp(
                                        0.0,
                                        2 * width,
                                      );
                                  _pages.jumpTo(offset);
                                }
                              }
                              ..onCancel = () {
                                _traceGesture(4, owner: 3);
                                _resetSwipe();
                              }
                              ..onEnd = (_) {
                                if (_swipePointer == null) return;
                                _traceGesture(3, owner: 1);
                                final next =
                                    c.step + (_swipeDistance < 0 ? 1 : -1);
                                if (_swipeBlocked ||
                                    _swipeDistance.abs() < 40 ||
                                    next < 0 ||
                                    next > 2) {
                                  _resetSwipe();
                                } else {
                                  _resetSwipe(settle: false);
                                  unawaited(_selectStep(next));
                                }
                              },
                          ),
                    },
                    child: Listener(
                      onPointerCancel: (event) {
                        if (event.pointer != _swipePointer) return;
                        _traceGesture(4, owner: 1);
                        _resetSwipe(immediate: true);
                      },
                      child: CustomScrollView(
                        key: const Key('reflection-outer-scroll'),
                        controller: _outerScroll,
                        primary: false,
                        slivers: [
                          SliverToBoxAdapter(
                            child: ClipRect(
                              key: const Key('reflection-header-motion'),
                              child: SizedBox(
                                height: headerHeight - headerTravel,
                                child: OverflowBox(
                                  alignment: Alignment.topCenter,
                                  minHeight: 0,
                                  maxHeight: double.infinity,
                                  child: Transform.translate(
                                    offset: Offset(0, -headerTravel),
                                    child: Visibility(
                                      visible: headerTravel < headerHeight,
                                      maintainState: true,
                                      child: IgnorePointer(
                                        ignoring: headerTravel > 0,
                                        child: ExcludeSemantics(
                                          excluding: headerTravel > 0,
                                          child: _header(context, style),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SliverLayoutBuilder(
                            builder: (context, constraints) {
                              final minimum =
                                  440 *
                                  MediaQuery.textScalerOf(context).scale(1) *
                                  (1 - imeProgress);
                              final height = math.max(
                                minimum,
                                constraints.viewportMainAxisExtent -
                                    constraints.precedingScrollExtent,
                              );
                              return SliverToBoxAdapter(
                                child: SizedBox(
                                  height: height,
                                  child: Stack(
                                    children: [
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        height: math.min(
                                          height * .6,
                                          MediaQuery.sizeOf(context).width *
                                              312 /
                                              412,
                                        ),
                                        child: Opacity(
                                          opacity: 1 - .75 * imeProgress,
                                          child: RepaintBoundary(
                                            child: ReflectionDawn(
                                              practice: c.step == 2,
                                              palette: ReflectionVisual.dawnFor(
                                                style,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Column(
                                        children: [
                                          if (c.error != null)
                                            Text(
                                              'A mentés nem sikerült. Próbáld újra.',
                                              style: style.text(
                                                TextRole.helper,
                                              ),
                                            ),
                                          Expanded(
                                            child: PageView(
                                              controller: _pages,
                                              physics:
                                                  const NeverScrollableScrollPhysics(),
                                              children: [
                                                _KeepPageAlive(
                                                  child: _choices(
                                                    style,
                                                    practice: false,
                                                  ),
                                                ),
                                                _KeepPageAlive(
                                                  child: _writing(
                                                    style,
                                                    focus: focus,
                                                    progress: imeProgress,
                                                  ),
                                                ),
                                                _KeepPageAlive(
                                                  child: _choices(
                                                    style,
                                                    practice: true,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          _focusReveal(
                                            progress: imeProgress,
                                            child: Visibility(
                                              visible: !transition.active,
                                              maintainState: true,
                                              maintainSize: true,
                                              maintainAnimation: true,
                                              child: _actions(style),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _KeepPageAlive extends StatefulWidget {
  const _KeepPageAlive({required this.child});
  final Widget child;
  @override
  State<_KeepPageAlive> createState() => _KeepPageAliveState();
}

class _KeepPageAliveState extends State<_KeepPageAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _ReflectionHorizontalDragRecognizer
    extends HorizontalDragGestureRecognizer {
  double screenWidth = 0;
  bool Function(PointerEvent)? excludesStart;
  ValueChanged<PointerDownEvent>? onPointerStart;
  void Function(PointerEvent, int)? onPointerDecision;
  double startX = 0;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    startX = event.position.dx;
    onPointerStart?.call(event);
    super.addAllowedPointer(event);
  }

  @override
  bool isPointerAllowed(PointerEvent event) {
    final seek = excludesStart?.call(event) ?? false;
    final edge = event.position.dx < 24 || event.position.dx > screenWidth - 24;
    onPointerDecision?.call(
      event,
      seek
          ? 2
          : edge
          ? 4
          : 1,
    );
    return !seek && !edge && super.isPointerAllowed(event);
  }
}
