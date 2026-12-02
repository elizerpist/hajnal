import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/dictation/application/dictation_coordinator.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';

class DictationControls extends StatelessWidget {
  const DictationControls({
    super.key,
    required this.coordinator,
    required this.onStart,
    required this.onStop,
    this.enabled = true,
  });
  final DictationCoordinator coordinator;
  final Future<void> Function() onStart, onStop;
  final bool enabled;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: coordinator,
    builder: (context, _) {
      final style = HajnalStyle.of(context);
      final phase = coordinator.phase;
      final busy =
          phase == DictationPhase.starting ||
          phase == DictationPhase.recording ||
          phase == DictationPhase.transcribing;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (busy)
            Text(switch (phase) {
              DictationPhase.starting => 'Diktálás indítása…',
              DictationPhase.recording => 'Diktálás folyamatban',
              DictationPhase.transcribing => 'Átírás folyamatban…',
              _ => '',
            }, style: style.text(TextRole.helper)),
          if (coordinator.error case final error?)
            Text(error, style: style.text(TextRole.helper)),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (!busy)
                OutlinedButton.icon(
                  onPressed: enabled ? () => unawaited(onStart()) : null,
                  icon: const Icon(Icons.mic_none),
                  label: const Text('Diktálás'),
                ),
              if (phase == DictationPhase.recording)
                FilledButton.icon(
                  onPressed: () => unawaited(onStop()),
                  icon: const Icon(Icons.stop),
                  label: const Text('Leállítás'),
                ),
              if (busy)
                TextButton(
                  onPressed: () => unawaited(coordinator.cancel()),
                  child: const Text('Mégse'),
                ),
            ],
          ),
        ],
      );
    },
  );
}
