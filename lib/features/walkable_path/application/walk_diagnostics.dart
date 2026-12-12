import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/diagnostics/frame_timings.dart';
import '../../../core/diagnostics/timing_distribution.dart';

class WalkDiagnostics extends ChangeNotifier {
  WalkDiagnostics(this.counters) {
    _timings = DiagnosticFrameTimings((frame) {
      if (_ui.length >= 4096) {
        dropped++;
        return;
      }
      _ui.add((frame['build_us'] as int) / 1000);
      _raster.add((frame['raster_us'] as int) / 1000);
    });
  }
  final Map<String, int> Function() counters;
  late final DiagnosticFrameTimings _timings;
  final _ui = <double>[], _raster = <double>[];
  Map<String, int> _before = {}, delta = {};
  String operation = 'meleg séta';
  int hz = 60, dropped = 0;
  bool running = false;
  Timer? _timer;
  int? firstUsableMs;
  Map<String, int> openingCounters = const {};
  void start(String label, int refreshRate) {
    if (refreshRate <= 0) throw ArgumentError.value(refreshRate, 'refreshRate');
    if (running) stop();
    operation = label;
    hz = refreshRate;
    _ui.clear();
    _raster.clear();
    dropped = 0;
    delta = {};
    _before = counters();
    running = true;
    _timings.start();
    _timer = Timer(const Duration(seconds: 20), stop);
    notifyListeners();
  }

  void stop() {
    if (!running) return;
    _timer?.cancel();
    _timings.stop();
    running = false;
    delta = {
      for (final e in counters().entries)
        e.key: e.value - (_before[e.key] ?? 0),
    };
    notifyListeners();
  }

  String _summary(String label, List<double> samples) {
    if (samples.isEmpty) return '$label: n=0';
    final budget = 1000 / hz;
    final stats = TimingDistribution(samples, budget: budget);
    final over = stats.overBudget!;
    return '$label: n=${samples.length}, p50=${stats.median!.toStringAsFixed(2)} ms, '
        'p95=${stats.p95!.toStringAsFixed(2)} ms; '
        '>${budget.toStringAsFixed(2)} ms: $over/${samples.length} '
        '(${(100 * over / samples.length).toStringAsFixed(1)}%); egymás után max=${stats.longestOverBudget}';
  }

  String report() =>
      'Bejárható Ösvény · teljesen vektoros profile kontroll\n'
      'Build: ${const String.fromEnvironment('HAJNAL_BUILD_SHA', defaultValue: 'helyi teszt')}\n'
      'Művelet: $operation; $hz Hz; ${running ? 'fut' : 'lezárva'}\n'
      'Első megnyitás → első használható frame: ${firstUsableMs ?? 'függőben'} ms\n'
      'Első megnyitás előkészítése: $openingCounters\n'
      '${_summary('UI', _ui)}\n${_summary('Raster', _raster)}\n'
      'Elveszett timing: $dropped\n'
      'Számlálóváltozás: $delta\n'
      'Engine FrameTiming, nem fizikai input-to-present mérés. '
      'A húzást, pinch-zoomot, sétát és húzás+sétát külön ablakban mérd. '
      'A szoftveres teszt nem telefonos eredmény.';
  @override
  void dispose() {
    _timer?.cancel();
    _timings.stop();
    super.dispose();
  }
}
