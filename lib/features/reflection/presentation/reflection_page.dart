import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/artwork/artwork_catalog.dart';
import '../../../core/editor/domain/editor_document.dart';
import '../../../core/editor/presentation/hajnal_editor.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/reflection_visual.dart';
import '../application/reflection_controller.dart';
import '../../dictation/presentation/dictation_controls.dart';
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
        unawaited(widget.controller.dictation?.cancel());
      }
    }
  }

  bool _allowPop = false;
  bool _closing = false;
  HajnalEditorController? text;
  HajnalEditorController? note;

  Future<void> _close(ReflectionController controller) async {
    if (_closing) return;
    _closing = true;
    final wasRecording =
        controller.voice?.recording == true || controller.voice?.busy == true;
    await controller.dictation?.cancel();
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
    await controller.dictation?.cancel();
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
    unawaited(widget.controller.dictation?.cancel());
    text?.dispose();
    note?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.controller,
      if (widget.controller.voice != null) widget.controller.voice!,
      if (widget.controller.dictation != null) widget.controller.dictation!,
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
      final labels = [
        'Nagyon nehéz',
        'Nehéz',
        'Vegyes',
        'Rendben volt',
        'Jó volt',
      ];
      final icons = [
        Icons.sentiment_very_dissatisfied,
        Icons.sentiment_dissatisfied,
        Icons.sentiment_neutral,
        Icons.sentiment_satisfied,
        Icons.sentiment_very_satisfied,
      ];
      const prompts = {
        'best': ('Ami segített', 'Mi volt ma a legjobb?'),
        'hardest': ('Ami nehéz volt', 'Mi volt ma a legnehezebb?'),
        'keep': (
          'Amit megőrzök',
          'Van valami, amit szeretnél megőrizni ebből a napból?',
        ),
      };
      const observations = {
        'remembered': 'Eszembe jutott.',
        'attempted': 'Megpróbáltam alkalmazni.',
        'no_opportunity': 'Ma nem volt rá alkalom.',
      };
      final count = entry.snapshot == null ? 2 : 3;
      return PopScope(
        canPop: _allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_close(c));
        },
        child: Scaffold(
          backgroundColor: style.color('background'),
          resizeToAvoidBottomInset: false,
          body: HajnalEditorHost(
            controller: c.step == 2 ? note! : text!,
            child: SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: SizedBox(
                    height: math.max(
                      constraints.maxHeight,
                      700 * MediaQuery.textScalerOf(context).scale(1) - 300,
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              margin: const EdgeInsets.only(left: 18, top: 7),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: style.color('surface'),
                                border: Border.all(
                                  color: style.color('border'),
                                ),
                              ),
                              child: BackButton(
                                color: style.color('accent'),
                                onPressed: () => unawaited(_close(c)),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    'Napi reflexió',
                                    style: style.text(TextRole.helper),
                                  ),
                                  Text(
                                    '${c.step + 1} / $count',
                                    style: style.text(TextRole.helper),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 78,
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 18,
                                    color: style.color('accent'),
                                  ),
                                  Text(
                                    DateUtils.isSameDay(
                                          entry.date,
                                          DateTime.now(),
                                        )
                                        ? 'A mai nap'
                                        : MaterialLocalizations.of(
                                            context,
                                          ).formatCompactDate(entry.date),
                                    textAlign: TextAlign.center,
                                    style: style.text(TextRole.helper),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: List.generate(
                            count,
                            (i) => Expanded(
                              child: Container(
                                height: 5,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: style
                                      .color('accent')
                                      .withValues(alpha: i <= c.step ? 1 : .2),
                                  borderRadius: ReflectionVisual.progressRadius,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ShaderMask(
                                shaderCallback: (bounds) => ReflectionVisual
                                    .artworkFade
                                    .createShader(bounds),
                                blendMode: BlendMode.dstIn,
                                child: Opacity(
                                  opacity: .66,
                                  child: Image.asset(
                                    reflectionArtworks[c.step],
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  32,
                                  24,
                                  18,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 310,
                                        ),
                                        child: Text(
                                          c.step == 0
                                              ? 'Hogyan érezted magad ma?'
                                              : c.step == 1
                                              ? 'Mi maradt meg benned ma?'
                                              : 'Amit gyakorlok',
                                          textAlign: TextAlign.center,
                                          style: style.text(TextRole.title1),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    if (c.step != 2)
                                      Text(
                                        c.step == 0
                                            ? 'Válaszd azt, ami most a leginkább igaz rád.'
                                            : 'Írj annyit, amennyi most jól esik.',
                                        textAlign: TextAlign.center,
                                        style: style.text(TextRole.title2),
                                      ),
                                    const SizedBox(height: 22),
                                    if (c.step == 0)
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: List.generate(
                                          5,
                                          (i) => Semantics(
                                            selected: entry.mood == i + 1,
                                            button: true,
                                            label: labels[i],
                                            child: InkWell(
                                              onTap: () => c.update(
                                                c.entry!.copyWith(
                                                  mood: i + 1,
                                                  clearMood:
                                                      c.entry!.mood == i + 1,
                                                ),
                                              ),
                                              child: Container(
                                                width: 64,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 10,
                                                      horizontal: 3,
                                                    ),
                                                decoration: style.card(
                                                  CardRole.small,
                                                  selected: entry.mood == i + 1,
                                                ),
                                                child: Column(
                                                  children: [
                                                    CircleAvatar(
                                                      radius: 18,
                                                      backgroundColor:
                                                          ReflectionVisual
                                                              .moodColors[i],
                                                      child: Icon(
                                                        icons[i],
                                                        size: 25,
                                                        color: style.color(
                                                          'surface',
                                                        ),
                                                      ),
                                                    ),
                                                    Text(
                                                      labels[i],
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: style.text(
                                                        TextRole.helper,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (c.step == 1) ...[
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        spacing: 6,
                                        children: prompts.entries
                                            .map(
                                              (p) => ChoiceChip(
                                                shape: const StadiumBorder(),
                                                label: Text(p.value.$1),
                                                selected: entry.prompt == p.key,
                                                onSelected: (_) => c.update(
                                                  c.entry!.copyWith(
                                                    prompt: p.key,
                                                  ),
                                                ),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        prompts[entry.prompt]?.$2 ??
                                            prompts['best']!.$2,
                                      ),
                                      Container(
                                        decoration: style.card(
                                          CardRole.content,
                                        ),
                                        child: AbsorbPointer(
                                          absorbing: c.saving,
                                          child: HajnalEditor(
                                            controller: text!,
                                            placeholder: 'Írj, ha szeretnél…',
                                            onChanged: (v) => c.update(
                                              c.entry!.copyWith(
                                                text: v.plainText,
                                                textDocument: v.json,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (c.dictation case final dictation?)
                                        DictationControls(
                                          coordinator: dictation,
                                          enabled:
                                              !c.saving &&
                                              c.voice?.busy != true &&
                                              c.voice?.recording != true,
                                          onStart: () =>
                                              dictation.start(entry.id),
                                          onStop: () async {
                                            final result = await dictation
                                                .stop();
                                            if (result == null) return;
                                            final inserted =
                                                mounted &&
                                                !_closing &&
                                                c.step == 1 &&
                                                c.entry?.id ==
                                                    result.reflectionId &&
                                                (text?.insertText(
                                                      result.text,
                                                    ) ??
                                                    false);
                                            dictation.recordInsertion(
                                              result,
                                              inserted: inserted,
                                            );
                                          },
                                        ),
                                      if (c.voice != null)
                                        VoiceMemosSection(
                                          controller: c,
                                          reflectionId: entry.id,
                                        ),
                                    ],
                                    if (c.step == 2) ...[
                                      Container(
                                        decoration: style.card(
                                          CardRole.content,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(18),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text('AKTÍV GYAKORLAT'),
                                              Text(
                                                entry.snapshot!.title ??
                                                    'A mai gyakorlatom',
                                                style: style.text(
                                                  TextRole.cardTitle,
                                                ),
                                              ),
                                              Text(entry.snapshot!.text),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Ma hogyan találkoztál ezzel?',
                                        style: style.text(TextRole.title2),
                                      ),
                                      for (final option in observations.entries)
                                        Container(
                                          margin: const EdgeInsets.only(top: 8),
                                          decoration: style.card(
                                            CardRole.small,
                                            selected:
                                                entry.observation == option.key,
                                          ),
                                          child: ListTile(
                                            leading: Icon(
                                              entry.observation == option.key
                                                  ? Icons.radio_button_checked
                                                  : Icons
                                                        .radio_button_unchecked,
                                            ),
                                            title: Text(option.value),
                                            onTap: () => c.update(
                                              c.entry!.copyWith(
                                                observation: option.key,
                                                clearObservation:
                                                    c.entry!.observation ==
                                                    option.key,
                                              ),
                                            ),
                                          ),
                                        ),
                                      const Text(
                                        'Szeretnél hozzáfűzni valamit?',
                                      ),
                                      Container(
                                        decoration: style.card(
                                          CardRole.content,
                                        ),
                                        child: HajnalEditor(
                                          controller: note!,
                                          placeholder: 'Írj, ha szeretnél…',
                                          onChanged: (v) => c.update(
                                            c.entry!.copyWith(
                                              note: v.plainText,
                                              noteDocument: v.json,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (c.error != null)
                                      const Text(
                                        'A mentés nem sikerült. Próbáld újra.',
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Opacity(
                                opacity:
                                    c.saving ||
                                        c.dictating ||
                                        c.voice?.recording == true ||
                                        c.voice?.busy == true
                                    ? .6
                                    : 1,
                                child: DecoratedBox(
                                  decoration: ReflectionVisual.primaryButton(
                                    style,
                                  ),
                                  child: FilledButton(
                                    style: style
                                        .button(ButtonRole.primary)
                                        .copyWith(
                                          backgroundColor:
                                              const WidgetStatePropertyAll(
                                                Colors.transparent,
                                              ),
                                        ),
                                    onPressed:
                                        c.saving ||
                                            c.dictating ||
                                            c.voice?.recording == true ||
                                            c.voice?.busy == true
                                        ? null
                                        : () async {
                                            if (c.step < count - 1) {
                                              c.move(1);
                                              return;
                                            }
                                            await _finish(c);
                                          },
                                    child: Text(
                                      c.step == 0
                                          ? 'Tovább'
                                          : c.step == 1 && count == 3
                                          ? 'Mentés és folytatás'
                                          : c.step == 2
                                          ? 'Befejezés'
                                          : 'Mentés',
                                    ),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed:
                                    c.saving ||
                                        c.dictating ||
                                        c.voice?.recording == true ||
                                        c.voice?.busy == true
                                    ? null
                                    : () async {
                                        if (c.step < count - 1) {
                                          c.move(1);
                                          return;
                                        }
                                        await _finish(c);
                                      },
                                child: Text(
                                  c.step == 1
                                      ? 'Most nem szeretnék írni'
                                      : 'Kihagyom',
                                ),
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
          ),
        ),
      );
    },
  );
}
