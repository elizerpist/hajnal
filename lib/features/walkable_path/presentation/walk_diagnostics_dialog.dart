import 'package:flutter/material.dart';
import '../../../core/diagnostics/diagnostic_clipboard.dart';
import '../application/walk_diagnostics.dart';

Future<void> showWalkDiagnostics(
  BuildContext context,
  WalkDiagnostics diagnostics,
) => showDialog<void>(
  context: context,
  builder: (_) => _WalkDiagnosticsDialog(diagnostics),
);

class _WalkDiagnosticsDialog extends StatefulWidget {
  const _WalkDiagnosticsDialog(this.diagnostics);
  final WalkDiagnostics diagnostics;
  @override
  State<_WalkDiagnosticsDialog> createState() => _WalkDiagnosticsDialogState();
}

class _WalkDiagnosticsDialogState extends State<_WalkDiagnosticsDialog> {
  String operation = 'meleg séta';
  int hz = 60;
  bool configured = false;
  double platformHz = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!configured) {
      platformHz = View.of(context).display.refreshRate;
      if (platformHz > 0) hz = platformHz.round();
      configured = true;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.diagnostics,
    builder: (context, _) => AlertDialog(
      title: const Text('Ösvény mérőablak'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Külön ablakban: bemelegített húzás, csippentés, séta, húzás+séta; új terület első megnyitása. Indítás után zárd be ezt a panelt. Legfeljebb 20 mp.',
              ),
              DropdownButton<String>(
                isExpanded: true,
                value: operation,
                items: [
                  for (final label in [
                    'meleg húzás',
                    'meleg csippentés',
                    'meleg séta',
                    'meleg húzás+séta',
                    'új terület / cache-miss',
                  ])
                    DropdownMenuItem(value: label, child: Text(label)),
                ],
                onChanged: (v) => setState(() => operation = v!),
              ),
              Text(
                'Platform: ${platformHz.toStringAsFixed(2)} Hz; az alábbi érték a frame-keret számításához.',
              ),
              DropdownButton<int>(
                value: hz,
                items: [
                  for (final n in {60, 120, hz})
                    DropdownMenuItem(value: n, child: Text('$n Hz')),
                ],
                onChanged: (v) => setState(() => hz = v!),
              ),
              SelectableText(widget.diagnostics.report()),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  widget.diagnostics.start(operation, hz);
                  Navigator.pop(context);
                },
                child: const Text('Mérés indítása'),
              ),
              if (widget.diagnostics.running)
                TextButton(
                  onPressed: widget.diagnostics.stop,
                  child: const Text('Mérés leállítása'),
                ),
              TextButton(
                onPressed: () {
                  widget.diagnostics.stop();
                  copyDiagnosticText(widget.diagnostics.report());
                },
                child: const Text('Másolás a vágólapra'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Bezárás'),
        ),
      ],
    ),
  );
}
