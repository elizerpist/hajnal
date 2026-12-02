import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/domain/style_roles.dart';
import '../../theme/hajnal_theme.dart';
import '../../voice/application/voice_diagnostics.dart';

class DiagnosticHost extends StatefulWidget {
  const DiagnosticHost({
    super.key,
    required this.diagnostics,
    required this.copySnapshot,
    required this.child,
    this.canAccess,
  });
  final VoiceDiagnostics diagnostics;
  final Future<void> Function(String) copySnapshot;
  final Widget child;
  final bool Function()? canAccess;

  @override
  State<DiagnosticHost> createState() => _DiagnosticHostState();
}

class _DiagnosticHostState extends State<DiagnosticHost> {
  bool _open = false, _copying = false, _copied = false, _copyFailed = false;
  DiagnosticCategory? _filter;

  Future<void> _copy() async {
    if (_copying || widget.canAccess?.call() == false) return;
    setState(() => _copying = true);
    try {
      await widget.copySnapshot(widget.diagnostics.copySnapshot());
      if (mounted) {
        setState(() {
          _copied = true;
          _copyFailed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _copied = false;
          _copyFailed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.diagnostics.enabled) return widget.child;
    final style = HajnalStyle.of(context);
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final bottom =
        math.max(keyboard, media.viewPadding.bottom) +
        (keyboard > 0 ? 56.0 : 0.0);
    final buttonBottom = bottom + (_open ? 16 : 80);
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_open)
          Positioned(
            left: 0,
            right: 0,
            bottom: bottom,
            child: Material(
              elevation: 8,
              color: style.color('surface'),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(
                  style.definitions.cards[CardRole.large]!.radius,
                ),
                topRight: Radius.circular(
                  style.definitions.cards[CardRole.large]!.radius,
                ),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: math.max(
                    160,
                    (media.size.height - bottom - media.padding.top) * .8,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: ListenableBuilder(
                    listenable: widget.diagnostics,
                    builder: (context, _) {
                      final entries = widget.diagnostics.snapshot;
                      final visible = _filter == null
                          ? entries
                          : entries
                                .where((entry) => entry.category == _filter)
                                .toList();
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Flexible(
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.monitor_heart_outlined,
                                        color: style.color('accent'),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Diagnosztika',
                                              style: style.text(
                                                TextRole.cardTitle,
                                              ),
                                            ),
                                            Text(
                                              widget.diagnostics.buildInfo,
                                              style: style.text(
                                                TextRole.helper,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Semantics(
                                        label: 'Bezárás',
                                        button: true,
                                        child: IconButton(
                                          onPressed: () =>
                                              setState(() => _open = false),
                                          icon: const Icon(Icons.close),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      for (final (label, category) in [
                                        ('Összes', null),
                                        ('Hangmemó', DiagnosticCategory.voice),
                                        (
                                          'Diktálás',
                                          DiagnosticCategory.dictation,
                                        ),
                                      ])
                                        ChoiceChip(
                                          label: Text(label),
                                          selected: _filter == category,
                                          onSelected: (_) => setState(
                                            () => _filter = category,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    width: double.infinity,
                                    decoration: style.card(CardRole.small),
                                    padding: const EdgeInsets.all(12),
                                    child: Text(
                                      visible.isEmpty
                                          ? 'Még nincs esemény.'
                                          : visible
                                                .map((e) => e.line)
                                                .join('\n'),
                                      style: style.diagnosticText(),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              const SizedBox(width: 64),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: entries.isEmpty || _copying
                                      ? null
                                      : _copy,
                                  style: style.button(ButtonRole.primary),
                                  icon: const Icon(Icons.copy),
                                  label: Text(
                                    _copied
                                        ? 'Napló másolva'
                                        : _copyFailed
                                        ? 'Másolás nem sikerült'
                                        : 'Napló másolása',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: 16,
          bottom: buttonBottom,
          child: Material(
            color: style.color('accent'),
            borderRadius: BorderRadius.circular(
              style.definitions.cards[CardRole.small]!.radius,
            ),
            child: Semantics(
              label: 'Diagnosztika',
              button: true,
              child: IconButton(
                constraints: BoxConstraints.tightFor(
                  width: math.max(48, style.spacing('touch')),
                  height: math.max(48, style.spacing('touch')),
                ),
                color: Theme.of(context).colorScheme.onPrimary,
                icon: const Icon(Icons.terminal),
                onPressed: widget.canAccess?.call() == false
                    ? null
                    : () => setState(() {
                        _open = !_open;
                        _copied = false;
                        _copyFailed = false;
                      }),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
