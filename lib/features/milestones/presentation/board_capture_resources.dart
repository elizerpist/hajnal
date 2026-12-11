import '../../../core/diagnostics/frame_timings.dart';
import '../application/board_diagnostics.dart';
import 'board_metrics.dart';

/// One owner for metrics and unpaired engine timings during an explicit capture.
class BoardCaptureResources {
  DiagnosticFrameTimings? _timings;
  bool? _previousMetrics;

  void start(BoardDiagnostics diagnostics) {
    stop();
    _previousMetrics = BoardMetrics.enabled;
    BoardMetrics.enabled = true;
    final token = diagnostics.captureId;
    _timings = DiagnosticFrameTimings(
      (data) => diagnostics.event(
        'frame',
        'timing_unpaired',
        captureToken: token,
        data: data,
      ),
    )..start();
  }

  void stop() {
    _timings?.stop();
    _timings = null;
    final previous = _previousMetrics;
    if (previous != null) BoardMetrics.enabled = previous;
    _previousMetrics = null;
  }
}
