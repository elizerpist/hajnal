import 'dart:ui' show FrameTiming, FramePhase;

import 'package:flutter/scheduler.dart';

class DiagnosticFrameTimings {
  DiagnosticFrameTimings(this.record);
  final void Function(Map<String, Object?>) record;
  bool _active = false;
  int? _notBeforeWallMicroseconds;
  int _excludedBeforeStart = 0, _invalidWallAnchor = 0;
  int get excludedBeforeStart => _excludedBeforeStart;
  int get invalidWallAnchor => _invalidWallAnchor;
  static const _counterLimit = 0x7fffffff;

  /// Optional capture fence for engine batches delivered after subscription.
  /// Without a fence, the legacy unaligned timing stream is unchanged.
  void start({int? notBeforeWallMicroseconds}) {
    if (_active) return;
    _notBeforeWallMicroseconds = notBeforeWallMicroseconds;
    _excludedBeforeStart = 0;
    _invalidWallAnchor = 0;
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
      final fence = _notBeforeWallMicroseconds;
      if (fence != null) {
        // Raw engine timestamps have a different epoch. Correlate only this
        // frame's monotonic interval with its own raster wall-clock anchor.
        final wallFinish = timing.timestampInMicroseconds(
          FramePhase.rasterFinishWallTime,
        );
        final buildStart = timing.timestampInMicroseconds(
          FramePhase.buildStart,
        );
        final rasterFinish = timing.timestampInMicroseconds(
          FramePhase.rasterFinish,
        );
        final buildStartWall = wallFinish - (rasterFinish - buildStart);
        if (wallFinish <= 0 ||
            buildStart < 0 ||
            rasterFinish < buildStart ||
            buildStartWall <= 0) {
          if (_invalidWallAnchor < _counterLimit) _invalidWallAnchor++;
          continue;
        }
        if (buildStartWall < fence) {
          if (_excludedBeforeStart < _counterLimit) _excludedBeforeStart++;
          continue;
        }
      }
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
