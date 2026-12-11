import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

/// One route-scoped session; does not own or persist game state.
class BoardDiagnostics extends ChangeNotifier {
  static const capacity = 4096;
  final Stopwatch _clock = Stopwatch();
  final ListQueue<Map<String, Object?>> _live = ListQueue();
  final ListQueue<Map<String, Object?>> _capture = ListQueue();
  final ListQueue<Map<String, Object?>> _hud = ListQueue();
  final Map<int, List<Map<String, Object?>>> _operations = {};
  final Map<int, int> _pointers = {};
  final Map<int, String> _pending = {};
  final Set<int> _inflight = {};
  int? _releasedOp;
  int _nextOp = 0;
  int _firstCaptureOp = 1;
  int _captureId = 0;
  int _dropped = 0;
  int _eventSequence = 0;
  Map<String, Object?>? _lossRange;
  int _hudDropped = 0;
  int _operationDropped = 0;
  int _operationDetailDropped = 0;
  int _fullBoardReads = 0;
  int? _lastOperation;
  List<int>? lastPlacedTarget;
  bool recording = false;
  bool frozen = false;
  bool _automatic = false;
  bool _placementTrace = false;
  bool _lagCapture = false;
  Timer? _window;
  void Function()? _windowStopped;
  final ListQueue<Map<String, Object?>> _frameSamples = ListQueue();
  int _frameSamplesDropped = 0;
  Map<String, Object?>? _frameLoss;
  bool get lagCapture => _lagCapture;
  bool get manualRecording => _lagCapture && recording;
  Map<String, Object?>? _manualSnapshot;
  final ListQueue<Map<String, Object?>> _losses = ListQueue();
  int _lossesDropped = 0;
  void _loss(Map<String, Object?> row, String reason) {
    if (_losses.length == 256) {
      final lost = _losses.removeFirst();
      _lossRange ??= {'first': lost};
      _lossRange!['last'] = lost;
      _lossesDropped++;
    }
    _losses.add({'op': row['op'], 'stage': row['stage'], 'reason': reason});
  }

  final Set<int> _completed = {};
  final Map<int, Timer> _deadlines = {};
  int _removedOperations = 0;
  int? _openingOperation;
  bool _panelVisible = false;
  bool get panelVisible => _panelVisible;
  set panelVisible(bool visible) {
    _panelVisible = visible;
    if (!visible) {
      _publish?.cancel();
      _publish = null;
    }
  }

  Future<String>? _frozenReport;
  int _reportSerializations = 0;
  int get reportSerializations => _reportSerializations;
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

  void Function(int op)? onFrameRequested;
  int? get lastOperation => _lastOperation;
  bool tracesAction(String action) =>
      recording &&
      (!_lagCapture ||
          const {
            'open',
            'pan',
            'zoom',
            'place',
            'add_stock',
            'deploy_station',
            'board_select',
            'select_target',
            'select_placed',
            'photo_open',
            'photo_close',
            'scroll',
          }.contains(action)) &&
      (!_placementTrace || action == 'place' || action == 'deploy_station');
  int? get activeMeasurement {
    final op = _lastOperation;
    return _lagCapture && recording && op != null && !_completed.contains(op)
        ? op
        : activePlacement;
  }

  int? get activePlacement {
    final op = _lastOperation;
    return _placementTrace &&
            op != null &&
            !_completed.contains(op) &&
            _operations.containsKey(op)
        ? op
        : null;
  }

  bool get measuring =>
      recording &&
      (_lagCapture
          ? activeMeasurement != null
          : (!_placementTrace || activePlacement != null));

  bool get observesUnattributedPaint => !_automatic;
  bool get needsEmptyFrame =>
      _openingOperation != null && !_completed.contains(_openingOperation);
  bool get needsDrawReport =>
      _automatic &&
      _operations.entries.any(
        (entry) =>
            !_completed.contains(entry.key) &&
            entry.value.any(
              (row) => {
                'open',
                'pan',
                'zoom',
                'place',
                'select_target',
                'select_type',
                'rotate',
                'deploy_station',
                'scroll',
                'photo_close',
              }.contains(row['action']),
            ),
      );
  List<Map<String, Object?>> get entries => List.unmodifiable(_live);
  List<Map<String, Object?>> get capture => List.unmodifiable(_capture);

  void _append(
    ListQueue<Map<String, Object?>> queue,
    Map<String, Object?> row,
  ) {
    if (queue.length == capacity) {
      final removed = queue.removeFirst();
      if (identical(queue, _capture)) {
        _dropped++;
        _loss(removed, 'event_capacity');
      }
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
    if (captureToken != null && captureToken != _captureId) return;
    if (_lagCapture && recording && stage == 'timing_unpaired') {
      if (_lastOperation != null) {
        if (_frameSamples.length == 2048) {
          final removed = _frameSamples.removeFirst();
          _frameLoss ??= {'firstFrame': removed['frameNumber']};
          _frameLoss!['lastFrame'] = removed['frameNumber'];
          _frameSamplesDropped++;
        }
        _frameSamples.addLast(Map.of(data));
      }
      return;
    }
    if (!recording ||
        (captureToken != null && captureToken != _captureId) ||
        (op != null && op < _firstCaptureOp) ||
        (_automatic &&
            (op == null ||
                stage == 'hud_boundary' ||
                (_completed.contains(op) &&
                    !(_lagCapture &&
                            const {
                              'open_animation_end',
                              'first_route_frame',
                              'image_presented',
                              'variant_resolved',
                              'post_frame_report',
                            }.contains(stage) ||
                        (_lagCapture &&
                            op == _openingOperation &&
                            stage == 'entry_map_reactive')))))) {
      return;
    }
    final row = <String, Object?>{
      'us': now,
      'seq': ++_eventSequence,
      'source': source,
      'stage': stage,
      ...data,
    };
    if (stage == 'full_board_read') _fullBoardReads++;
    if (stage == 'confirm' && data['cell'] is List<int>) {
      lastPlacedTarget = data['cell'] as List<int>;
    }
    if (op != null) row['op'] = op;
    _append(_live, row);
    if (stage == 'hud_boundary') {
      if (_hud.length == capacity) {
        _hud.removeFirst();
        _hudDropped++;
      }
      _hud.addLast(row);
    } else {
      _append(_capture, row);
    }
    if (op != null) {
      if (!_operations.containsKey(op) && _operations.length == 256) {
        final oldest = _operations.keys.first;
        final removed = _operations.remove(oldest)!;
        _deadlines.remove(oldest)?.cancel();
        _completed.remove(oldest);
        _inflight.remove(oldest);
        _pending.remove(oldest);
        _pointers.removeWhere((_, value) => value == oldest);
        for (final row in removed) {
          _loss(row, 'operation_capacity');
        }
        _operationDropped++;
      }
      final rows = _operations.putIfAbsent(op, () => []);
      if (stage != 'hud_boundary' ||
          !rows.any((item) => item['stage'] == 'hud_boundary')) {
        if (rows.length >= (_lagCapture ? 256 : 64)) {
          _operationDetailDropped++;
          if (_terminalStages.contains(stage) ||
              source == 'photo' && _photoResults.containsKey(stage)) {
            _loss(rows.last, 'operation_detail_capacity');
            rows[rows.length - 1] = row;
          } else {
            _loss(row, 'operation_detail_capacity');
          }
        } else {
          rows.add(row);
        }
      }
    }
    if (!_automatic && stage == 'world_boundary') {
      for (final rows in _operations.values) {
        final applied = rows
            .where((r) => r['stage'] == 'applied' || r['stage'] == 'published')
            .lastOrNull;
        if (applied == null ||
            rows.any((r) => r['stage'] == 'world_boundary')) {
          continue;
        }
        if (row['worldRevision'] == applied['worldRevision'] &&
            row['cameraRevision'] == applied['cameraRevision'] &&
            (applied['editRevision'] == null ||
                row['editRevision'] == applied['editRevision'])) {
          final placed = rows.where((r) => r['stage'] == 'confirm').firstOrNull;
          if (placed == null ||
              (row['targetVisible'] == true &&
                  listEquals(
                    row['target'] as List<int>?,
                    placed['cell'] as List<int>?,
                  ))) {
            rows.add(row);
          }
        }
      }
    }
    if (op != null &&
        (stage == 'applied' ||
            stage == 'rejected' ||
            stage == 'notify_end' ||
            stage == 'pointer_cancel' ||
            stage == 'first_usable_frame' ||
            (source == 'photo' && _photoResults.containsKey(stage)))) {
      _inflight.remove(op);
    }
    final action = op == null
        ? null
        : _operations[op]
              ?.where((row) => row['action'] != null)
              .lastOrNull?['action'];
    if (_automatic &&
        op != null &&
        (stage == 'rejected' ||
            stage == 'pointer_cancel' ||
            stage == 'first_usable_frame' && source == 'panel' ||
            stage == 'draw_submitted' ||
            stage == 'outside_view' ||
            stage == 'empty_board' ||
            stage == 'timed_out' ||
            stage == 'superseded' ||
            stage == 'cancelled' ||
            stage == 'scroll_frame_submitted' ||
            source == 'photo' &&
                _photoResults.containsKey(stage) &&
                (!_lagCapture || stage != 'image_presented') ||
            stage == 'image_content_submit' ||
            stage == 'load_end' && action == 'add_stock' ||
            stage == 'applied' && action == 'select_placed' ||
            stage == 'applied' &&
                action == 'select_type' &&
                data['target'] == null)) {
      _complete(op);
    }
    if (_lagCapture &&
        op != null &&
        (stage == 'notify_end' || stage == 'applied' && source == 'camera')) {
      onFrameRequested?.call(op);
    }
    if (stage != 'hud_boundary' && source != 'panel') _refreshPanel();
  }

  void startAutomatic(Map<String, Object?> header) {
    start(header);
    _automatic = true;
  }

  void startPlacementTrace(Map<String, Object?> header) {
    startAutomatic(header);
    _placementTrace = true;
  }

  /// One explicit, bounded capture; idle paints never create operations.
  void startLagCapture(
    Map<String, Object?> header, {
    void Function()? onStopped,
  }) {
    stop();
    startAutomatic(header);
    _lagCapture = true;
    _header['windowLimit_us'] = 20000000;
    _manualSnapshot = null;
    _capture.clear();
    _windowStopped = onStopped;
    _window = Timer(const Duration(seconds: 20), stop);
  }

  void _complete(int op) {
    _deadlines.remove(op)?.cancel();
    _completed.add(op);
    while (!_lagCapture && _completed.length > 32) {
      final oldest = _completed.firstWhere(
        (id) => id != _openingOperation,
        orElse: () => _completed.first,
      );
      _completed.remove(oldest);
      _operations.remove(oldest);
      _removedOperations++;
    }
    _refreshPanel();
  }

  void submittedFrame({
    required int worldRevision,
    required int cameraRevision,
    required int editRevision,
    required int roads,
    required int stations,
    required List<Map<String, Object?>> draws,
    List<List<int>>? visibleCells,
    int? preparationOperation,
  }) {
    if (!_automatic || !recording) return;
    for (final entry in _operations.entries.toList()) {
      if (_completed.contains(entry.key)) continue;
      final rows = entry.value;
      final action = rows
          .where((row) => row['action'] != null)
          .lastOrNull?['action'];
      if (!{
        'open',
        'pan',
        'zoom',
        'place',
        'select_target',
        'select_type',
        'rotate',
        'deploy_station',
        'scroll',
        'photo_close',
      }.contains(action)) {
        continue;
      }
      final applied = rows
          .where(
            (row) =>
                row['stage'] == 'published' ||
                row['stage'] == 'applied' ||
                row['stage'] == 'load_end',
          )
          .lastOrNull;
      if (applied == null ||
          applied['worldRevision'] != worldRevision ||
          applied['cameraRevision'] != cameraRevision ||
          applied['editRevision'] != editRevision) {
        continue;
      }
      final confirmed = rows
          .where(
            (row) =>
                row['stage'] == 'confirm' || row['stage'] == 'station_placed',
          )
          .lastOrNull;
      final target = {'open', 'pan', 'zoom'}.contains(action)
          ? null
          : confirmed?['cell'] ?? applied['target'];
      final expectedKind = action == 'deploy_station'
          ? 'station'
          : action == 'place' ||
                action == 'select_target' ||
                action == 'select_type' ||
                action == 'rotate'
          ? 'road'
          : null;
      final expectedPreview =
          action == 'select_target' ||
          action == 'select_type' ||
          action == 'rotate';
      final matches = draws
          .where(
            (draw) =>
                (expectedKind == null || draw['kind'] == expectedKind) &&
                (target == null ||
                    listEquals(
                      draw['cell'] as List<int>?,
                      target as List<int>?,
                    )) &&
                (!expectedPreview || draw['preview'] == true) &&
                (action != 'place' || draw['preview'] == false),
          )
          .toList();
      if (matches.isNotEmpty) {
        Map<String, Object?>? paint;
        final preparations = preparationOperation == entry.key
            ? const <Map<String, Object?>>[]
            : _operations[preparationOperation] ??
                  const <Map<String, Object?>>[];
        for (final row in rows.followedBy(preparations)) {
          final submitted = row['draw_submit_us'];
          if (row['stage'] == 'paint_counts' &&
              row['worldRevision'] == worldRevision &&
              row['cameraRevision'] == cameraRevision &&
              row['editRevision'] == editRevision &&
              submitted is int &&
              submitted >= (applied['us'] as int) &&
              submitted <= (row['us'] as int) &&
              (paint == null || submitted > (paint['draw_submit_us'] as int))) {
            paint = row;
          }
        }
        event(
          'renderer',
          'draw_submitted',
          op: entry.key,
          data: {
            'result': 'rajz beadva',
            'preparationOperation': preparationOperation,
            'asset': matches.first['asset'],
            'roads': roads,
            'stations': stations,
            'visibleCells': visibleCells?.length,
            if (paint?['draw_submit_us'] != null)
              'draw_us': paint!['draw_submit_us'],
          },
        );
      } else if (target is List<int> &&
          visibleCells != null &&
          !visibleCells.any((cell) {
            final extent = confirmed?['extent'] as int? ?? 1;
            return cell[0] >= target[0] &&
                cell[0] < target[0] + extent &&
                cell[1] >= target[1] &&
                cell[1] < target[1] + extent;
          })) {
        event(
          'renderer',
          'outside_view',
          op: entry.key,
          data: {'result': 'cél a nézeten kívül'},
        );
      } else if ({'open', 'pan', 'zoom'}.contains(action) &&
          roads == 0 &&
          stations == 0) {
        event(
          'renderer',
          'empty_board',
          op: entry.key,
          data: {'result': 'üres pálya'},
        );
      }
    }
  }

  void assetFailed(List<int> cell, String asset) {
    if (!_automatic || !recording) return;
    for (final entry in _operations.entries.toList()) {
      if (_completed.contains(entry.key)) continue;
      final rows = entry.value;
      final action = rows
          .where((row) => row['action'] != null)
          .lastOrNull?['action'];
      if (!{
        'place',
        'select_target',
        'select_type',
        'rotate',
        'deploy_station',
        'scroll',
        'photo_close',
      }.contains(action)) {
        continue;
      }
      final target = rows
          .where((row) => row['cell'] != null || row['target'] != null)
          .lastOrNull;
      final actual = target?['cell'] ?? target?['target'];
      if (actual is List<int> && listEquals(actual, cell)) {
        event(
          'assets',
          'asset_error',
          op: entry.key,
          data: {
            'result': 'rajz hiányzik: assethiba',
            'asset': asset.split('/').last,
          },
        );
        _complete(entry.key);
      }
    }
  }

  void openingStage(String stage, {String? error}) {
    final op = _openingOperation;
    if (!_automatic || op == null || _completed.contains(op)) return;
    event(
      'assets',
      stage,
      op: op,
      data: {if (error != null) 'result': 'betöltési hiba: $error'},
    );
    if (error != null) _complete(op);
  }

  List<String> _allOperationLines() {
    final lines = <String>[];
    for (final entry in _operations.entries) {
      final rows = entry.value;
      final action =
          rows.where((row) => row['action'] != null).lastOrNull?['action']
              as String?;
      if (action == null) continue;
      final start =
          rows.where((row) => row['stage'] == 'pointer_up').firstOrNull ??
          rows.where((row) => row['stage'] == 'begin').firstOrNull;
      final last = rows.last;
      final status = _terminalRow(rows) ?? last;
      final previousStage = rows.length > 1
          ? rows[rows.length - 2]['stage']
          : 'kezdés';
      final result =
          status['result'] ??
          switch (status['stage']) {
            'timed_out' => 'rajz hiányzik, utolsó szakasz: $previousStage',
            'rejected' => 'elutasítva',
            'superseded' => 'felülírva',
            'pointer_cancel' || 'cancelled' => 'megszakítva',
            'image_content_submit' => 'kép rajza beadva',
            'scroll_frame_submitted' => 'görgetett tartalom rajza beadva',
            'load_end' when action == 'add_stock' => 'készlet frissítve',
            'applied'
                when action == 'select_type' || action == 'select_placed' =>
              'kiválasztva',
            _ when _completed.contains(entry.key) => 'kész: ${status['stage']}',
            _ => 'folyamatban: ${last['stage']}',
          };
      final elapsed = start == null
          ? ''
          : ' · ${((last['us'] as int) - (start['us'] as int)) / 1000} ms';
      final surface = rows
          .where((row) => row['stage'] == 'surface_ready')
          .firstOrNull;
      final surfaceTime = action == 'open' && start != null && surface != null
          ? ' · felület ${((surface['us'] as int) - (start['us'] as int)) / 1000} ms'
          : '';
      final cell = rows
          .where((row) => row['cell'] != null || row['target'] != null)
          .lastOrNull;
      final target = cell == null ? '' : ' ${cell['cell'] ?? cell['target']}';
      final assetError = last['stage'] == 'asset_error'
          ? ' (${last['asset']})'
          : '';
      final label = switch (action) {
        'open' => 'Mérföldkövek megnyitása',
        'pan' => 'Léptetés',
        'scroll' => 'Görgetés',
        'zoom' => 'Nagyítás',
        'place' => 'Lerakás',
        'select_target' => 'Célmező',
        'select_type' => 'Lapkatípus',
        'rotate' => 'Forgatás',
        'deploy_station' => 'Állomás',
        'panel_open' => 'Térképnapló',
        'photo_open' => 'Kép megnyitása',
        'photo_close' => 'Kép bezárása',
        'add_stock' => 'Készlet bővítése',
        _ => 'Művelet',
      };
      final stockRequest = rows
          .where((row) => row['stage'] == 'stock_requested')
          .firstOrNull;
      final stockSaved = rows
          .where((row) => row['stage'] == 'stock_saved')
          .firstOrNull;
      final stockLoaded = rows
          .where((row) => row['stage'] == 'load_end')
          .lastOrNull;
      final txStart = rows
          .where((row) => row['stage'] == 'transaction_begin')
          .firstOrNull;
      final txEnd = rows
          .where((row) => row['stage'] == 'transaction_end')
          .firstOrNull;
      final transaction = txStart != null && txEnd != null
          ? ' · tranzakció ${((txEnd['us'] as int) - (txStart['us'] as int)) / 1000} ms'
          : '';
      final stock = action == 'add_stock' && stockRequest != null
          ? ' · ${stockRequest['type']}: ${stockRequest['before']} → ${stockLoaded?['selectedStock'] ?? '?'} · ${stockSaved == null ? 'mentés nem igazolt' : 'mentve'}'
          : '';
      if (_lagCapture &&
          const {'pan', 'zoom', 'place', 'deploy_station'}.contains(action)) {
        Map<String, Object?>? stage(String name) =>
            rows.where((row) => row['stage'] == name).lastOrNull;
        String elapsedStage(String a, String b) {
          final first = stage(a), second = stage(b);
          if (first == null || second == null) return '?';
          return '${(second['us'] as int) - (first['us'] as int)}';
        }

        List<Map<String, Object?>> all(String name) =>
            rows.where((row) => row['stage'] == name).toList();
        int? total(Iterable<Map<String, Object?>> samples, String field) {
          final values = samples.map((row) => row[field]).whereType<int>();
          return values.isEmpty ? null : values.fold<int>(0, (a, b) => a + b);
        }

        String hits(Iterable<Map<String, Object?>> samples, String field) =>
            '${samples.where((row) => row[field] == true).length}/${samples.where((row) => row[field] == false).length}';
        final retained = all('retained_counts');
        final coast = all('coast_prepare');
        final geometry = all('geometry_cache');
        final applied = stage('published') ?? stage('applied');
        final frame = rows
            .where(
              (row) =>
                  row['stage'] == 'frame_begin' &&
                  applied != null &&
                  (row['us'] as int) >= (applied['us'] as int) &&
                  row['worldRevision'] == applied['worldRevision'] &&
                  row['cameraRevision'] == applied['cameraRevision'],
            )
            .firstOrNull;
        final scene = rows
            .where((row) => row['stage'] == 'scene_prepare')
            .toList();
        final sceneUs = scene.fold<int>(
          0,
          (n, row) => n + (row['duration_us'] as int? ?? 0),
        );
        final cache = stage('geometry_cache');
        final ready = stage('asset_readiness');
        final paint = stage('paint_counts');
        final snapshot = stage('frame_capture');
        final board = stage('board_prepare');
        final frameToBoard = snapshot == null || board == null
            ? '?'
            : '${(board['us'] as int) - (board['duration_us'] as int) - (snapshot['us'] as int)}';
        final draw = stage('draw_submitted')?['draw_us'] as int?;
        final tapToDraw = start == null || draw == null
            ? '?'
            : '${draw - (start['us'] as int)}';
        final missing = [
          if (frame == null) 'frame',
          if (scene.isEmpty) 'scene',
          if (ready?['ready'] != true) 'assets',
          if (cache == null) 'geometry-cache',
          if (stage('retained_counts') == null) 'retained',
          if (stage('draw_submitted') == null) 'draw',
          if ((action == 'place' || action == 'deploy_station') &&
              txEnd == null)
            'DB',
          if ((action == 'place' || action == 'deploy_station') &&
              stage('published') == null)
            'publish',
        ];
        final wait = applied == null || frame == null
            ? '?'
            : '${(frame['us'] as int) - (applied['us'] as int)}';
        final transactionPhases = action == 'deploy_station'
            ? 'queue=${elapsedStage('queued', 'execution_begin')}us '
                  'tx-read=${elapsedStage('command_read_begin', 'command_read_end')}us '
                  'tx-wait=${elapsedStage('transaction_begin', 'transaction_enter')}us '
                  'target=${elapsedStage('target_validation_begin', 'target_validation_end')}us '
                  'candidates=${elapsedStage('candidates_begin', 'candidates_end')}us '
                  'reach-cpu=${elapsedStage('reachability_compute_begin', 'reachability_compute_end')}us '
                  'writes(station/reach/rev)=${elapsedStage('station_write_begin', 'station_write_end')}/${elapsedStage('reachability_writes_begin', 'reachability_writes_end')}/${elapsedStage('revision_write_begin', 'revision_write_end')}us '
                  'commit-tail=${elapsedStage('transaction_body_end', 'transaction_end')}us '
            : '';
        lines.add(
          '#${entry.key} $label · $result · rev=${applied?['worldRevision']}/${applied?['cameraRevision']} '
          'tap→draw=${tapToDraw}us '
          'input→begin=${elapsedStage('pointer_up', 'begin')}us next-frame=${wait}us '
          'frame→board=${frameToBoard}us visibility=${snapshot?['visibility_us'] ?? '?'}us hit=${snapshot?['visibility_hit'] ?? '?'} '
          'scene=${sceneUs}us hit=${scene.where((r) => r['hit'] == true).length}/${scene.length} '
          'prep(frame/board/persistent)=${stage('frame_capture')?['duration_us'] ?? '?'}/${stage('board_prepare')?['duration_us'] ?? '?'}/${stage('persistent_prepare')?['duration_us'] ?? '?'}us '
          'persistent-hit=${stage('persistent_prepare')?['hit'] ?? '?'} '
          'cache=${cache?['result'] ?? '?'}:${total(geometry, 'duration_us') ?? '?'}us '
          'assets=${ready?['ready'] ?? '?'} svg-wait=${stage('ground_ready')?['wait_us'] ?? (ready?['ready'] == true ? 0 : '?')}us '
          'catalog-loading=${ready?['loading'] ?? '?'} templates=${stage('templates_ready')?['duration_us'] ?? '?'}us '
          'request→ready=${elapsedStage('asset_request', 'ground_ready')}us hit/miss=${stage('ground_ready')?['hits'] ?? 0}/${stage('ground_ready')?['misses'] ?? 0} '
          'pictures=${paint?['pictures_drawn'] ?? '?'}/${paint?['pictures_attempted'] ?? '?'} '
          'coast=${total(coast, 'duration_us') ?? '?'}us hit/miss=${hits(coast, 'hit')} '
          'surface=${total(retained, 'surface_us') ?? '?'}us hit/miss=${hits(retained, 'surface_hit')} '
          'retained=${total(retained, 'duration_us') ?? '?'}us hit/miss=${hits(retained, 'hit')} +/keep=${total(retained, 'created') ?? '?'}/${stage('retained_counts')?['retained'] ?? '?'} '
          '$transactionPhases'
          'transaction=${elapsedStage('transaction_begin', 'transaction_end')}us '
          'state-publish=${elapsedStage('state_publish_begin', 'published')}us publish→notify=${elapsedStage('published', 'notify_end')}us '
          'paint=${paint?['paint_us'] ?? '?'}us draw=${last['draw_us'] ?? '?'}us '
          'cells=${stage('frame_capture')?['visibleCells'] ?? '?'} hiányzik=${missing.isEmpty ? '-' : missing.join(',')}',
        );
        continue;
      }
      if (_placementTrace) {
        final snapshot = rows.first;
        final published = rows
            .where((row) => row['stage'] == 'published')
            .lastOrNull;
        final asset = last['asset'];
        final paint = rows
            .where(
              (row) =>
                  row['stage'] == 'paint_counts' &&
                  row['worldRevision'] == published?['worldRevision'],
            )
            .lastOrNull;
        final geometry = rows
            .where(
              (row) =>
                  row['stage'] == 'geometry_cache' &&
                  row['worldRevision'] == published?['worldRevision'],
            )
            .lastOrNull;
        final readiness = rows
            .where(
              (row) =>
                  row['stage'] == 'ground_ready' &&
                  row['worldRevision'] == published?['worldRevision'],
            )
            .lastOrNull;
        final decoding = rows
            .where(
              (row) =>
                  row['stage'] == 'decode_timings' &&
                  row['worldRevision'] == published?['worldRevision'],
            )
            .lastOrNull;
        final retained = rows
            .where(
              (row) =>
                  row['stage'] == 'retained_counts' &&
                  row['worldRevision'] == published?['worldRevision'],
            )
            .lastOrNull;
        final targetDetails = rows
            .where(
              (row) =>
                  row['stage'] == 'confirm' || row['stage'] == 'station_placed',
            )
            .lastOrNull;
        String interval(String from, String to) {
          final a = rows.where((row) => row['stage'] == from).firstOrNull;
          final b = rows.where((row) => row['stage'] == to).firstOrNull;
          if (a == null || b == null) return '$from→$to=?';
          return '$from→$to=${((b['us'] as int) - (a['us'] as int)) / 1000}ms';
        }

        lines.add(
          '#${entry.key} $label$target · $result$elapsed · '
          'rev=${published?['worldRevision'] ?? '?'} · '
          'típus=${targetDetails?['type'] ?? targetDetails?['station'] ?? '?'} '
          'méret=${targetDetails?['extent'] ?? (action == 'place' ? 1 : '?')} · '
          'téma=${snapshot['theme'] ?? '?'} · '
          '${snapshot['board'] ?? '?'} ${snapshot['projection'] ?? '?'} '
          '${snapshot['shell'] ?? '?'} · '
          '${interval('pointer_up', 'begin')} · '
          '${interval('transaction_begin', 'transaction_end')} · '
          '${interval('published', 'notify_end')} · '
          'utak=${last['roads'] ?? '?'} állomások=${last['stations'] ?? '?'} '
          'látható cellák=${last['visibleCells'] ?? '?'} · '
          'asset=${asset ?? '?'} · '
          'kamera=${paint?['camera'] ?? '?'} zoom=${paint?['zoom'] ?? '?'} · '
          'geometria=${geometry?['result'] ?? '?'}:${geometry?['duration_us'] ?? '?'}us · '
          'részek+/-=${geometry?['addedFragments'] ?? '?'}/${geometry?['removedFragments'] ?? '?'} · '
          'képek+/-=${retained?['created'] ?? '?'}/${retained?['disposed'] ?? '?'} '
          'tartott=${retained?['retained'] ?? '?'} · '
          'cache=${readiness?['hits'] ?? '?'}/${readiness?['misses'] ?? '?'} '
          'várakozás=${readiness?['wait_us'] ?? '?'}us · '
          'sor=${decoding?['queue_us'] ?? '?'}us olvasás-max=${decoding?['read_us'] ?? '?'}us '
          'dekód-max=${decoding?['decode_us'] ?? '?'}us · '
          'elemek=${paint?['pieces_visited'] ?? '?'}/${paint?['pieces_visible'] ?? '?'} '
          'kívül beadott=${paint?['offscreen_drawn'] ?? '?'} '
          'képek=${paint?['pictures_attempted'] ?? '?'}/${paint?['pictures_drawn'] ?? '?'} '
          'részek=${paint?['fragments_visited'] ?? '?'}/${paint?['fragments_visible'] ?? '?'} '
          'part=${paint?['shore_visited'] ?? '?'} '
          'festés=${paint?['paint_us'] ?? '?'}us · UI/raszter=nem párosított',
        );
        continue;
      }
      lines.add(
        '$label$target · $result$assetError$elapsed$surfaceTime$stock$transaction',
      );
    }
    return lines;
  }

  ({List<String> lines, int omitted}) get _visibleRows {
    final rows = _allOperationLines();
    var omitted = _removedOperations;
    String output() =>
        'Hajnal R04 · $_shortSha · $_mode · kimaradt: $omitted\n$_frameSummary${rows.join('\n')}';
    while (utf8.encode(output()).length > 8192 && rows.isNotEmpty) {
      rows.removeAt(rows.length > 1 && _openingOperation != null ? 1 : 0);
      omitted++;
    }
    return (lines: List.unmodifiable(rows), omitted: omitted);
  }

  List<String> get operationLines => _visibleRows.lines;

  String get _mode => [
    environment['projection'],
    environment['board'],
    environment['shell'],
  ].whereType<String>().join(' · ');

  String get _shortSha {
    final sha = (_header['appSha'] ?? 'ismeretlen').toString();
    return sha.length <= 40 ? sha : sha.substring(0, 40);
  }

  String get shortReport {
    final snapshot = _visibleRows;
    return 'Hajnal R04 · $_shortSha · $_mode · kimaradt: ${snapshot.omitted}\n$_frameSummary${snapshot.lines.join('\n')}';
  }

  String get _frameSummary {
    if (!_lagCapture) return '';
    String distribution(String key) {
      final values = _frameSamples.map((s) => s[key]).whereType<int>().toList()
        ..sort();
      if (values.isEmpty) return 'n=0 median/p95=?';
      final middle = values.length ~/ 2;
      final median = values.length.isOdd
          ? values[middle]
          : (values[middle - 1] + values[middle]) / 2;
      return 'n=${values.length} median=${median}us p95=${values[(values.length * .95).ceil() - 1]}us';
    }

    return 'UI/raster unpaired · UI ${distribution('build_us')} · raster ${distribution('raster_us')} · frame-minta-kimaradt=$_frameSamplesDropped · vsync-keret=${_header['vsyncBudget_us'] ?? '?'}us\n';
  }

  void start(Map<String, Object?> header) {
    if (recording && !_automatic) return;
    _clock.start();
    for (final timer in _deadlines.values) {
      timer.cancel();
    }
    _deadlines.clear();
    _completed.clear();
    _automatic = false;
    _placementTrace = false;
    _lagCapture = false;
    _window?.cancel();
    _windowStopped = null;
    _frameSamples.clear();
    _frameSamplesDropped = 0;
    _frameLoss = null;
    _openingOperation = null;
    _removedOperations = 0;
    _captureId++;
    _frozenReport = null;
    _firstCaptureOp = _nextOp + 1;
    _capture.clear();
    _hud.clear();
    _operations.clear();
    _pointers.clear();
    _pending.clear();
    _inflight.clear();
    _releasedOp = null;
    _lastOperation = null;
    lastPlacedTarget = null;
    _dropped = 0;
    _hudDropped = 0;
    _operationDropped = 0;
    _operationDetailDropped = 0;
    _fullBoardReads = 0;
    _losses.clear();
    _lossesDropped = 0;
    _lossRange = null;
    _eventSequence = 0;
    _header = {
      ...header,
      'captureId': _captureId,
      'captureStarted_us': now,
      'environmentAtStart': Map.of(environment),
      'timeUnit': 'microseconds',
      'clock': 'application monotonic',
      'eventTimestamp':
          'callback/report arrival; start_us/end_us describe measured spans where supplied',
      'layoutProbe':
          'manual ancestor pass on active world widget updates; descendants may relayout as separate roots',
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
    if (!tracesAction(action)) return null;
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
    if (_lagCapture && !tracesAction(action)) return null;
    if (_placementTrace &&
        (!tracesAction(action) ||
            _releasedOp == null ||
            _pending[_releasedOp] != action)) {
      return null;
    }
    if (_automatic &&
        {
          'pan',
          'zoom',
          'select_target',
          'select_type',
          'rotate',
          'place',
        }.contains(action)) {
      for (final entry in _operations.entries.toList()) {
        if (entry.key == _releasedOp) continue;
        if (_completed.contains(entry.key)) continue;
        final previous = entry.value
            .where((row) => row['action'] != null)
            .lastOrNull?['action'];
        if ({
          'pan',
          'zoom',
          'select_target',
          'select_type',
          'rotate',
        }.contains(previous)) {
          event(
            'operation',
            'superseded',
            op: entry.key,
            data: {'result': 'felülírva'},
          );
        }
      }
    }
    final released = _releasedOp;
    final int op;
    final bool matched;
    if (released != null &&
        (_pending[released] == action ||
            (_pending[released] == 'board_select' &&
                (action == 'select_target' ||
                    action == 'select_placed' ||
                    action == 'photo_open')))) {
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
    if (_automatic) {
      if (action == 'open') _openingOperation = op;
      _deadlines[op]?.cancel();
      _deadlines[op] = Timer(const Duration(seconds: 10), () {
        if (!_completed.contains(op)) event('operation', 'timed_out', op: op);
      });
    }
    event(
      'handler',
      'begin',
      op: op,
      data: {
        'action': action,
        ...environment,
        if (!matched) 'pointer': 'unknown',
      },
    );
    return op;
  }

  void mark() {
    if (!recording) return;
    event('user', 'MARK BUG NOW', op: _lastOperation);
  }

  void stop() {
    if (!recording) return;
    _window?.cancel();
    for (final deadline in _deadlines.values) {
      deadline.cancel();
    }
    for (final entry in _pending.entries) {
      event(
        'input',
        'unfinished_or_rejected',
        op: entry.key,
        data: {'action': entry.value},
      );
    }
    for (final op in (_automatic ? _operations.keys : _inflight).toList()) {
      if (!_completed.contains(op)) {
        event(
          'capture',
          'cancelled',
          op: op,
          data: {'reason': 'capture_stopped_before_terminal'},
        );
      }
    }
    event('capture', 'stop');
    recording = false;

    frozen = true;
    _header['captureStopped_us'] = now;
    _pending.clear();
    _pointers.clear();
    _inflight.clear();
    _releasedOp = null;
    final stopped = _windowStopped;
    _windowStopped = null;
    stopped?.call();
    if (_lagCapture) _manualSnapshot = _reportSnapshot();
    notifyListeners();
  }

  void clearCapture() {
    if (recording) return;
    _capture.clear();
    _hud.clear();
    _operations.clear();
    _frozenReport = null;
    _header = {};
    _dropped = 0;
    frozen = false;
    notifyListeners();
  }

  void clearLive() {
    _live.clear();
    notifyListeners();
  }

  Map<String, Object?> _reportSnapshot() => {
    'header': _copyJson({
      ..._header,
      ...environment,
      'eventCount': _capture.length,
      'operationCount': _operations.length,
    }),
    'state': recording
        ? 'REC'
        : frozen
        ? 'FROZEN'
        : 'IDLE',
    'dropped': _dropped,
    'losses': [for (final row in _losses) Map.of(row)],
    'lossesDropped': _lossesDropped,
    'lossRange': _lossRange == null ? null : _copyJson(_lossRange),
    'hudDropped': _hudDropped,
    'operationSummariesDropped': _operationDropped,
    'operationDetailsDropped': _operationDetailDropped,
    'fullBoardReads': _fullBoardReads,
    '_operationRows': {
      for (final entry in _operations.entries)
        entry.key: [
          for (final row in entry.value) _copyJson(row) as Map<String, Object?>,
        ],
    },
    if (_lagCapture) 'humanSummary': _visibleRows.lines,
    'hudEvents': [for (final row in _hud) _copyJson(row)],
    'events': [for (final row in _capture) _copyJson(row)],
    if (_lagCapture)
      'unpairedFrames': [for (final row in _frameSamples) _copyJson(row)],
    if (_lagCapture) 'unpairedFramesDropped': _frameSamplesDropped,
    if (_lagCapture)
      'unpairedFrameLoss': _frameLoss == null ? null : Map.of(_frameLoss!),
  };

  /// Preserved for synchronous callers; the console uses [exportReport].
  String get report {
    _reportSerializations++;
    return _serializeReport(_reportSnapshot());
  }

  /// Freeze the input before dispatching; the recorder can continue safely.
  Future<String> exportReport({bool manualOnly = false}) {
    if (manualOnly) {
      final snapshot = manualRecording ? _reportSnapshot() : _manualSnapshot;
      if (snapshot == null) {
        return Future.value(
          'Hajnal Ösvény schema=2 · Nincs kézi felvétel. Indíts 20 mp mérést.',
        );
      }
      _reportSerializations++;
      return compute(_serializeManualReport, snapshot);
    }
    if (frozen && _frozenReport != null) return _frozenReport!;
    final snapshot = _reportSnapshot();
    _reportSerializations++;
    final result = compute(_serializeReport, snapshot);
    if (frozen) _frozenReport = result;
    return result;
  }

  @override
  void dispose() {
    if (recording) stop();
    _window?.cancel();
    _publish?.cancel();
    for (final timer in _deadlines.values) {
      timer.cancel();
    }
    super.dispose();
  }
}

Object? _copyJson(Object? value) {
  if (value is List<int>) return List<int>.of(value);
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key as String: _copyJson(entry.value),
    };
  }
  if (value is Iterable) return [for (final item in value) _copyJson(item)];
  return value;
}

String _serializeReport(Map<String, Object?> snapshot) {
  final groups =
      snapshot.remove('_operationRows') as Map<int, List<Map<String, Object?>>>;
  final output = <String, Object?>{};
  for (final entry in snapshot.entries) {
    if (entry.key == 'hudEvents') {
      output['operations'] = _operationSummaries(groups);
    }
    output[entry.key] = entry.value;
  }
  return const JsonEncoder.withIndent('  ').convert(output);
}

String _serializeManualReport(Map<String, Object?> snapshot) {
  const limit = 256 * 1024, reserve = 64 * 1024;
  final groups =
      snapshot['_operationRows'] as Map<int, List<Map<String, Object?>>>;
  final header = snapshot['header'] as Map;
  final output = StringBuffer();
  var bytes = 0, omitted = 0;
  final ranges = <String, Map<String, Object?>>{};
  Map<String, Object?>? overflow;
  void loseRange(Map<String, Object?> loss) {
    overflow ??= {'first': loss};
    overflow!['last'] = loss;
  }

  void append(String line, {Map? row}) {
    final size = utf8.encode(line).length + 1;
    if (bytes + size <= limit - reserve) {
      output.writeln(line);
      bytes += size;
      return;
    }
    omitted++;
    final key = '${row?['op'] ?? 'unpaired/header'}';
    if (!ranges.containsKey(key) && ranges.length == 256) {
      loseRange(ranges.remove(ranges.keys.first)!);
    }
    final loss = ranges.putIfAbsent(
      key,
      () => {
        'op': row?['op'],
        'firstStage': row?['stage'],
        'firstSequence': row?['seq'],
        'firstFrame': row?['frameNumber'],
        'count': 0,
      },
    );
    loss['lastStage'] = row?['stage'];
    loss['lastSequence'] = row?['seq'];
    loss['lastFrame'] = row?['frameNumber'];
    loss['count'] = (loss['count'] as int) + 1;
  }

  append(
    'Hajnal Ösvény schema=2 capture=${header['captureId']} state=${snapshot['state']} sha=${header['appSha']} mode=${header['buildMode']}',
  );
  append('header ${jsonEncode(header)}');
  append(
    'UI/raster unpaired · engine epochs are separate; physical display unknown',
  );
  append('engineStats ${jsonEncode(_engineStats(snapshot))}');
  for (final line in snapshot['humanSummary'] as List? ?? const []) {
    append(line as String, row: {'stage': 'human_summary'});
  }
  append(
    'losses ${jsonEncode({'events': snapshot['dropped'], 'operations': snapshot['operationSummariesDropped'], 'details': snapshot['operationDetailsDropped'], 'identified': snapshot['losses'], 'olderLossRange': snapshot['lossRange'], 'lossesDropped': snapshot['lossesDropped']})}',
  );
  for (final summary in _operationSummaries(groups)) {
    append(
      'summary ${jsonEncode(Map.of(summary)..remove('stages'))}',
      row: {'op': summary['op'], 'stage': 'summary'},
    );
  }
  for (final row in snapshot['events'] as List) {
    append('event ${jsonEncode(row)}', row: row as Map);
  }
  for (final row in snapshot['unpairedFrames'] as List? ?? const []) {
    append(
      'engineFrame ${jsonEncode(row)}',
      row: {...row as Map, 'stage': 'engine_frame'},
    );
  }
  String trailer() =>
      'export_limit bytes=$limit omitted=$omitted omitted_ranges=${jsonEncode(ranges.values.toList())} older_omitted_range=${jsonEncode(overflow)} engineDropped=${snapshot['unpairedFramesDropped'] ?? 0} engineLoss=${jsonEncode(snapshot['unpairedFrameLoss'])}';
  var tail = trailer();
  while (utf8.encode(tail).length + 1 > reserve && ranges.isNotEmpty) {
    loseRange(ranges.remove(ranges.keys.first)!);
    tail = trailer();
  }
  output.writeln(tail);
  return output.toString();
}

Map<String, Object?> _engineStats(Map<String, Object?> snapshot) {
  final frames = snapshot['unpairedFrames'] as List? ?? const [];
  final header = snapshot['header'] as Map;
  final budget = header['vsyncBudget_us'] as num?;
  Map<String, Object?> distribution(String key) {
    final values = frames.map((f) => (f as Map)[key]).whereType<num>().toList()
      ..sort();
    final n = values.length;
    return {
      'n': n,
      'median_us': n == 0 ? null : (values[(n - 1) ~/ 2] + values[n ~/ 2]) / 2,
      'p95_us': n == 0 ? null : values[(n * .95).ceil() - 1],
      'overBudget': budget == null
          ? null
          : values.where((v) => v > budget).length,
    };
  }

  return {
    'pairing': 'unpaired',
    'budget_us': budget,
    'ui': distribution('build_us'),
    'raster': distribution('raster_us'),
  };
}

const _terminalStages = {
  'draw_submitted',
  'outside_view',
  'empty_board',
  'rejected',
  'pointer_cancel',
  'timed_out',
  'superseded',
  'cancelled',
  'scroll_frame_submitted',
  'asset_error',
  'image_content_submit',
};

const _photoResults = <String, String>{
  'image_content_submit': 'content_draw_submitted',
  'image_presented': 'presented',
  'image_error': 'image_error',
  'closed_before_presented': 'closed_before_presented',
  'map_usable': 'map_usable',
  'map_frame_unknown': 'map_frame_unknown',
  'route_error': 'route_error',
};

Map<String, Object?>? _terminalRow(List<Map<String, Object?>> rows) =>
    rows.where((r) => _terminalStages.contains(r['stage'])).lastOrNull ??
    rows
        .where(
          (r) =>
              r['source'] == 'photo' && _photoResults.containsKey(r['stage']),
        )
        .lastOrNull;

List<Map<String, Object?>> _operationSummaries(
  Map<int, List<Map<String, Object?>>> groups,
) {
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

  Object? lastValue(List<Map<String, Object?>> rows, String key) =>
      rows.where((row) => row[key] != null).lastOrNull?[key];

  int? publishedToBoard(List<Map<String, Object?>> rows) {
    final published = rows.where((r) => r['stage'] == 'published').lastOrNull;
    if (published == null) return null;
    const revisions = ['worldRevision', 'cameraRevision', 'editRevision'];
    if (revisions.any((key) => published[key] is! int)) return null;
    for (final row in rows) {
      if (row['stage'] == 'frame_begin' &&
          (row['us'] as int) >= (published['us'] as int) &&
          revisions.every((key) => row[key] == published[key])) {
        return (row['us'] as int) - (published['us'] as int);
      }
    }
    return null;
  }

  Object result(List<Map<String, Object?>> rows) {
    final terminal = _terminalRow(rows);
    if (terminal != null && _terminalStages.contains(terminal['stage'])) {
      return terminal['result'] ?? terminal['stage']!;
    }
    for (final row in rows) {
      if (row['source'] == 'photo') {
        final photoResult = _photoResults[row['stage']];
        if (photoResult != null) return photoResult;
      }
    }
    final explicit = lastValue(rows, 'result');
    if (explicit != null) return explicit;
    if (rows.any((row) => row['stage'] == 'pointer_cancel')) return 'cancelled';
    if (rows.any((row) => row['stage'] == 'rejected')) return 'rejected';
    if (rows.any(
      (row) => row['stage'] == 'published' || row['stage'] == 'applied',
    )) {
      return 'applied';
    }
    return 'unknown_or_unfinished';
  }

  Map<String, Object?>? worldPaint(List<Map<String, Object?>> rows) {
    final applied = rows
        .where(
          (r) =>
              r['stage'] == 'applied' ||
              r['stage'] == 'published' ||
              r['stage'] == 'load_end',
        )
        .lastOrNull;
    if (applied == null) return null;
    final placed = rows.where((r) => r['stage'] == 'confirm').firstOrNull;
    for (final paint in rows) {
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
        'input_action': entry.value.firstWhere(
          (row) => row['action'] != null,
          orElse: () => {},
        )['action'],
        'action':
            entry.value
                .where((r) => r['stage'] == 'begin')
                .lastOrNull?['action'] ??
            entry.value.firstWhere(
              (row) => row['action'] != null,
              orElse: () => {},
            )['action'] ??
            'unknown',
        'result': result(entry.value),
        'worldRevision': lastValue(entry.value, 'worldRevision'),
        'cameraRevision': lastValue(entry.value, 'cameraRevision'),
        'editRevision': lastValue(entry.value, 'editRevision'),
        'asset': lastValue(entry.value, 'asset'),
        'cache': lastValue(entry.value, 'cache'),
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
        'frame_wait_us': elapsed(
          entry.value,
          'frame_requested',
          'next_frame_begin',
        ),
        'publish_to_board_us': publishedToBoard(entry.value),
        'board_frame_us': entry.value
            .where((r) => r['stage'] == 'frame_capture')
            .lastOrNull?['duration_us'],
        'board_widget_build_us': entry.value
            .where((r) => r['stage'] == 'board_widget_build')
            .lastOrNull?['duration_us'],
        'child_layout_us': entry.value
            .where((r) => r['stage'] == 'world_boundary_child_layout')
            .map((r) => r['duration_us'])
            .whereType<int>()
            .fold<int>(0, (a, b) => a + b),
        'surface_us': entry.value
            .where((r) => r['stage'] == 'retained_counts')
            .map((r) => r['surface_us'])
            .whereType<int>()
            .fold<int>(0, (a, b) => a + b),
        'paint_us': entry.value
            .where((r) => r['stage'] == 'paint_counts')
            .lastOrNull?['paint_us'],
        'route_to_image_us': elapsed(
          entry.value,
          'route_start',
          'image_presented',
        ),
        'panel_open_to_first_frame_us': elapsed(
          entry.value,
          'begin',
          'first_usable_frame',
        ),
        'close_to_map_usable_us': elapsed(
          entry.value,
          'close_started',
          'map_usable',
        ),
        'close_to_map_frame_unknown_us': elapsed(
          entry.value,
          'close_started',
          'map_frame_unknown',
        ),
        'hud_visibility': stamp(entry.value, 'hud_boundary') == null
            ? 'unknown'
            : 'painted',
        'hud_paint_us': stamp(entry.value, 'hud_boundary'),
        'world_paint_pairing': worldPaint(entry.value) == null
            ? 'unknown_or_coalesced'
            : 'matching_boundary_revision',
        'world_paint_us': worldPaint(entry.value)?['us'],
        'raster_pairing': 'unknown',
        'terminal_stage': _terminalRow(entry.value)?['stage'],
        'physical_display_time': 'unknown',
        'stages': [for (final row in entry.value) row['stage']],
      },
  ];
}
