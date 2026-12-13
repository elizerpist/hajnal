import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/diagnostics/frame_timings.dart';
import '../../../core/diagnostics/timing_distribution.dart';

class WalkDiagnostics extends ChangeNotifier {
  static const operations = [
    'meleg húzás',
    'meleg csippentés',
    'meleg séta',
    'meleg húzás+séta',
  ];
  WalkDiagnostics(this.counters, {this.contextData}) {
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
  final Map<String, Object?> Function()? contextData;
  late final DiagnosticFrameTimings _timings;
  final _ui = <double>[], _raster = <double>[];
  Map<String, int> _before = {}, delta = {};
  Map<String, int> _after = const {};
  Map<String, Object?> startContext = const {}, endContext = const {};
  final _switches = <({String map, int milliseconds})>[];
  final _coldAreas = <({String map, int milliseconds})>[];
  List<({String map, int milliseconds})> get switches =>
      List.unmodifiable(_switches);
  List<({String map, int milliseconds})> get coldAreas =>
      List.unmodifiable(_coldAreas);
  int _switchCount = 0, _switchesAtStart = 0, _switchesAtEnd = 0;
  bool _started = false, _disposed = false;
  String operation = 'meleg séta';
  int hz = 60, dropped = 0;
  bool running = false;
  Timer? _timer;
  int? firstUsableMs;
  Map<String, int> openingCounters = const {};

  void recordSwitch(String map, int milliseconds) {
    _recordLoad(_switches, map, milliseconds);
    if (!_disposed) _switchCount++;
  }

  void recordCold(String map, int milliseconds) =>
      _recordLoad(_coldAreas, map, milliseconds);

  void _recordLoad(
    List<({String map, int milliseconds})> history,
    String map,
    int milliseconds,
  ) {
    if (map.isEmpty || milliseconds < 0) {
      throw ArgumentError('Map and nonnegative load duration required');
    }
    if (_disposed) return;
    if (history.length == 32) history.removeAt(0);
    history.add((map: map, milliseconds: milliseconds));
  }

  Map<String, Object?> _context() =>
      Map.unmodifiable(contextData?.call() ?? {});

  void start(String label, int refreshRate) {
    if (refreshRate <= 0) throw ArgumentError.value(refreshRate, 'refreshRate');
    if (_disposed) return;
    if (running) stop();
    operation = label;
    hz = refreshRate;
    _ui.clear();
    _raster.clear();
    dropped = 0;
    delta = {};
    _before = Map.of(counters());
    _after = const {};
    startContext = _context();
    endContext = const {};
    _switchesAtStart = _switchCount;
    _started = true;
    running = true;
    _timings.start(
      notBeforeWallMicroseconds: DateTime.now().microsecondsSinceEpoch,
    );
    _timer = Timer(const Duration(seconds: 20), stop);
    notifyListeners();
  }

  void stop() {
    if (!running) return;
    _timer?.cancel();
    _timings.stop();
    running = false;
    _after = Map.unmodifiable(counters());
    endContext = _context();
    _switchesAtEnd = _switchCount;
    delta = _difference(_after);
    notifyListeners();
  }

  Map<String, int> _difference(Map<String, int> current) => {
    for (final key in {..._before.keys, ...current.keys})
      key: (current[key] ?? 0) - (_before[key] ?? 0),
  };

  String get operationValidation {
    if (!_started) return 'mérés nélkül';
    final actual = running ? _difference(counters()) : delta;
    final context = running ? _context() : endContext;
    if ((running ? _switchCount : _switchesAtEnd) != _switchesAtStart ||
        startContext['map'] != context['map']) {
      return 'kevert: térképváltás';
    }
    if (!operations.contains(operation)) {
      return 'érvénytelen: ismeretlen művelet';
    }
    int count(String key) => actual[key] ?? 0;
    if (const [
      'camera_event',
      'pan_event',
      'pinch_event',
      'movement_tick',
      'camera_during_movement',
      'pan_during_movement',
    ].any((key) => count(key) < 0)) {
      return 'érvénytelen: számláló visszaállt';
    }
    final camera = count('camera_event') > 0;
    final pan = count('pan_event') > 0;
    final pinch = count('pinch_event') > 0;
    final walk = count('movement_tick') > 0;
    final cameraDuringMovement = count('camera_during_movement') > 0;
    final panDuringMovement = count('pan_during_movement') > 0;
    if (!camera && !pan && !pinch && !walk) return 'nincs esemény';
    if (operation == 'meleg séta') {
      if (walk && (camera || pan || pinch)) return 'kevert: kamera és séta';
      return walk ? 'megfelelő' : 'érvénytelen: nincs séta';
    }
    if (operation == 'meleg húzás+séta') {
      if (pinch) return 'kevert: csippentés';
      return camera && pan && walk && cameraDuringMovement && panDuringMovement
          ? 'megfelelő'
          : 'érvénytelen: hiányzó egyidejű húzás és séta';
    }
    if (walk) return 'kevert: séta';
    if (operation == 'meleg csippentés') {
      return pinch ? 'megfelelő' : 'érvénytelen: nincs csippentés';
    }
    return pan && !pinch ? 'megfelelő' : 'érvénytelen: nincs tiszta húzás';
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

  String _loadReport(List<({String map, int milliseconds})> history) =>
      history.isEmpty
      ? 'nincs lezárt minta'
      : history.map((e) => '${e.map}: ${e.milliseconds} ms').join('; ');

  String report() =>
      'Bejárható Ösvény · hibrid profile kontroll\n'
      'Build: ${const String.fromEnvironment('HAJNAL_BUILD_SHA', defaultValue: 'helyi teszt')}\n'
      'Művelet: $operation; $hz Hz; ${running ? 'fut' : 'lezárva'}\n'
      'Műveletazonosítás: $operationValidation\n'
      'Kezdő környezet: $startContext\n'
      'Záró környezet: ${running ? _context() : endContext}\n'
      'Első megnyitás → első használható frame: ${firstUsableMs ?? 'függőben'} ms\n'
      'Első megnyitás előkészítése: $openingCounters\n'
      'Térképválasztás → kész új kép (utolsó 32): ${_loadReport(_switches)}\n'
      'Hideg terület → fedett kép (utolsó 32): ${_loadReport(_coldAreas)}\n'
      '${_summary('UI', _ui)}\n${_summary('Raster', _raster)}\n'
      '${_ui.isEmpty ? 'Értékelés: nincs frame-minta; teljesítmény nem igazolt.\n' : ''}'
      'Elveszett timing: $dropped\n'
      'Kezdés előtti timing kizárva: ${_timings.excludedBeforeStart}\n'
      'Hibás/hiányzó wall anchor: ${_timings.invalidWallAnchor}\n'
      'Számlálóváltozás: ${running ? _difference(counters()) : delta}\n'
      'Záró számlálók / cache és minőség: ${running ? counters() : _after}\n'
      'Engine FrameTiming, művelethez nem párosított; nem fizikai input-to-present mérés. '
      'A wall-clock kezdőszűrés óraugrás esetén bizonytalan; '
      'a stop után még kézbesítetlen frame-ek száma ismeretlen. '
      'A húzást, pinch-zoomot, sétát és húzás+sétát külön ablakban mérd. '
      'A szoftveres teszt nem telefonos eredmény.';
  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timings.stop();
    super.dispose();
  }
}
