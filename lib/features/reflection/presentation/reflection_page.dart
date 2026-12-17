import '../../../core/editor/application/daily_entry_conflict.dart';
import '../../practice/presentation/practice_snapshot_surface.dart';
import '../../practice/application/practice_controller.dart';
import '../../practice/application/practice_store.dart';
import '../../practice/presentation/practice_manager.dart';
import '../../../core/editor/presentation/full_page_writing_shell.dart';
import '../../../core/editor/presentation/writing_editor_pane.dart';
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
import '../application/practice_entry_store.dart' show practiceAnswerLabel;
import 'voice_memos.dart';

class ReflectionPage extends StatefulWidget {
  const ReflectionPage({
    super.key,
    required this.controller,
    this.practiceController,
    this.writingOnly = false,
  });
  final ReflectionController controller;
  final PracticeController? practiceController;
  final bool writingOnly;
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
    _practiceTitleFocus.addListener(_titleFocusChanged);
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
  final _headerKey = GlobalKey();
  final _seekTrackKey = GlobalKey();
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

  final _practiceEditors = <int, HajnalEditorController>{};
  final _practiceTitles = <int, TextEditingController>{};
  final _practiceTitleFocus = FocusNode();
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

  Future<void> _finish(
    ReflectionController controller, {
    bool skipPractice = false,
  }) async {
    text?.setReadOnly(true);
    note?.setReadOnly(true);
    await controller.interruptVoice();
    final saved = widget.writingOnly || skipPractice
        ? await controller.saveWriting()
        : await controller.finish();
    if (!mounted) return;
    if (saved) {
      setState(() => _allowPop = true);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.pop(context);
    } else {
      text?.setReadOnly(false);
      note?.setReadOnly(false);
      if (controller.error case DailyEntryConflict(:final message)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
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
    for (final editor in _practiceEditors.values) {
      editor.dispose();
    }
    for (final title in _practiceTitles.values) {
      title.dispose();
    }
    _practiceTitleFocus.removeListener(_titleFocusChanged);
    _practiceTitleFocus.dispose();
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
  bool get _blocked => widget.controller.navigationBlocked;

  bool _startsInSeek(PointerEvent event) {
    final box = _seekTrackKey.currentContext?.findRenderObject();
    return box is RenderBox &&
        box.attached &&
        box.hasSize &&
        (Offset.zero & box.size).contains(box.globalToLocal(event.position));
  }

  void _titleFocusChanged() {
    if (_titleFocus.hasFocus || _practiceTitleFocus.hasFocus) return;
    final title = _title;
    if (title != null && title.text.trim().isEmpty) title.clear();
    unawaited(widget.controller.flush());
  }

  Future<void> _selectStep(int index) async {
    final c = widget.controller;
    _resetSwipe(settle: false);
    if (index == c.step) return;
    if (widget.writingOnly || _blocked) {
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
    if (widget.writingOnly) {
      await _finish(c);
    } else if (c.step < 2) {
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
            Expanded(flex: 2, child: _date(context, style)),
            WritingFocusModeButton(
              mode: widget.controller.focusMode,
              onPressed: widget.controller.cycleFocusMode,
            ),
          ],
        ),
        if (!widget.writingOnly)
          Row(
            children: List.generate(3, (i) {
              final c = widget.controller;
              final active = c.step == i;
              final label = const ['Hangulat', 'Írás', 'Gyakorlás'][i];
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

  Future<void> _selectPractice() async {
    final manager = widget.practiceController;
    if (manager == null ||
        widget.controller.navigationBlocked ||
        widget.controller.practiceView?.live != true) {
      return;
    }
    final selected = await showDialog<PracticeCard>(
      context: context,
      builder: (_) => PracticeManager(controller: manager, selectionMode: true),
    );
    if (selected == null || !mounted) return;
    note?.focusNode.unfocus();
    _practiceTitleFocus.unfocus();
    await widget.controller.selectPractice(selected);
  }

  Widget _practiceIntroduction(HajnalStyle style) {
    final c = widget.controller;
    final view = c.practiceView;
    final answer = c.practiceAnswer;
    final selectable = view?.live == true && widget.practiceController != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '03 / GYAKORLÁS',
          style: style
              .text(TextRole.helper)
              .copyWith(color: style.color('accent')),
        ),
        const SizedBox(height: 12),
        Text('Gyakorlás', style: style.text(TextRole.title1)),
        const SizedBox(height: 12),
        Text('Melyik gyakorlatról írsz ma?', style: style.text(TextRole.body)),
        const SizedBox(height: 12),
        if (c.practiceError != null) ...[
          Text(switch (c.practiceError) {
            DailyEntryConflict(:final message) => message,
            _ => 'A gyakorlat nem tölthető be. Próbáld újra.',
          }, style: style.text(TextRole.body)),
          TextButton(
            onPressed: c.navigationBlocked ? null : c.reloadPractice,
            child: const Text('Újrapróbálás'),
          ),
        ] else if (view == null)
          const Center(child: CircularProgressIndicator())
        else if (answer == null)
          TextButton(
            key: const Key('practice-selected-card'),
            onPressed: selectable && view.cards.isNotEmpty
                ? _selectPractice
                : null,
            child: Text(
              view.cards.isEmpty
                  ? 'Még nincs gyakorlatkártyád. Ezt a lépést kihagyhatod.'
                  : 'Válassz egy gyakorlatot',
            ),
          )
        else ...[
          PracticeSnapshotSurface(
            key: const Key('practice-selected-card'),
            cardId: answer.cardId,
            title: answer.title,
            text: answer.cardText,
            onTap: selectable ? _selectPractice : null,
          ),
          const SizedBox(height: 12),
          if (view.live == true)
            RadioGroup<String>(
              groupValue: answer.observation,
              onChanged: (value) {
                if (!c.saving) {
                  c.updatePractice(answer.copyWith(observation: value));
                }
              },
              child: Column(
                children: [
                  for (final option in const ['applied', 'not_applied'])
                    RadioListTile<String>(
                      key: ValueKey('reflection-observation-$option'),
                      title: Text(
                        practiceAnswerLabel(option),
                        style: style.text(TextRole.body),
                      ),
                      value: option,
                      enabled: !c.saving,
                    ),
                ],
              ),
            )
          else
            Text(
              practiceAnswerLabel(answer.observation),
              style: style.text(TextRole.body),
            ),
          if (view.live &&
              answer.observation != null &&
              answer.observation != 'applied' &&
              answer.observation != 'not_applied')
            Text(
              practiceAnswerLabel(answer.observation),
              style: style.text(TextRole.helper),
            ),
        ],
      ],
    );
  }

  Widget _practice(HajnalStyle style, {required double progress}) {
    final c = widget.controller;
    final answer = c.practiceAnswer;
    final title = answer == null ? null : _practiceTitles[answer.cardId];
    if (answer != null && title != null) {
      final applied = answer.observation == 'applied';
      return WritingEditorPane(
        editor: note!,
        title: title,
        titleFocus: _practiceTitleFocus,
        introduction: _practiceIntroduction(style),
        editorVisible: applied,
        promptLabel: applied ? 'Mikor sikerült, és mit tettél?' : null,
        promptHelper: applied ? 'Akár egyetlen helyzet is elég.' : null,
        focusMode: c.focusMode,
        progress: progress,
        saving: c.saving || c.practiceView?.live != true,
        titleHint: 'Gyakorlat',
        onTitleChanged: (value) =>
            c.updatePractice(c.practiceAnswer!.copyWith(ownTitle: value)),
        onChanged: (v) => c.updatePractice(
          c.practiceAnswer!.copyWith(note: v.plainText, noteDocument: v.json),
        ),
        onClose: () => unawaited(_close(c)),
        prompts: const [],
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
      child: _practiceIntroduction(style),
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
                    practice ? '03 / GYAKORLÁS' : '01 / HANGULAT',
                    style: style
                        .text(TextRole.helper)
                        .copyWith(color: style.color('accent')),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    practice ? 'Gyakorlás' : 'Hogyan érezted magad ma?',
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
                    _practice(style, progress: 0),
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
        WritingPrimaryAction(
          key: const Key('reflection-primary-action'),
          onPressed: _blocked ? null : () => unawaited(_advance()),
          label: widget.writingOnly
              ? 'Mentés'
              : widget.controller.step == 0
              ? 'Tovább'
              : widget.controller.step == 1
              ? 'Mentés és tovább'
              : 'Befejezés',
        ),
        if (!widget.writingOnly)
          TextButton(
            onPressed: _blocked
                ? null
                : () => unawaited(
                    widget.controller.step == 2
                        ? _finish(widget.controller, skipPractice: true)
                        : _advance(),
                  ),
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
    return WritingEditorPane(
      editor: text!,
      title: _title!,
      titleFocus: _titleFocus,
      focusMode: c.focusMode,
      progress: progress,
      saving: c.saving,
      onClose: () => unawaited(_close(c)),
      prompts: _prompts,
      onTitleChanged: (value) =>
          c.update(c.entry!.copyWith(title: value.trim().isEmpty ? '' : value)),
      onChanged: (v) =>
          c.update(c.entry!.copyWith(text: v.plainText, textDocument: v.json)),
      memos: c.voice == null
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: VoiceMemosSection(
                controller: c,
                reflectionId: c.entry!.id,
                compact: true,
                seekTrackKey: _seekTrackKey,
              ),
            ),
      voiceButton: c.voice == null
          ? null
          : ReflectionVoiceButton(controller: c),
      voiceActive: c.voice?.recording == true || c.voice?.busy == true,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.controller,
      _titleFocus,
      _practiceTitleFocus,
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
      final practice = c.practiceAnswer;
      if (practice != null) {
        note = _practiceEditors.putIfAbsent(
          practice.cardId,
          () => HajnalEditorController(
            EditorDocument.open(practice.noteDocument, practice.note),
          ),
        );
        _practiceTitles.putIfAbsent(
          practice.cardId,
          () => TextEditingController(text: practice.ownTitle ?? ''),
        );
      } else {
        note ??= text;
      }
      text!.onBlur = () => unawaited(c.flush());
      note!.onBlur = () => unawaited(c.flush());
      final style = HajnalStyle.of(context);
      return PopScope(
        canPop: _allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_close(c));
        },
        child: FullPageWritingShell(
          editor: !widget.writingOnly && c.step == 2 ? note! : text!,
          railEnabled: !_titleFocus.hasFocus && !_practiceTitleFocus.hasFocus,
          writingActive: widget.writingOnly || c.step == 1 || c.step == 2,
          focusMode: c.focusMode,
          headerKey: _headerKey,
          header: _header(context, style),
          scrollController: _outerScroll,
          error: c.error,
          artwork: ReflectionDawn(
            practice: c.step == 2,
            palette: ReflectionVisual.dawnFor(style),
          ),
          actions: _actions(style),
          bodyBuilder: (context, focus, progress) => widget.writingOnly
              ? _writing(style, focus: focus, progress: progress)
              : PageView(
                  controller: _pages,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _KeepPageAlive(child: _choices(style, practice: false)),
                    _KeepPageAlive(
                      child: _writing(style, focus: focus, progress: progress),
                    ),
                    _KeepPageAlive(child: _practice(style, progress: progress)),
                  ],
                ),
          onTransition: (transition, progress) {
            final changed =
                _imePhase != transition.phase.index ||
                _imeInset != transition.inset;
            _imePhase = transition.phase.index;
            _imeInset = transition.inset;
            _focusProgress = progress;
            if (changed) _traceGesture(7);
          },
          wrapScroll: (scroll) => RawGestureDetector(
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
                            details.globalPosition.dx - recognizer.startX;
                        _swipeBlocked = _blocked;
                      }
                      ..onUpdate = (details) {
                        if (_swipePointer == null) return;
                        _swipeDistance += details.primaryDelta ?? 0;
                        _swipeBlocked = _swipeBlocked || _blocked;
                        _traceGesture(2, owner: 1);
                        if (!_swipeBlocked && _pages.hasClients) {
                          final width = _pages.position.viewportDimension;
                          final offset = (c.step * width - _swipeDistance)
                              .clamp(0.0, 2 * width);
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
                        final next = c.step + (_swipeDistance < 0 ? 1 : -1);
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
              child: scroll,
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
