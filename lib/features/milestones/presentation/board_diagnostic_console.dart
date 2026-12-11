import 'package:flutter/material.dart';

import '../../../core/diagnostics/diagnostic_clipboard.dart';
import '../../../core/theme/water_visual.dart';
import '../application/board_diagnostics.dart';

class BoardDiagnosticConsole extends StatefulWidget {
  const BoardDiagnosticConsole({
    super.key,
    required this.session,
    required this.start,
    required this.stop,
    this.openOperation,
    this.decorativeWaterEnabled = true,
    this.onDecorativeWaterChanged,
  });

  final BoardDiagnostics session;
  final VoidCallback start, stop;
  final int? openOperation;
  final bool decorativeWaterEnabled;
  final ValueChanged<bool>? onDecorativeWaterChanged;

  @override
  State<BoardDiagnosticConsole> createState() => _BoardDiagnosticConsoleState();
}

class _BoardDiagnosticConsoleState extends State<BoardDiagnosticConsole> {
  late bool _waterEnabled = widget.decorativeWaterEnabled;
  final ScrollController _scroll = ScrollController();
  int _lastCount = -1;
  @override
  void initState() {
    super.initState();
    widget.session.panelVisible = true;
    widget.session.event('panel', 'route_start', op: widget.openOperation);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.session.event(
          'panel',
          'first_usable_frame',
          op: widget.openOperation,
          data: {'result': 'használható'},
        );
      }
    });
  }

  @override
  void dispose() {
    widget.session.panelVisible = false;
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    try {
      final snapshot = await widget.session.exportReport(manualOnly: true);
      await copyDiagnosticText(snapshot);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Másolva')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A másolás nem sikerült.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.session,
    builder: (context, _) {
      final rows = widget.session.operationLines;
      if (_lastCount != rows.length) {
        _lastCount = rows.length;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          }
        });
      }
      return Dialog(
        backgroundColor: WaterVisual.diagnosticBackground,
        shape: WaterVisual.miniMapShape,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(context).height * .78,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.terminal,
                      color: WaterVisual.diagnosticAccent,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Térképnapló',
                        style: WaterVisual.diagnosticTitleStyle,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Bezárás',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                      color: WaterVisual.diagnosticText,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: widget.session.manualRecording
                      ? widget.stop
                      : widget.start,
                  child: Text(
                    widget.session.manualRecording
                        ? 'Mérés leállítása'
                        : '20 mp mérés indítása',
                  ),
                ),
                if (widget.onDecorativeWaterChanged != null)
                  SwitchListTile(
                    title: const Text(
                      'Dekoratív vízháttér',
                      style: WaterVisual.diagnosticBodyStyle,
                    ),
                    value: _waterEnabled,
                    onChanged: widget.session.manualRecording
                        ? null
                        : (value) {
                            setState(() => _waterEnabled = value);
                            widget.onDecorativeWaterChanged!(value);
                          },
                  ),
                const SizedBox(height: 8),
                Text(
                  '${rows.length} művelet',
                  style: WaterVisual.diagnosticBodyStyle,
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: WaterVisual.diagnosticText.withValues(
                          alpha: .25,
                        ),
                      ),
                      borderRadius:
                          WaterVisual.diagnosticButtonShape.borderRadius,
                    ),
                    child: rows.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'Még nincs naplózott művelet.',
                              style: WaterVisual.diagnosticBodyStyle,
                            ),
                          )
                        : ListView.separated(
                            controller: _scroll,
                            shrinkWrap: true,
                            itemCount: rows.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, index) => Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(
                                rows[index],
                                style: WaterVisual.diagnosticBodyStyle,
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _copy,
                  style: WaterVisual.diagnosticCopyButtonStyle,
                  icon: const Icon(Icons.copy),
                  label: const Text('Másolás a vágólapra'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
