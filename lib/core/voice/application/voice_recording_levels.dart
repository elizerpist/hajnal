import 'package:flutter/foundation.dart';

class VoiceWaveBar {
  const VoiceWaveBar(this.at, this.level);
  final Duration at;
  final double level;
}

/// Ephemeral, fixed-memory history from the active recorder only.
class VoiceRecordingLevels extends ChangeNotifier {
  VoiceRecordingLevels({Duration Function()? now}) : _now = now;
  static const sampleInterval = Duration(milliseconds: 80);
  static const window = Duration(milliseconds: 2560);
  final Duration Function()? _now;
  final _clock = Stopwatch();
  final _ring = List<VoiceWaveBar?>.filled(32, null);
  int _next = 0;
  int? _attempt;
  Duration? _lastSample;
  Duration get elapsed => _now?.call() ?? _clock.elapsed;
  Iterable<VoiceWaveBar> get bars =>
      _ring.whereType<VoiceWaveBar>().where((bar) => elapsed - bar.at < window);

  void start(int attempt) {
    clear();
    _attempt = attempt;
    _clock
      ..reset()
      ..start();
  }

  void add(int attempt, double decibels) {
    if (attempt != _attempt || !decibels.isFinite || decibels <= -50) return;
    final at = elapsed;
    if (_lastSample != null && at - _lastSample! < sampleInterval) return;
    _lastSample = at;
    _ring[_next] = VoiceWaveBar(at, ((decibels + 50) / 50).clamp(0, 1));
    _next = (_next + 1) % _ring.length;
    notifyListeners();
  }

  void clear() {
    _attempt = null;
    _lastSample = null;
    _next = 0;
    _ring.fillRange(0, _ring.length, null);
    _clock.stop();
    notifyListeners();
  }
}
