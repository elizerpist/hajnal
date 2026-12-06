import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

/// One route-scoped session; does not own or persist game state.
class BoardDiagnostics extends ChangeNotifier {
  static const capacity = 1000;
  final Stopwatch _clock = Stopwatch()..start();
  final ListQueue<Map<String, Object?>> _live = ListQueue();
  final ListQueue<Map<String, Object?>> _capture = ListQueue();
  final Map<int, int> _pointers = {};
  final Map<int, String> _pending = {};
  final Set<int> _inflight = {};
  int? _releasedOp;
  int _nextOp = 0;
  int _firstCaptureOp = 1;
  int _captureId = 0;
  int _dropped = 0;
  int? _lastOperation;
  List<int>? lastPlacedTarget;
  bool recording = false;
  bool frozen = false;
  bool panelVisible = false;
  Timer? _publish;
  Map<String, Object?> _header = {};
  Map<String, Object?> environment = {};

  static BoardDiagnostics? get current =>
      Zone.current[#hajnalBoardDiagnostics] as BoardDiagnostics?;
  static int? get currentOperation =>
      Zone.current[#hajnalBoardOperation] as int?;
  T trace<T>(int? op, T Function() action) => runZoned(
    action,
    zoneValues: {#hajnalBoardDiagnostics: this, #hajnalBoardOperation: op},
  );

  int get now => _clock.elapsedMicroseconds;
  int get captureId => _captureId;
  int get dropped => _dropped;
  int? pendingPointerFor(String action) {
    int? result;
    for (final op in _pointers.values) {
      if (_pending[op] != action) continue;
      if (result != null) return null;
      result = op;
    }
    return result;
  }

  int? get lastOperation => _lastOperation;
  List<Map<String, Object?>> get entries => List.unmodifiable(_live);
  List<Map<String, Object?>> get capture => List.unmodifiable(_capture);

  void _append(
    ListQueue<Map<String, Object?>> queue,
    Map<String, Object?> row,
  ) {
    if (queue.length == capacity) {
      queue.removeFirst();
      if (identical(queue, _capture)) _dropped++;
    }
    queue.addLast(row);
  }

  void _refreshPanel() {
    if (!panelVisible || _publish != null) return;
    _publish = Timer(const Duration(milliseconds: 150), () {
      _publish = null;
      if (panelVisible) notifyListeners();
    });
  }

  void event(
    String source,
    String stage, {
    int? op,
    int? captureToken,
    Map<String, Object?> data = const {},
  }) {
    if (!recording ||
        (captureToken != null && captureToken != _captureId) ||
        (op != null && op < _firstCaptureOp)) {
      return;
    }
    final row = <String, Object?>{
      'us': now,
      'source': source,
      'stage': stage,
      ...data,
    };
    if (stage == 'confirm' && data['cell'] is List<int>) {
      lastPlacedTarget = data['cell'] as List<int>;
    }
    if (op != null) row['op'] = op;
    _append(_live, row);
    _append(_capture, row);
    if (op != null &&
        (stage == 'applied' ||
            stage == 'rejected' ||
            stage == 'notify_end' ||
            stage == 'pointer_cancel')) {
      _inflight.remove(op);
    }
    _refreshPanel();
  }

  void start(Map<String, Object?> header) {
    if (recording) return;
    _captureId++;
    _firstCaptureOp = _nextOp + 1;
    _capture.clear();
    _pointers.clear();
    _pending.clear();
    _inflight.clear();
    _releasedOp = null;
    _lastOperation = null;
    lastPlacedTarget = null;
    _dropped = 0;
    _header = {
      ...header,
      'captureId': _captureId,
      'timeUnit': 'microseconds',
      'clock': 'application monotonic',
      'physicalDisplay': 'unknown',
      'framePairing': 'unknown unless explicitly identified',
    };
    frozen = false;
    recording = true;
    event('capture', 'start');
    notifyListeners();
  }

  int? pointerDown(
    String action,
    int pointer,
    Duration engineTime,
    Map<String, Object?> state,
  ) {
    if (!recording) return null;
    final op = ++_nextOp;
    _pointers[pointer] = op;
    _pending[op] = action;
    _lastOperation = op;
    event(
      'input',
      'pointer_down',
      op: op,
      data: {
        'action': action,
        'pointer': pointer,
        'engine_us': engineTime.inMicroseconds,
        ...environment,
        ...state,
      },
    );
    return op;
  }

  void pointerUp(int pointer, Duration engineTime, {bool cancelled = false}) {
    if (!recording) return;
    final op = _pointers.remove(pointer);
    if (op == null) return;
    event(
      'input',
      cancelled ? 'pointer_cancel' : 'pointer_up',
      op: op,
      data: {'pointer': pointer, 'engine_us': engineTime.inMicroseconds},
    );
    if (cancelled) {
      _pending.remove(op);
    } else {
      _releasedOp = op;
      final token = _captureId;
      scheduleMicrotask(() {
        if (_releasedOp == op) _releasedOp = null;
        final action = _pending.remove(op);
        if (action != null) {
          event(
            'input',
            'rejected',
            op: op,
            captureToken: token,
            data: {'action': action},
          );
        }
      });
    }
  }

  int? accept(String action) {
    if (!recording) return null;
    final released = _releasedOp;
    final int op;
    final bool matched;
    if (released != null && _pending[released] == action) {
      op = released;
      matched = true;
      _pending.remove(op);
      _releasedOp = null;
    } else {
      op = ++_nextOp;
      matched = false;
      _lastOperation = op;
    }
    _inflight.add(op);
    event(
      'handler',
      'begin',
      op: op,
      data: {'action': action, if (!matched) 'pointer': 'unknown'},
    );
    return op;
  }

  void mark() {
    if (!recording) return;
    event('user', 'MARK BUG NOW', op: _lastOperation);
  }

  void stop() {
    if (!recording) return;
    for (final entry in _pending.entries) {
      event(
        'input',
        'unfinished_or_rejected',
        op: entry.key,
        data: {'action': entry.value},
      );
    }
    for (final op in _inflight.toList()) {
      event('capture', 'unfinished', op: op);
    }
    event('capture', 'stop');
    recording = false;
    frozen = true;
    _pending.clear();
    _pointers.clear();
    _inflight.clear();
    _releasedOp = null;
    notifyListeners();
  }

  void clearCapture() {
    if (recording) return;
    _capture.clear();
    _header = {};
    _dropped = 0;
    frozen = false;
    notifyListeners();
  }

  void clearLive() {
    _live.clear();
    notifyListeners();
  }

  List<Map<String, Object?>> get _operationSummaries {
    final groups = <int, List<Map<String, Object?>>>{};
    for (final event in _capture) {
      final op = event['op'];
      if (op is int) (groups[op] ??= []).add(event);
    }
    int? stamp(List<Map<String, Object?>> rows, String stage) {
      for (final row in rows) {
        if (row['stage'] == stage) return row['us'] as int?;
      }
      return null;
    }

    int? elapsed(List<Map<String, Object?>> rows, String start, String end) {
      final a = stamp(rows, start), b = stamp(rows, end);
      return a == null || b == null ? null : b - a;
    }

    Map<String, Object?>? worldPaint(List<Map<String, Object?>> rows) {
      final applied = rows
          .where((r) => r['stage'] == 'applied' || r['stage'] == 'load_end')
          .lastOrNull;
      if (applied == null) return null;
      final placed = rows.where((r) => r['stage'] == 'confirm').firstOrNull;
      for (final paint in _capture) {
        if (paint['stage'] != 'world_boundary' ||
            (paint['us'] as int) < (applied['us'] as int) ||
            paint['worldRevision'] != applied['worldRevision'] ||
            paint['cameraRevision'] != applied['cameraRevision']) {
          continue;
        }
        if (placed != null &&
            (paint['targetVisible'] != true ||
                !listEquals(
                  paint['target'] as List<int>?,
                  placed['cell'] as List<int>?,
                ))) {
          continue;
        }
        return paint;
      }
      return null;
    }

    return [
      for (final entry in groups.entries)
        {
          'op': entry.key,
          'action':
              entry.value.firstWhere(
                (row) => row['action'] != null,
                orElse: () => {},
              )['action'] ??
              'unknown',
          'pointer_down_to_up_us': elapsed(
            entry.value,
            'pointer_down',
            'pointer_up',
          ),
          'handler_to_camera_us': elapsed(entry.value, 'begin', 'applied'),
          'camera_notifier_us': elapsed(
            entry.value,
            'notifier_begin',
            'notifier_end',
          ),
          'queue_wait_us': elapsed(entry.value, 'queued', 'execution_begin'),
          'transaction_us': elapsed(
            entry.value,
            'transaction_begin',
            'transaction_end',
          ),
          'reachability_nested_us': elapsed(
            entry.value,
            'reachability_begin',
            'reachability_end',
          ),
          'reload_us': elapsed(entry.value, 'load_begin', 'load_end'),
          'notify_us': elapsed(entry.value, 'notify_begin', 'notify_end'),
          'hud_visibility': 'unknown',
          'world_paint_pairing': worldPaint(entry.value) == null
              ? 'unknown_or_coalesced'
              : 'matching_boundary_revision',
          'world_paint_us': worldPaint(entry.value)?['us'],
          'raster_pairing': 'unknown',
          'physical_display_time': 'unknown',
          'stages': [for (final row in entry.value) row['stage']],
        },
    ];
  }

  String get report => const JsonEncoder.withIndent('  ').convert({
    'header': _header,
    'state': recording
        ? 'REC'
        : frozen
        ? 'FROZEN'
        : 'IDLE',
    'dropped': _dropped,
    'operations': _operationSummaries,
    'events': capture,
  });

  @override
  void dispose() {
    _publish?.cancel();
    super.dispose();
  }
}
