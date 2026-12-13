import 'dart:math' as math;
import 'package:flutter/scheduler.dart';

/// Measures the actually painted background, including actor-only frames.
/// Post-frame observation never requests a frame and runs only while bad.
class WalkQuality {
  final _clock = Stopwatch()..start();
  final _incomplete = _QualityInterval(), _undersampled = _QualityInterval();
  bool _paused = false, _disposed = false, _scheduled = false;
  bool _paintedIncomplete = false, _paintedUndersampled = false;
  Duration? _lastFrame;

  void painted({required bool complete, required bool undersampled}) {
    if (_disposed) return;
    _paintedIncomplete = !complete;
    _paintedUndersampled = undersampled;
    _observeNext();
  }

  void _observeNext() {
    if (_disposed || _paused || _scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((timestamp) {
      _scheduled = false;
      if (_disposed || _paused) return;
      final now = _clock.elapsedMicroseconds;
      _incomplete.setBad(_paintedIncomplete, now);
      _undersampled.setBad(_paintedUndersampled, now);
      if (_lastFrame != timestamp) {
        _lastFrame = timestamp;
        _incomplete.frame();
        _undersampled.frame();
      }
      if (_paintedIncomplete || _paintedUndersampled) _observeNext();
    });
  }

  void pause(bool paused) {
    if (_disposed || paused == _paused) return;
    _paused = paused;
    final now = _clock.elapsedMicroseconds;
    _incomplete.setBad(false, now);
    _undersampled.setBad(false, now);
    if (!paused) {
      _incomplete.setBad(_paintedIncomplete, now);
      _undersampled.setBad(_paintedUndersampled, now);
      if (_paintedIncomplete || _paintedUndersampled) _observeNext();
    }
  }

  Map<String, int> counters() {
    final now = _clock.elapsedMicroseconds;
    return {
      'incomplete_frame': _incomplete.frames,
      'undersampled_frame': _undersampled.frames,
      'longest_incomplete': _incomplete.longestRun,
      'longest_undersampled': _undersampled.longestRun,
      'total_incomplete_us': _incomplete.total(now),
      'longest_incomplete_us': _incomplete.longest(now),
      'total_undersampled_us': _undersampled.total(now),
      'longest_undersampled_us': _undersampled.longest(now),
    };
  }

  void dispose() {
    pause(true);
    _disposed = true;
    _clock.stop();
  }
}

class _QualityInterval {
  int frames = 0, longestRun = 0, _run = 0, _total = 0, _longest = 0;
  int? _start;
  void setBad(bool bad, int now) {
    if (bad) {
      _start ??= now;
    } else {
      if (_start != null) {
        final elapsed = now - _start!;
        _total += elapsed;
        _longest = math.max(_longest, elapsed);
        _start = null;
      }
      _run = 0;
    }
  }

  void frame() {
    if (_start == null) return;
    frames++;
    longestRun = math.max(longestRun, ++_run);
  }

  int total(int now) => _total + (_start == null ? 0 : now - _start!);
  int longest(int now) =>
      math.max(_longest, _start == null ? 0 : now - _start!);
}
