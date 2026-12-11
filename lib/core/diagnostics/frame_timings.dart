import 'dart:ui' show FrameTiming, FramePhase;

import 'package:flutter/scheduler.dart';

class DiagnosticFrameTimings {
  DiagnosticFrameTimings(this.record);
  final void Function(Map<String, Object?>) record;
  bool _active = false;

  void start() {
    if (_active) return;
    _active = true;
    SchedulerBinding.instance.addTimingsCallback(_timings);
  }

  void stop() {
    if (!_active) return;
    _active = false;
    SchedulerBinding.instance.removeTimingsCallback(_timings);
  }

  void _timings(List<FrameTiming> timings) {
    if (!_active) return;
    for (final timing in timings) {
      record({
        'frameNumber': timing.frameNumber,
        'clock': 'engine_unaligned',
        'vsync_us': timing.timestampInMicroseconds(FramePhase.vsyncStart),
        'buildStart_us': timing.timestampInMicroseconds(FramePhase.buildStart),
        'buildFinish_us': timing.timestampInMicroseconds(
          FramePhase.buildFinish,
        ),
        'rasterStart_us': timing.timestampInMicroseconds(
          FramePhase.rasterStart,
        ),
        'rasterFinish_us': timing.timestampInMicroseconds(
          FramePhase.rasterFinish,
        ),
        'build_us': timing.buildDuration.inMicroseconds,
        'raster_us': timing.rasterDuration.inMicroseconds,
        'total_span_us': timing.totalSpan.inMicroseconds,
        'operation': 'unknown',
      });
    }
  }
}
