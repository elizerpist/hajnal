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
import 'panic_dialogs.dart';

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
    _unfocus();
    await flow.navigateTo(step);
  }

  Future<void> _save() async {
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

  Future<void> _assess(int choice) async {
    if (flow.navigationBlocked) return;
    if (choice == 0) {
      flow.markRelieved();
      if (!await flow.flush() || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adtál magadnak egy kis időt.')),
      );
      await _close();
    } else if (choice == 1) {
      flow.markStillHard();
    } else {
      flow.markStronger();
      await showPanicHelp(context, widget.panic);
    }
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
              onPressed: () => flow.session!.step > 0 && !flow.editingNote
                  ? unawaited(_navigate(flow.session!.step - 1))
                  : unawaited(_close()),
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
            children: List.generate(
              4,
              (i) => Expanded(
                child: Semantics(
                  label: '${i + 1} / 4',
                  selected: flow.session!.step == i,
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
                                alpha: flow.session!.step == i
                                    ? 1
                                    : i < flow.session!.step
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
    final step = flow.session!.step;
    final titles = [
      'Állj meg egy pillanatra.',
      'Tegyél egy apró lépést.',
      '',
      'Hogy vagy most?',
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            const [
              '01 / MEGÁLLÁS',
              '02 / APRÓ LÉPÉS',
              '03 / ÍRÁS',
              '04 / VISSZANÉZÉS',
            ][step],
            style: style
                .text(TextRole.helper)
                .copyWith(color: style.color('accent')),
          ),
          const SizedBox(height: 12),
          Text(titles[step], style: style.text(TextRole.title1)),
          const SizedBox(height: 12),
          if (step == 0)
            Text(
              'Most nem kell döntened. Ha jólesik, figyeld pár lélegzetig, ahogy be- és kiáramlik a levegő.',
              style: style.text(TextRole.body),
            ),
          if (step == 1) ...[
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
          if (step == 3)
            Text(
              flow.complete
                  ? 'Adtál magadnak egy kis időt.'
                  : flow.stillHard
                  ? 'Maradj itt egy kicsit. Amikor szeretnéd, értékeld újra.'
                  : flow.stronger
                  ? 'Nem kell ezt egyedül megoldanod. Kérhetsz támogatást.'
                  : 'Mi igaz rád ebben a pillanatban?',
              style: style.text(TextRole.body),
            ),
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
    final step = flow.session!.step;
    final blocked = flow.navigationBlocked;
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
          else if (step < 2)
            _button(
              'Tovább',
              () => unawaited(_navigate(step + 1)),
              disabled: blocked,
            )
          else if (step == 2) ...[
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
                onPressed: blocked
                    ? null
                    : () {
                        _unfocus();
                        unawaited(flow.skipWrite());
                      },
                child: const Text('Kihagyom'),
              ),
          ] else if (flow.stillHard)
            _button(
              'Értékelem újra',
              flow.waitAgain,
              secondary: true,
              disabled: blocked,
            )
          else ...[
            _button(
              'Könnyebb lett',
              () => unawaited(_assess(0)),
              secondary: true,
              disabled: blocked,
            ),
            _button(
              'Még nehéz',
              () => unawaited(_assess(1)),
              secondary: true,
              disabled: blocked,
            ),
            _button(
              'Erősebb lett',
              () => unawaited(_assess(2)),
              secondary: true,
              disabled: blocked,
            ),
          ],
          if (step != 2)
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
              onPressed: step == 2 ? () => unawaited(_save()) : flow.retrySave,
              child: Text(
                step == 2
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
      final writing = flow.session!.step == 2;
      return PopScope(
        canPop: _allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_close());
        },
        child: FullPageWritingShell(
          editor: _editor!,
          railEnabled: !_titleFocus.hasFocus,
          writingActive: writing,
          focusMode: _mode,
          headerKey: _headerKey,
          header: _header(style),
          scrollController: _scroll,
          error: flow.error is PanicDraftConflict ? null : flow.error,
          actions: _actions(),
          backdrop: writing ? null : SurvivalArtwork(stage: flow.session!.step),
          artwork: writing ? const SurvivalWritingArtwork() : null,
          bodyBuilder: (context, focus, progress) => !writing
              ? _stage(style)
              : WritingEditorPane(
                  editor: _editor!,
                  title: _title!,
                  titleFocus: _titleFocus,
                  focusMode: _mode,
                  progress: progress,
                  saving: flow.saving,
                  titleHint: 'Írd ki, ami benned van',
                  onTitleChanged: flow.setTitle,
                  onChanged: (v) => flow.setNote(v.plainText, document: v.json),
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
                      flow.voice?.recording == true || flow.voice?.busy == true,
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
        ),
      );
    },
  );
}
