import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/artwork/survival_artwork.dart';
import '../../../core/editor/application/writing_focus_preferences.dart';
import '../../../core/editor/domain/editor_document.dart';
import '../../../core/editor/presentation/full_page_writing_shell.dart';
import '../../../core/editor/presentation/hajnal_editor.dart';
import '../../../core/editor/presentation/writing_editor_pane.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/reflection_visual.dart';
import '../../../core/voice/presentation/voice_memos.dart';
import '../../../core/voice/presentation/voice_recording_control.dart';
import '../application/panic_controller.dart';
import '../application/panic_store.dart';
import '../application/survival_controller.dart';
import '../../sponsor/application/contact_actions.dart';
import 'panic_dialogs.dart';
import 'survival_breathing_circle.dart';

class SurvivalV2Page extends StatefulWidget {
  const SurvivalV2Page({
    super.key,
    required this.controller,
    required this.panic,
    this.focusPreferences,
  });
  final SurvivalController controller;
  final PanicController panic;
  final WritingFocusPreferences? focusPreferences;
  @override
  State<SurvivalV2Page> createState() => _SurvivalV2PageState();
}

class _SurvivalV2PageState extends State<SurvivalV2Page>
    with WidgetsBindingObserver {
  final _headerKey = GlobalKey();
  final _scroll = ScrollController();
  final _titleFocus = FocusNode();
  final _seekKey = GlobalKey();
  late final _preferences =
      widget.focusPreferences ?? WritingFocusPreferences();
  HajnalEditorController? _editor;
  TextEditingController? _title;
  bool _allowPop = false, _closing = false;
  final _drag = ValueNotifier<double>(0);
  bool _dragging = false, _swiping = false;
  int _slideDirection = 1;
  SurvivalController get flow => widget.controller;
  Object get _preferenceKey => ('panic', flow.session!.startedAt);
  WritingFocusMode get _mode => _preferences.read(_preferenceKey);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _titleFocus.addListener(_titleBlur);
    unawaited(flow.open());
  }

  void _titleBlur() {
    if (!_titleFocus.hasFocus) unawaited(flow.flush());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(flow.flush());
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(flow.interruptVoice());
    }
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    final wasRecording =
        flow.voice?.recording == true || flow.voice?.busy == true;
    await flow.interruptVoice();
    if ((wasRecording && flow.voice?.error != null) ||
        !await flow.flush() ||
        !mounted) {
      _closing = false;
      return;
    }
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.pop(context);
  }

  void _cycle() => setState(() {
    _preferences.write(
      _preferenceKey,
      WritingFocusMode.values[(_mode.index + 1) % 3],
    );
  });
  void _unfocus() {
    _editor?.focusNode.unfocus();
    _titleFocus.unfocus();
  }

  Future<void> _navigate(int step) async {
    if (flow.navigationBlocked || _swiping) return;
    _slideDirection =
        SurvivalV2Station.fromStorage(step).position >= flow.station.position
        ? 1
        : -1;
    _unfocus();
    await flow.navigateTo(step);
  }

  Future<void> _back() async {
    if (_swiping) return;
    if (flow.editingNote || flow.station.previous == null) {
      await _close();
    } else {
      await _navigate(flow.station.previous!.storageId);
    }
  }

  Future<void> _swipe(int direction) async {
    if (flow.editingNote || flow.navigationBlocked || _swiping) {
      _drag.value = 0;
      return;
    }
    setState(() => _swiping = true);
    try {
      _slideDirection = direction;
      _unfocus();
      if (direction > 0 &&
          flow.station == SurvivalV2Station.writing &&
          flow.requiresWritingChoice) {
        final choice = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hogyan lépsz tovább?'),
            content: const Text('A Kihagyom a piszkozatodat is megőrzi.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Még írok'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'skip'),
                child: const Text('Kihagyom'),
              ),
              FilledButton(
                onPressed: !flow.hasNoteContent
                    ? null
                    : () => Navigator.pop(context, 'save'),
                child: const Text('Mentés és tovább'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (choice == 'save') await _save();
        if (choice == 'skip') await _skip();
        return;
      }
      await flow.moveV2(direction);
    } finally {
      if (mounted) {
        setState(() => _swiping = false);
        _drag.value = 0;
      }
    }
  }

  Widget _swipeSurface(Widget child) => flow.editingNote
      ? child
      : GestureDetector(
          key: const Key('survival-v2-swipe-surface'),
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: (_) {
            _dragging = !flow.navigationBlocked && !_swiping;
            if (_dragging) _drag.value = 0;
          },
          onHorizontalDragUpdate: (details) {
            if (_dragging) _drag.value += details.primaryDelta ?? 0;
          },
          onHorizontalDragCancel: () {
            _dragging = false;
            if (!_swiping) _drag.value = 0;
          },
          onHorizontalDragEnd: (details) {
            if (!_dragging) return;
            _dragging = false;
            final speed = details.primaryVelocity ?? 0;
            if (_drag.value.abs() >= 48 || speed.abs() >= 350) {
              unawaited(
                _swipe((_drag.value == 0 ? speed : _drag.value) < 0 ? 1 : -1),
              );
            } else {
              _drag.value = 0;
            }
          },
          child: Stack(
            children: [
              ValueListenableBuilder<double>(
                valueListenable: _drag,
                child: child,
                builder: (context, drag, child) => AnimatedSlide(
                  key: const Key('survival-v2-swipe-feedback'),
                  duration: _dragging || MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  offset: Offset(
                    MediaQuery.disableAnimationsOf(context)
                        ? 0
                        : (drag * .3 / MediaQuery.sizeOf(context).width).clamp(
                            -.2,
                            .2,
                          ),
                    0,
                  ),
                  child: child,
                ),
              ),
              if (_swiping)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(
                    value: 1,
                    semanticsLabel: 'Lapozás folyamatban',
                    key: Key('survival-v2-swipe-pending'),
                  ),
                ),
            ],
          ),
        );

  Widget _slide(Widget child, SurvivalV2Station station) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220),
    // One editor controller owns a GlobalKey: rapid return must never retain
    // its outgoing pane alongside the current pane.
    layoutBuilder: (current, previous) => current ?? const SizedBox.shrink(),
    transitionBuilder: (child, animation) => SlideTransition(
      position: Tween<Offset>(
        begin: Offset(_slideDirection.toDouble(), 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
    child: KeyedSubtree(key: ValueKey(station), child: child),
  );

  Future<void> _skip() async {
    _slideDirection = 1;
    _unfocus();
    await flow.skipWrite();
  }

  Future<void> _save() async {
    _slideDirection = 1;
    _editor?.setReadOnly(true);
    final saved = flow.editingNote
        ? await flow.saveNote()
        : await flow.saveAndNext();
    if (!mounted) return;
    _editor?.setReadOnly(false);
    if (saved) {
      _unfocus();
      if (flow.editingNote) await _close();
    }
  }

  Future<void> _restart() async {
    _unfocus();
    await flow.restart();
    if (!mounted || flow.error != null) return;
    final previous = _editor;
    _editor = null;
    _title?.clear();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => previous?.dispose());
  }

  Future<void> _assess(Reassessment answer) async {
    _slideDirection = 1;
    if (!await flow.answerV2(answer) || !mounted) return;
    if (answer == Reassessment.relieved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adtál magadnak egy kis időt.')),
      );
      await _close();
    }
  }

  Future<void> _callSponsor() async {
    final result = await widget.panic.contactSponsor(sms: false);
    if (!mounted || result == ContactActionResult.opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('A tárcsázó nem nyitható meg.')),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _titleFocus.removeListener(_titleBlur);
    unawaited(flow.flush());
    unawaited(flow.interruptVoice());
    _editor?.dispose();
    _title?.dispose();
    _titleFocus.dispose();
    _scroll.dispose();
    _drag.dispose();
    flow.dispose();
    super.dispose();
  }

  Widget _header(HajnalStyle style) => Padding(
    key: _headerKey,
    padding: const EdgeInsets.fromLTRB(12, 4, 18, 0),
    child: Column(
      children: [
        Row(
          children: [
            BackButton(
              color: style.color('accent'),
              onPressed: () => unawaited(_back()),
            ),
            Expanded(
              flex: 3,
              child: flow.editingNote
                  ? Text(
                      'Pánikjegyzet',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style.text(TextRole.cardTitle),
                    )
                  : Semantics(
                      label: 'Túlélőcsomag 2',
                      excludeSemantics: true,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Túlélőcsomag',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: style.text(TextRole.cardTitle),
                            ),
                          ),
                          Text(' 2', style: style.text(TextRole.cardTitle)),
                        ],
                      ),
                    ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: ValueListenableBuilder<Duration>(
                valueListenable: flow.remainingListenable,
                builder: (_, left, _) => Text(
                  '${(left.inSeconds ~/ 60).toString().padLeft(2, '0')}:${(left.inSeconds % 60).toString().padLeft(2, '0')}',
                  key: const Key('survival-v2-clock'),
                  style: style.text(TextRole.helper),
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Segítséget kérek',
              icon: const Icon(Icons.support_outlined),
              onSelected: (value) {
                if (value == 'help') {
                  unawaited(showPanicHelp(context, widget.panic));
                }
                if (value == 'restart') {
                  unawaited(_restart());
                }
                if (value == 'exit') {
                  unawaited(_close());
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'help',
                  child: Text('Segítséget kérek'),
                ),
                if (!flow.editingNote)
                  PopupMenuItem(
                    value: 'restart',
                    enabled: !flow.navigationBlocked,
                    child: const Text('Újrakezdem'),
                  ),
                const PopupMenuItem(
                  value: 'exit',
                  child: Text('Vissza a Pánik módba'),
                ),
              ],
            ),
            WritingFocusModeButton(mode: _mode, onPressed: _cycle),
          ],
        ),
        if (!flow.editingNote)
          Row(
            key: const Key('survival-v2-station-swipe'),
            children: List.generate(
              SurvivalV2Station.ordered.length,
              (i) => Expanded(
                child: Semantics(
                  label: '${i + 1} / ${SurvivalV2Station.ordered.length}',
                  selected: flow.station.position == i,
                  child: SizedBox(
                    height: 48,
                    child: Center(
                      child: Container(
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: style
                              .color('accent')
                              .withValues(
                                alpha: flow.station.position == i
                                    ? 1
                                    : i < flow.station.position
                                    ? .5
                                    : .16,
                              ),
                          borderRadius: ReflectionVisual.progressRadius,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
  Widget _stage(HajnalStyle style) {
    final station = flow.station;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${(station.position + 1).toString().padLeft(2, '0')} / ${station.label}',
            style: style
                .text(TextRole.helper)
                .copyWith(color: style.color('accent')),
          ),
          const SizedBox(height: 12),
          Text(station.title, style: style.text(TextRole.title1)),
          const SizedBox(height: 12),
          if (station == SurvivalV2Station.stop)
            Text(
              'Most nem kell döntened. Ha jólesik, figyeld pár lélegzetig, ahogy be- és kiáramlik a levegő.',
              style: style.text(TextRole.body),
            ),
          if (station == SurvivalV2Station.smallStep) ...[
            Text(
              'Egy is elég. Tedd azt, ami most segít.',
              style: style.text(TextRole.body),
            ),
            const SizedBox(height: 20),
            _suggestion(
              style,
              Icons.water_drop_outlined,
              'Igyál pár korty vizet',
              'Nem kell sietned.',
            ),
            const SizedBox(height: 8),
            _suggestion(
              style,
              Icons.door_front_door_outlined,
              'Menj át egy nyugodtabb helyre',
              'Ha megteheted, távolodj el a helyzettől.',
            ),
            ListenableBuilder(
              listenable: widget.panic,
              builder: (context, _) => widget.panic.motivation.trim().isEmpty
                  ? const SizedBox.shrink()
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => showMotivation(context, widget.panic),
                        child: const Text('Miért kezdtem el?'),
                      ),
                    ),
            ),
          ],
          if (station == SurvivalV2Station.breathe) ...[
            Text(
              'Próbálj néhány lassú, kényelmes lélegzetet venni.',
              style: style.text(TextRole.body),
            ),
            const SizedBox(height: 32),
            SurvivalBreathingCircle(
              paused: flow.session!.breathingPaused,
              onToggle: flow.toggleBreathing,
            ),
          ],
          if (station == SurvivalV2Station.feeling)
            Text(
              'Mi igaz rád ebben a pillanatban?',
              style: style.text(TextRole.body),
            ),
          if (station == SurvivalV2Station.connect) ...[
            Text(
              'Ha szeretnéd, keress meg valakit, akiben megbízol.',
              style: style.text(TextRole.body),
            ),
            const SizedBox(height: 24),
            ListenableBuilder(
              listenable: widget.panic,
              builder: (context, _) {
                final contact = widget.panic.sponsor;
                if (!widget.panic.sponsorEnabled ||
                    contact == null ||
                    contact.name.trim().isEmpty ||
                    contact.phone.trim().isEmpty) {
                  return const SizedBox.shrink();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      contact.name.trim(),
                      style: style.text(TextRole.cardTitle),
                    ),
                    Text(contact.phone, style: style.text(TextRole.helper)),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      key: const Key('survival-v2-contact-call'),
                      onPressed: () => unawaited(_callSponsor()),
                      icon: const Icon(Icons.phone_outlined),
                      label: Text('${contact.name.trim()} hívása'),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _suggestion(
    HajnalStyle style,
    IconData icon,
    String title,
    String subtitle,
  ) => DecoratedBox(
    decoration: style.card(CardRole.small),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(icon, color: style.color('accent')),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: style.text(TextRole.cardTitle)),
                Text(subtitle, style: style.text(TextRole.helper)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  Widget _button(
    String label,
    VoidCallback action, {
    bool secondary = false,
    bool disabled = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: secondary
        ? OutlinedButton(
            onPressed: disabled ? null : action,
            child: Text(label, textAlign: TextAlign.center),
          )
        : FilledButton(
            onPressed: disabled ? null : action,
            child: Text(label, textAlign: TextAlign.center),
          ),
  );
  Widget _actions() {
    final station = flow.station;
    final writing = station == SurvivalV2Station.writing;
    final blocked = flow.navigationBlocked || _swiping;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (flow.complete)
            _button(
              'Vissza a Pánik módba',
              () => unawaited(_close()),
              secondary: true,
            )
          else if (writing) ...[
            WritingPrimaryAction(
              label: flow.editingRecovery
                  ? 'Piszkozat bezárása'
                  : flow.editingNote
                  ? 'Mentés'
                  : 'Mentés és tovább',
              onPressed: blocked || !flow.hasNoteContent
                  ? null
                  : () => unawaited(_save()),
            ),
            if (!flow.editingNote)
              TextButton(
                onPressed: blocked ? null : () => unawaited(_skip()),
                child: const Text('Kihagyom'),
              ),
          ] else if (station == SurvivalV2Station.feeling) ...[
            _button(
              'Könnyebb lett',
              () => unawaited(_assess(Reassessment.relieved)),
              secondary: true,
              disabled: blocked,
            ),
            _button(
              'Még nehéz',
              () => unawaited(_assess(Reassessment.stillHard)),
              secondary: true,
              disabled: blocked,
            ),
          ] else if (station == SurvivalV2Station.connect) ...[
            _button(
              'Most még nem szeretnék beszélni',
              () => unawaited(_close()),
              secondary: true,
              disabled: blocked,
            ),
            TextButton(
              onPressed: blocked ? null : () => unawaited(_back()),
              child: const Text('Vissza az értékeléshez'),
            ),
          ] else
            _button(
              'Tovább',
              () => unawaited(_navigate(station.next!.storageId)),
              disabled: blocked,
            ),
          if (!writing)
            TextButton(
              onPressed: () => showPanicHelp(context, widget.panic),
              child: const Text('Segítséget kérek'),
            ),
          if (flow.error case PanicDraftConflict conflict) ...[
            Text(conflict.message, textAlign: TextAlign.center),
            TextButton(
              onPressed: () => unawaited(_close()),
              child: const Text('Vissza a piszkozatokhoz'),
            ),
          ] else if (flow.error != null)
            TextButton(
              onPressed: writing ? () => unawaited(_save()) : flow.retrySave,
              child: Text(
                writing
                    ? 'Mentés újrapróbálása'
                    : 'Piszkozat mentésének újrapróbálása',
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      flow,
      _titleFocus,
      if (flow.voice != null) flow.voice!,
    ]),
    builder: (context, _) {
      if (flow.loading || flow.session == null) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: flow.error == null
                ? const CircularProgressIndicator()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('A munkamenet nem tölthető be.'),
                      TextButton(
                        onPressed: flow.open,
                        child: const Text('Újrapróbálás'),
                      ),
                    ],
                  ),
          ),
        );
      }
      _title ??= TextEditingController(text: flow.session!.title);
      _editor ??= HajnalEditorController(
        EditorDocument.open(flow.session!.noteDocument, flow.session!.note),
      );
      _editor!.onBlur = () => unawaited(flow.flush());
      final style = HajnalStyle.of(context);
      final station = flow.station;
      final writing = station == SurvivalV2Station.writing;
      return PopScope(
        canPop: _allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_back());
        },
        child: FullPageWritingShell(
          editor: _editor!,
          railEnabled: !_titleFocus.hasFocus,
          writingActive: writing,
          focusMode: _mode,
          headerKey: _headerKey,
          header: _header(style),
          scrollController: _scroll,
          wrapScroll: _swipeSurface,
          error: flow.error is PanicDraftConflict ? null : flow.error,
          actions: _actions(),
          backdrop: writing ? null : SurvivalArtwork(stage: station.artworkId),
          artwork: writing ? const SurvivalWritingArtwork() : null,
          bodyBuilder: (context, focus, progress) => _slide(
            !writing
                ? _stage(style)
                : WritingEditorPane(
                    protectHorizontalInput: true,
                    editor: _editor!,
                    title: _title!,
                    titleFocus: _titleFocus,
                    focusMode: _mode,
                    progress: progress,
                    saving: flow.saving,
                    titleHint: 'Írd ki, ami benned van',
                    onTitleChanged: flow.setTitle,
                    onChanged: (v) =>
                        flow.setNote(v.plainText, document: v.json),
                    focusAction: PopupMenuButton<String>(
                      tooltip: 'Írás műveletei',
                      icon: const Icon(Icons.more_horiz),
                      onSelected: (value) {
                        if (value == 'help') {
                          unawaited(showPanicHelp(context, widget.panic));
                        } else {
                          _unfocus();
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'done',
                          child: Text('Gépelés bezárása'),
                        ),
                        PopupMenuItem(
                          value: 'help',
                          child: Text('Segítséget kérek'),
                        ),
                      ],
                    ),
                    onClose: () => unawaited(_close()),
                    prompts: const [
                      'Mi az, amit most érzel?',
                      'Mire lenne most szükséged?',
                      'Mi segítene a következő néhány percben?',
                    ],
                    voiceActive:
                        flow.voice?.recording == true ||
                        flow.voice?.busy == true,
                    voiceButton: flow.voice == null
                        ? null
                        : VoiceMemoFloatingControl(
                            voice: flow.voice!,
                            saving: flow.saving,
                            start: flow.startVoice,
                            stop: flow.stopVoice,
                          ),
                    memos: flow.voice == null || flow.voiceOwner == null
                        ? null
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: VoiceMemosPanel(
                              voice: flow.voice!,
                              owner: flow.voiceOwner!,
                              saving: flow.saving,
                              compact: true,
                              seekTrackKey: _seekKey,
                              start: flow.startVoice,
                              stop: flow.stopVoice,
                              play: flow.playVoice,
                              remove: flow.deleteVoice,
                              rename: flow.renameVoice,
                              recover: flow.recoverVoice,
                            ),
                          ),
                  ),
            station,
          ),
        ),
      );
    },
  );
}
