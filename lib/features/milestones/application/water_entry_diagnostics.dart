import 'board_diagnostics.dart';

/// Explicit test-harness controls for a single forthcoming route entry.
class WaterEntryDiagnostics {
  WaterEntryDiagnostics({this.usePreparedTerrain = true});

  bool usePreparedTerrain;
  BoardDiagnostics? _armed;
  Map<String, Object?> Function(Map<String, Object?>)? decorateHeader;
  void Function(BoardDiagnostics)? onStarted;
  void Function()? onStopped;

  BoardDiagnostics? get armed => _armed;

  BoardDiagnostics arm(Map<String, Object?> header) {
    _armed?.dispose();
    final diagnostics = BoardDiagnostics();
    diagnostics.startLagCapture(
      decorateHeader?.call(header) ?? header,
      onStopped: onStopped,
    );
    _armed = diagnostics;
    onStarted?.call(diagnostics);
    return diagnostics;
  }

  BoardDiagnostics? takeArmed() {
    final capture = _armed;
    _armed = null;
    return capture;
  }

  void dispose() {
    _armed?.dispose();
    _armed = null;
  }
}
