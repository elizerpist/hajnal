import 'board_diagnostics.dart';

/// Explicit test-harness controls for a single forthcoming route entry.
class WaterEntryDiagnostics {
  WaterEntryDiagnostics({this.usePreparedTerrain = true});

  bool usePreparedTerrain;
  BoardDiagnostics? _armed;

  BoardDiagnostics? get armed => _armed;

  BoardDiagnostics arm(Map<String, Object?> header) {
    _armed?.dispose();
    return _armed = BoardDiagnostics()..startLagCapture(header);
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
