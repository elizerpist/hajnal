import 'package:flutter/material.dart';

import '../../../core/dictation/application/dictation_coordinator.dart';
import '../../../core/dictation/application/dictation_ports.dart';
import '../../../core/dictation/domain/dictation_engine.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';

class DictationPage extends StatelessWidget {
  const DictationPage({super.key, required this.coordinator});
  final DictationCoordinator coordinator;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return Scaffold(
      backgroundColor: style.color('background'),
      appBar: AppBar(
        backgroundColor: style.color('background'),
        title: Text('Diktálás', style: style.text(TextRole.title1)),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: coordinator,
        builder: (context, _) => ListView(
          padding: EdgeInsets.all(style.spacing('margin')),
          children: [
            for (final engine in DictationEngine.values) ...[
              _EngineCard(
                engine: engine,
                selected: coordinator.selected == engine,
                availability:
                    coordinator.availability[engine] ??
                    DictationAvailability.unknown,
                onSelect: () => coordinator.select(engine),
              ),
              SizedBox(height: style.spacing('cardGap')),
            ],
            if (coordinator.error case final error?)
              Text(error, style: style.text(TextRole.helper)),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, color: style.color('primary')),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Feldolgozás a készüléken',
                    style: style.text(TextRole.body),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EngineCard extends StatelessWidget {
  const _EngineCard({
    required this.engine,
    required this.selected,
    required this.availability,
    required this.onSelect,
  });
  final DictationEngine engine;
  final bool selected;
  final DictationAvailability availability;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final enabled = availability == DictationAvailability.available;
    final (label, subtitle, icon) = switch (engine) {
      DictationEngine.system => (
        'Rendszer diktálása',
        'A készülék felismerője',
        Icons.phone_android,
      ),
      DictationEngine.whisperBase => (
        'Whisper Base',
        'Kisebb modell',
        Icons.graphic_eq,
      ),
      DictationEngine.whisperSmall => (
        'Whisper Small',
        'Nagyobb Whisper modell',
        Icons.graphic_eq,
      ),
      DictationEngine.parakeetV3 => (
        'Parakeet v3',
        'Többnyelvű modell',
        Icons.flutter_dash,
      ),
    };
    final description = enabled
        ? subtitle
        : availability == DictationAvailability.unknown
        ? 'Az offline elérhetőség nem ellenőrizhető'
        : engine == DictationEngine.system
        ? 'A magyar offline modell nem érhető el'
        : 'A modell vagy a futtató nem érhető el';
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onSelect : null,
          borderRadius: style
              .card(CardRole.small)
              .borderRadius
              ?.resolve(Directionality.of(context)),
          child: Container(
            constraints: BoxConstraints(minHeight: style.spacing('touch')),
            padding: const EdgeInsets.all(16),
            decoration: style
                .card(CardRole.small)
                .copyWith(
                  color: selected
                      ? style.color('accent').withValues(alpha: .18)
                      : null,
                ),
            child: Opacity(
              opacity: enabled ? 1 : .6,
              child: Row(
                children: [
                  Icon(icon, color: style.color('primary')),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: style.text(TextRole.cardTitle)),
                        Text(
                          description,
                          style: style.text(TextRole.cardSubtitle),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: style.color('primary'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
