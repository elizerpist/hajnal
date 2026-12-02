import 'package:flutter/material.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/voice/application/voice_coordinator.dart';

Future<void> showVoiceDiagnostics(
  BuildContext context,
  VoiceCoordinator voice,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => _DiagnosticsSheet(voice: voice),
);

class _DiagnosticsSheet extends StatefulWidget {
  const _DiagnosticsSheet({required this.voice});
  final VoiceCoordinator voice;

  @override
  State<_DiagnosticsSheet> createState() => _DiagnosticsSheetState();
}

class _DiagnosticsSheetState extends State<_DiagnosticsSheet> {
  bool _copied = false;
  bool _copyFailed = false;

  @override
  Widget build(BuildContext context) {
    final voice = widget.voice;
    final style = HajnalStyle.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: ListenableBuilder(
          listenable: voice,
          builder: (context, _) {
            final entries = voice.diagnostics.snapshot;
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .78,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.monitor_heart_outlined,
                                color: style.color('accent'),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Hangdiagnosztika',
                                      style: style.text(TextRole.cardTitle),
                                    ),
                                    Text(
                                      voice.diagnostics.buildInfo,
                                      style: style.text(TextRole.helper),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.pop(context),
                                tooltip: 'Bezárás',
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Container(
                            decoration: style
                                .card(CardRole.small)
                                .copyWith(
                                  color: voice.error == null
                                      ? null
                                      : Theme.of(context)
                                            .colorScheme
                                            .errorContainer
                                            .withValues(alpha: .35),
                                ),
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                if (voice.error != null) ...[
                                  Icon(
                                    Icons.circle,
                                    size: 10,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    voice.error ??
                                        (voice.recording
                                            ? 'Felvétel folyamatban'
                                            : 'Az utolsó állapot megtekinthető'),
                                    style: style.text(TextRole.body),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Események',
                            style: style.text(TextRole.cardTitle),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            decoration: style.card(CardRole.small),
                            padding: const EdgeInsets.all(12),
                            child: SelectableText(
                              entries.isEmpty
                                  ? 'Még nincs esemény.'
                                  : entries.map((e) => e.line).join('\n'),
                              style: style.diagnosticText(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: entries.isEmpty
                        ? null
                        : () async {
                            try {
                              await voice.copyDiagnostics();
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
                            }
                          },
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
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
