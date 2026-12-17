import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/material.dart';
import '../../../core/artwork/practice_artwork.dart';
import '../../../core/editor/presentation/starter_question_row.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../application/practice_controller.dart';
import '../application/practice_store.dart';

class _Prompt {
  const _Prompt(this.question, this.icon);
  final String question, icon;
}

const _prompts = [
  _Prompt(
    'Mit vettél észre magadon?',
    'assets/artwork/practice/practice_sprout.png',
  ),
  _Prompt(
    'Mi fontos neked ebben a helyzetben?',
    'assets/artwork/practice/prompts/compass.svg',
  ),
  _Prompt(
    'Milyen kérdést vinnél ma magaddal?',
    'assets/artwork/practice/prompts/question.svg',
  ),
  _Prompt(
    'Mit próbálnál ki legközelebb?',
    'assets/artwork/practice/prompts/footsteps.svg',
  ),
];

class PracticeEditor extends StatefulWidget {
  const PracticeEditor({
    super.key,
    required this.controller,
    required this.onBack,
    this.card,
  });
  final PracticeController controller;
  final PracticeCard? card;
  final VoidCallback onBack;
  @override
  State<PracticeEditor> createState() => _PracticeEditorState();
}

class _PracticeEditorState extends State<PracticeEditor> {
  late final TextEditingController text = TextEditingController(
    text: widget.card?.text ?? '',
  );
  late final TextEditingController title = TextEditingController(
    text: widget.card?.title ?? '',
  );
  final _textFocus = FocusNode();
  int? _promptIndex;

  @override
  void initState() {
    super.initState();
    text.addListener(_refresh);
    title.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    text.removeListener(_refresh);
    title.removeListener(_refresh);
    _textFocus.dispose();
    text.dispose();
    title.dispose();
    super.dispose();
  }

  bool get valid => widget.controller.canSave(text.text, title.text);

  Future<void> save(bool activate) async {
    if (!valid) return;
    final content = PracticeContent(
      text: text.text,
      title: title.text.trim(),
      promptKind: widget.card?.promptKind,
    );
    final success = widget.card == null
        ? await widget.controller.add(content, activate)
        : await widget.controller.saveChanges(widget.card!.id, content);
    if (success && mounted) widget.onBack();
  }

  Widget _promptArtwork(int index) => _prompts[index].icon.endsWith('.svg')
      ? SvgPicture.asset(_prompts[index].icon, width: 20, height: 20)
      : Image.asset(_prompts[index].icon, width: 20, height: 20);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 368,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.card == null ? 'Új kártya' : 'Kártya szerkesztése',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: widget.onBack,
                tooltip: 'Bezárás',
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          if (widget.card?.sourceName != null)
            Text(
              widget.card!.sourceName!,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('practice-title'),
            controller: title,
            enabled: !widget.controller.saving,
            textCapitalization: TextCapitalization.sentences,
            style: HajnalStyle.of(context).text(TextRole.title1),
            decoration: const InputDecoration(
              hintText: 'Adj címet a kártyának',
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _textFocus.requestFocus(),
          ),
          const SizedBox(height: 8),
          if (_promptIndex == null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _promptIndex = 0),
                child: const Text('Segíts elindulni'),
              ),
            )
          else
            StarterQuestionRow(
              text: _prompts[_promptIndex!].question,
              icon: _promptArtwork(_promptIndex!),
              onNext: () => setState(
                () => _promptIndex = (_promptIndex! + 1) % _prompts.length,
              ),
              onHide: () => setState(() => _promptIndex = null),
            ),
          const SizedBox(height: 8),
          Stack(
            children: [
              Positioned(
                right: 4,
                bottom: 0,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: .35,
                    child: Image.asset(
                      PracticeArtwork.forId(widget.card?.id ?? 2).image,
                      key: const Key('practice-editor-motif'),
                      width: 65,
                      height: 65,
                    ),
                  ),
                ),
              ),
              TextField(
                key: const Key('practice-text'),
                controller: text,
                focusNode: _textFocus,
                enabled: !widget.controller.saving,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: !valid || widget.controller.saving
                ? null
                : () => save(true),
            child: Text(widget.card == null ? 'Most ezt választom' : 'Mentés'),
          ),
          if (widget.card == null)
            TextButton(
              onPressed: !valid || widget.controller.saving
                  ? null
                  : () => save(false),
              child: const Text('Mentés későbbre'),
            ),
          if (widget.card != null)
            TextButton(onPressed: widget.onBack, child: const Text('Mégsem')),
          if (widget.controller.error != null)
            const Text('A mentés nem sikerült. Próbáld újra.'),
        ],
      ),
    ),
  );
}
