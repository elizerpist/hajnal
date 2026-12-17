import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../application/backup_controller.dart';

class BackupPage extends StatefulWidget {
  const BackupPage({super.key, required this.controller});
  final BackupController controller;
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final pin = TextEditingController();
  final confirmation = TextEditingController();
  BackupController get flow => widget.controller;
  @override
  void dispose() {
    pin.clear();
    confirmation.clear();
    pin.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> _back() async {
    await flow.cancel();
    if (mounted && flow.step == BackupStep.home) Navigator.of(context).pop();
  }

  Widget _pin(String label, TextEditingController controller) => TextField(
    key: Key(label),
    controller: controller,
    decoration: InputDecoration(labelText: label),
    keyboardType: TextInputType.number,
    obscureText: true,
    enableSuggestions: false,
    autocorrect: false,
    enableIMEPersonalizedLearning: false,
    autofillHints: const [],
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(64),
    ],
  );

  void _submitPin(bool exporting) {
    final value = pin.text;
    final repeated = confirmation.text;
    if (!BackupController.validPin(value) || exporting && value != repeated) {
      unawaited(exporting ? flow.export(value, repeated) : flow.inspect(value));
      return;
    }
    pin.clear();
    confirmation.clear();
    unawaited(exporting ? flow.export(value, repeated) : flow.inspect(value));
  }

  Future<void> _confirmRestore() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Visszaállítás?'),
        content: const Text(
          'A mentés lecseréli az ezen a készüléken lévő adatokat. Előtte helyi biztonsági másolat készül.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Mégsem'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Visszaállítás'),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) await flow.restore();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: flow,
    builder: (context, _) {
      final style = HajnalStyle.of(context);
      return PopScope(
        canPop: !flow.busy,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop && !flow.busy || !didPop && flow.canCancel) {
            unawaited(flow.cancel());
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Biztonsági mentés'),
            leading: IconButton(
              tooltip: 'Mégsem',
              onPressed: !flow.busy || flow.canCancel ? _back : null,
              icon: const Icon(Icons.close),
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(style.spacing('margin')),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'A mentés a bejegyzéseidet, hangmemóidat és hordozható beállításaidat tartalmazza.',
                    style: style.text(TextRole.helper),
                  ),
                  SizedBox(height: style.spacing('sectionGap')),
                  if (flow.message != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(flow.message!, semanticsLabel: flow.message),
                    ),
                  if (flow.step == BackupStep.home) ...[
                    _card(
                      context,
                      'Mentés készítése',
                      Icons.save_outlined,
                      flow.beginExport,
                    ),
                    SizedBox(height: style.spacing('cardGap')),
                    _card(
                      context,
                      'Visszaállítás fájlból',
                      Icons.restore,
                      () => unawaited(flow.pickImport()),
                    ),
                  ],
                  if (flow.step == BackupStep.exportPin ||
                      flow.step == BackupStep.importPin) ...[
                    _pin('Mentési PIN', pin),
                    if (flow.step == BackupStep.exportPin) ...[
                      const SizedBox(height: 12),
                      _pin('PIN megerősítése', confirmation),
                    ],
                    const SizedBox(height: 16),
                    const Text(
                      'Ez nem az alkalmazás PIN-je. Elfelejtett PIN-t nem tudunk visszaállítani.',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Legalább 6 számjegy; a hosszabb PIN biztonságosabb. A vezető nullák is számítanak.',
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () =>
                          _submitPin(flow.step == BackupStep.exportPin),
                      child: Text(
                        flow.step == BackupStep.exportPin
                            ? 'Mentés készítése'
                            : 'Ellenőrzés',
                      ),
                    ),
                  ],
                  if (flow.step == BackupStep.preview &&
                      flow.summary != null) ...[
                    Text(
                      'Mentés ideje: ${MaterialLocalizations.of(context).formatFullDate(flow.summary!.createdAt.toLocal())}',
                    ),
                    const SizedBox(height: 12),
                    for (final count in _countLabels.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${count.value}: ${flow.summary!.counts[count.key] ?? 0}',
                        ),
                      ),
                    const Text(
                      'A kikapcsolt modulok adatai is szerepelnek. Jegyzettartalom itt nem jelenik meg.',
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _confirmRestore,
                      child: const Text('Visszaállítás'),
                    ),
                  ],
                  if (flow.busy)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  if ((!flow.busy && flow.step != BackupStep.home) ||
                      flow.canCancel)
                    TextButton(
                      onPressed: flow.cancel,
                      child: Text(
                        flow.step == BackupStep.success ? 'Rendben' : 'Mégsem',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _card(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onTap,
  ) => Container(
    decoration: HajnalStyle.of(context).card(CardRole.content),
    child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );

  static const _countLabels = {
    'recovery_periods': 'Időszakok',
    'daily_reflections': 'Napi reflexiók',
    'survival_notes': 'Pánikjegyzetek',
    'practice_cards': 'Gyakorlatkártyák',
    'practice_entries': 'Gyakorlat-bejegyzések',
    'meeting_memories': 'Gyűlésjegyzetek',
    'sponsor_topics': 'Szponzortémák',
    'voice_memos': 'Hangmemók',
  };
}

/// Only neutral progress/results remain mounted while normal services are closed.
class BackupOperationPage extends StatelessWidget {
  const BackupOperationPage({
    super.key,
    required this.controller,
    required this.onDone,
    required this.onRetry,
  });
  final BackupController controller;
  final VoidCallback? onDone;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (controller.busy) ...[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    const Text('Biztonsági mentés folyamatban…'),
                  ] else ...[
                    Text(controller.message ?? 'A művelet befejeződött.'),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed:
                          controller.step == BackupStep.success &&
                              onDone != null
                          ? onDone
                          : onRetry,
                      child: Text(
                        controller.step == BackupStep.success && onDone != null
                            ? 'Vissza a Hajnalhoz'
                            : 'Helyreállítás újrapróbálása',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
