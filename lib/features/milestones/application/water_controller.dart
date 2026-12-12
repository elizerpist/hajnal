import 'dart:async';
import 'package:flutter/foundation.dart';
import '../domain/forest_choice.dart';
import '../domain/path_rules.dart';
import '../domain/milestone_definition.dart';
import '../domain/water_board.dart';
import 'water_board_store.dart';
import 'board_diagnostics.dart';

class WaterController extends ChangeNotifier {
  static const _cameraMin = -(WaterBoard.viewSize ~/ 2);
  static const _cameraMax = WaterBoard.size - ((WaterBoard.viewSize + 1) ~/ 2);
  WaterController(this._store, {this.diagnostics, int? openingOperation}) {
    unawaited(_enqueue(() async {}, diagnosticOp: openingOperation));
  }
  final WaterBoardStore _store;
  BoardDiagnostics? diagnostics;
  Map<String, Object?> diagnosticState() => {
    'origin': [_origin.column, _origin.row],
    'zoom': zoom,
    'cameraRevision': _cameraChanges.value,
    'editRevision': _editRevision,
    'worldRevision': _state?.revision,
    'perspective': _state?.perspective,
    'extended': _state?.extended,
    'cardsEnabled': _state?.showStationCards,
    'roads': _state?.tiles.length,
    'stations': _state?.stations.length,
    'target': _target == null ? null : [_target!.column, _target!.row],
    'selected': _selected.name,
    'selectedStock': _state?.counts[_selected],
  };
  Future<void> _pending = Future.value();
  bool _closed = false;
  bool _saving = false;
  WaterState? _state;
  String? _message;
  TileType _selected = TileType.straight;
  Cell? _target;
  int _turns = 0;
  int _editRevision = 0;
  int _cinemaSize = 1;
  int _dockSize = 1;
  final Map<String, int> _stationSizes = {};
  PlacedSelection? _placedSelection;
  int? _selectionRevision;
  WaterState? _rulesState;
  bool _rulesIncompatible = false;
  Map<Cell, Map<TileType, List<int>>> _rulesTargets = const {};
  final Map<String, bool> _rulesArrivals = {};
  Cell? _previewRulesCell;
  TileType? _previewRulesType;
  int? _previewRulesTurns;
  bool? _previewRulesClose, _previewRulesArrives;
  Cell _origin = const Cell(3, 3);
  final ValueNotifier<int> _rewardChanges = ValueNotifier(0);
  ValueListenable<int> get rewardChanges => _rewardChanges;
  final ValueNotifier<int> _cameraChanges = ValueNotifier(0);
  ValueListenable<int> get cameraChanges => _cameraChanges;
  void _cameraChanged({int? diagnosticOp}) {
    final trace = diagnosticOp == null ? null : diagnostics;
    trace?.event('camera', 'notifier_begin', op: diagnosticOp);
    _cameraChanges.value++;
    trace?.event('camera', 'notifier_end', op: diagnosticOp);
  }

  int _zoomIndex = 2;
  static const zoomLevels = [0.5, 0.75, 1.0, 1.5, 2.0];
  double get zoom => zoomLevels[_zoomIndex];
  bool get canZoomIn => _zoomIndex < zoomLevels.length - 1;
  bool get canZoomOut => _zoomIndex > 0;
  void zoomIn() {
    final trace = diagnostics?.tracesAction('zoom') == true
        ? diagnostics
        : null;
    final op = trace?.accept('zoom');
    if (!canZoomIn) {
      trace?.event('camera', 'rejected', op: op);
      return;
    }
    trace?.event('camera', 'before', op: op, data: diagnosticState());
    _zoomIndex++;
    _cameraChanged(diagnosticOp: op);
    trace?.event('camera', 'applied', op: op, data: diagnosticState());
  }

  void zoomOut() {
    final trace = diagnostics?.tracesAction('zoom') == true
        ? diagnostics
        : null;
    final op = trace?.accept('zoom');
    if (!canZoomOut) {
      trace?.event('camera', 'rejected', op: op);
      return;
    }
    trace?.event('camera', 'before', op: op, data: diagnosticState());
    _zoomIndex--;
    _cameraChanged(diagnosticOp: op);
    trace?.event('camera', 'applied', op: op, data: diagnosticState());
  }

  Cell get origin => _origin;
  Cell Function(StationFocusData, Cell)? stationFocusResolver;

  Iterable<StationGate> _usableFocusGates(StationFootprint station) sync* {
    final state = _state;
    for (final gate in station.gates) {
      final neighbor = gate.neighbor;
      if (neighbor.column < 0 ||
          neighbor.column >= WaterBoard.size ||
          neighbor.row < 0 ||
          neighbor.row >= WaterBoard.size) {
        continue;
      }
      final road = state?.roadOwners[neighbor];
      if (road != null &&
          (PathRules.mask(road.type, road.turns) &
                  (1 << ((gate.side + 2) % 4))) ==
              0) {
        continue;
      }
      final other = state?.stationOwners[neighbor];
      if (other != null &&
          !StationFootprint(
            other.anchor,
            other.size,
            key: other.key,
          ).gates.any((otherGate) => otherGate.neighbor == gate.cell)) {
        continue;
      }
      yield gate;
    }
  }

  bool Function(Cell origin, Cell cell)? cameraVisibilityResolver;
  bool visible(Cell cell) {
    final resolver = cameraVisibilityResolver;
    if (zoom < 1 && resolver != null) return resolver(_origin, cell);
    final half = WaterBoard.viewSize / (2 * zoom);
    final centerX = _origin.column + 3.5;
    final centerY = _origin.row + 3.5;
    return cell.column + 1 > centerX - half &&
        cell.column < centerX + half &&
        cell.row + 1 > centerY - half &&
        cell.row < centerY + half;
  }

  Cell? Function(Cell origin, int dx, int dy)? cameraMoveResolver;
  bool canMove(int dx, int dy) {
    final resolver = cameraMoveResolver;
    if (zoom < 1 && resolver != null) return resolver(_origin, dx, dy) != null;
    const minimum = _cameraMin;
    const maximum = _cameraMax;
    return (_origin.column + dx).clamp(minimum, maximum) != _origin.column ||
        (_origin.row + dy).clamp(minimum, maximum) != _origin.row;
  }

  void move(int dx, int dy) {
    final trace = diagnostics?.tracesAction('pan') == true ? diagnostics : null;
    final op = trace?.accept('pan');
    if (!canMove(dx, dy)) {
      trace?.event('camera', 'rejected', op: op);
      return;
    }
    trace?.event(
      'camera',
      'before',
      op: op,
      data: {...diagnosticState(), 'dx': dx, 'dy': dy},
    );
    _origin = zoom < 1 && cameraMoveResolver != null
        ? cameraMoveResolver!(_origin, dx, dy)!
        : Cell(
            (_origin.column + dx).clamp(_cameraMin, _cameraMax),
            (_origin.row + dy).clamp(_cameraMin, _cameraMax),
          );
    _cameraChanged(diagnosticOp: op);
    trace?.event('camera', 'applied', op: op, data: diagnosticState());
  }

  void showCell(Cell cell) {
    if (zoom < 1 && cameraVisibilityResolver != null) {
      if (!visible(cell)) {
        _origin = Cell(
          (cell.column - 3).clamp(_cameraMin, _cameraMax),
          (cell.row - 3).clamp(_cameraMin, _cameraMax),
        );
        _cameraChanged();
      }
      return;
    }
    final half = WaterBoard.viewSize / (2 * zoom);
    _origin = Cell(
      _origin.column.clamp(
        (cell.column + 1 - 3.5 - half).ceil().clamp(_cameraMin, _cameraMax),
        (cell.column - 3.5 + half).floor().clamp(_cameraMin, _cameraMax),
      ),
      _origin.row.clamp(
        (cell.row + 1 - 3.5 - half).ceil().clamp(_cameraMin, _cameraMax),
        (cell.row - 3.5 + half).floor().clamp(_cameraMin, _cameraMax),
      ),
    );
    _cameraChanged();
  }

  void showFootprint(Cell cell, int size, {String key = 'garden_cinema'}) {
    final resolver = stationFocusResolver;
    if (resolver != null) {
      final station = StationFootprint(cell, size, key: key);
      int distance(Cell end) {
        final dx = end.column < cell.column
            ? cell.column - end.column
            : (end.column - (cell.column + size - 1)).clamp(0, WaterBoard.size);
        final dy = end.row < cell.row
            ? cell.row - end.row
            : (end.row - (cell.row + size - 1)).clamp(0, WaterBoard.size);
        return dx + dy;
      }

      final nearby = geometricTargets.keys
          .where((end) => distance(end) <= 3)
          .toList();
      if (nearby.isNotEmpty) {
        final closest = nearby.map(distance).reduce((a, b) => a < b ? a : b);
        nearby.removeWhere((end) => distance(end) != closest);
      }
      _origin = resolver(
        StationFocusData(
          station.anchor,
          station.size,
          _usableFocusGates(
            station,
          ).map((gate) => StationGateView(gate.cell, gate.neighbor, gate.side)),
          nearbyEndpoints: nearby,
        ),
        _origin,
      );
    } else {
      final centerX = cell.column + size / 2;
      final centerY = cell.row + size / 2;
      _origin = Cell(
        (centerX - 3.5).round().clamp(_cameraMin, _cameraMax),
        (centerY - 3.5).round().clamp(_cameraMin, _cameraMax),
      );
    }
    _cameraChanged();
  }

  List<CinemaFootprint> get _stations => [
    for (final station in _state?.stations.values ?? <StationState>[])
      CinemaFootprint(station.anchor, station.size, key: station.key),
  ];
  Set<Cell> get stationClearance {
    final stations = _stations;
    return {
      for (final station in stations) ...station.cells,
      for (final station in stations)
        for (final gate in station.gates) gate.neighbor,
    };
  }

  int get cinemaSize => stationSize(gardenCinema.key);
  int stationSize(String key) =>
      _state?.stations[key]?.size ??
      _stationSizes[key] ??
      (key == moonDock.key ? _dockSize : _cinemaSize);
  WaterState? _stationFitState;
  final Map<String, Map<int, StationSizeAvailability>> _stationFits = {};
  StationDeploymentResult? _lastStationDeployment;
  StationDeploymentResult? get lastStationDeployment => _lastStationDeployment;

  Map<int, StationSizeAvailability> stationAvailability(String key) {
    final state = _state;
    final definition = stationDefinitions[key];
    if (state == null || definition == null) return const {};
    if (_stationFitState == null ||
        !_sameRules(_stationFitState!, state) ||
        _stationFitState!.legacyRecoveryRequired !=
            state.legacyRecoveryRequired) {
      _stationFits.clear();
    }
    _stationFitState = state;
    return _stationFits.putIfAbsent(
      key,
      () => state.legacyRecoveryRequired
          ? Map.unmodifiable({
              for (final size in definition.allowedSizes)
                size: StationSizeAvailability(
                  size: size,
                  freeCells: 0,
                  failure: StationDeploymentFailure.recoveryRequired,
                ),
            })
          : PathRules.stationAvailability(
              state.tiles,
              milestone: definition,
              stations: _stations,
            ),
    );
  }

  String stationSizeStatus(String key, int size) =>
      switch (stationAvailability(key)[size]?.failure) {
        null => 'Elfér',
        StationDeploymentFailure.boardFull => 'Tele a pálya',
        StationDeploymentFailure.noFootprint => 'Nem fér el',
        StationDeploymentFailure.noCompatiblePort => 'Kapuhiba',
        StationDeploymentFailure.missingRoot => 'Kilátó kell',
        StationDeploymentFailure.recoveryRequired ||
        StationDeploymentFailure.invalidGeometry => 'Helyreállítás',
        _ => 'Nem elérhető',
      };

  String _deploymentMessage(
    String key,
    int size,
    StationDeploymentFailure? failure,
  ) {
    final name = stationDefinitions[key]?.label ?? key;
    return switch (failure) {
      StationDeploymentFailure.boardFull =>
        'A pálya minden játszható cellája foglalt.',
      StationDeploymentFailure.noFootprint =>
        'A $name számára nincs összefüggő $size×$size hely. Válassz az elférő méretek közül.',
      StationDeploymentFailure.noCompatiblePort =>
        'A $name számára van szabad $size×$size hely, de az útportok nem illeszthetők.',
      StationDeploymentFailure.missingRoot => 'Előbb helyezd el a Kilátót.',
      StationDeploymentFailure.recoveryRequired ||
      StationDeploymentFailure.invalidGeometry =>
        'A pályát előbb helyre kell állítani.',
      StationDeploymentFailure.staleRevision =>
        'A pálya megváltozott. Válassz újra.',
      StationDeploymentFailure.invalidSize =>
        'A $name számára érvénytelen a $size×$size méret.',
      StationDeploymentFailure.unknownStation => 'Ismeretlen állomás.',
      StationDeploymentFailure.busy => 'A pálya mentése folyamatban van.',
      null => 'A $name lerakása most nem sikerült.',
    };
  }

  bool get canOpenCinema => canOpenStation(gardenCinema.key);
  bool canOpenStation(String key) {
    final station = _state?.stations[key];
    if (key == lookoutStation.key) return station != null;
    final reward = stationDefinitions[key]?.rewardKey;
    if (station == null ||
        reward == null ||
        !station.reached ||
        !_state!.earnedRewards.contains(reward)) {
      return false;
    }
    _ensureRules();
    return _rulesArrivals.putIfAbsent(
      key,
      () => PathRules.arrives(
        _state!.tiles,
        station.anchor,
        cinemaSize: station.size,
        stations: _stations,
      ),
    );
  }

  bool _sameRules(WaterState a, WaterState b) {
    if (a.tiles.length != b.tiles.length ||
        a.stations.length != b.stations.length) {
      return false;
    }
    for (var i = 0; i < a.tiles.length; i++) {
      final x = a.tiles[i], y = b.tiles[i];
      if (x.column != y.column ||
          x.row != y.row ||
          x.type != y.type ||
          x.turns != y.turns) {
        return false;
      }
    }
    for (final entry in a.stations.entries) {
      final other = b.stations[entry.key];
      if (other == null ||
          entry.value.anchor != other.anchor ||
          entry.value.size != other.size) {
        return false;
      }
    }
    return true;
  }

  void _ensureRules() {
    final state = _state;
    if (state == null) {
      _rulesState = null;
      _rulesIncompatible = false;
      _rulesTargets = const {};
      _rulesArrivals.clear();
      return;
    }
    final same =
        _rulesState != null &&
        _rulesState!.legacyRecoveryRequired == state.legacyRecoveryRequired &&
        _sameRules(_rulesState!, state);
    if (!same) {
      _rulesIncompatible = state.legacyRecoveryRequired;
      _rulesArrivals.clear();
      _previewRulesClose = null;
      _previewRulesArrives = null;
      _rulesTargets = _rulesIncompatible
          ? const {}
          : PathRules.allTargets(state.tiles, stations: _stations);
    }
    _rulesState = state;
  }

  void _ensurePreviewRules() {
    _ensureRules();
    if (_previewRulesCell != _target ||
        _previewRulesType != _selected ||
        _previewRulesTurns != _turns) {
      _previewRulesCell = _target;
      _previewRulesType = _selected;
      _previewRulesTurns = _turns;
      _previewRulesClose = null;
      _previewRulesArrives = null;
    }
  }

  void toggleCinemaSize() => toggleStationSize(gardenCinema.key);
  void toggleStationSize(String key) {
    if (_state?.stations.containsKey(key) == true || _saving) return;
    if (key == gardenCinema.key) {
      _cinemaSize = _cinemaSize == 1 ? 2 : 1;
    } else if (key == moonDock.key) {
      _dockSize = _dockSize == 1 ? 2 : 1;
    } else {
      if (!stationDefinitions.containsKey(key)) return;
      _stationSizes[key] = stationSize(key) == 1 ? 2 : 1;
    }
    notifyListeners();
  }

  Future<void> togglePerspective() {
    return _enqueue(() async {
      final current = await _loadAuthoritative();
      await _store.setPerspective(!current.perspective);
    });
  }

  Future<void> toggleTileEngine() => _enqueue(() async {
    final store = _store;
    if (store is MultiStationWaterBoardStore) {
      final current = await _loadAuthoritative();
      await store.setTileEngine(!current.extended);
    }
  });

  WaterState? get state => _state;
  String? get message => _message;
  String get cinemaAsset => gardenCinema.asset;
  String get rewardAsset => gardenCinema.rewardAsset;
  int get boardSize => WaterBoard.viewSize;
  static final _stationNames = Map<String, String>.unmodifiable({
    for (final entry in stationDefinitions.entries)
      entry.key: entry.value.label,
  });
  Map<String, String> get stationNames => _stationNames;
  List<MilestoneMedia> stationMedia(String key) =>
      stationDefinitions[key]?.media ?? const [];
  List<int> stationAllowedSizes(String key) =>
      stationDefinitions[key]?.allowedSizes ?? const [];
  PlacedSelection? get placedSelection => _placedSelection;
  bool get fullyClosed {
    _ensureRules();
    if (_state == null || _rulesIncompatible) return false;
    return _rulesTargets.isEmpty;
  }

  TileType get selected => _selected;
  Cell? get target => _target;
  int get turns => _turns;
  ForestChoice? get previewChoice =>
      _state == null || _target == null || !_previewValid
      ? null
      : ForestChoice.placement(
          _state!.boardSeed,
          _state!.placementSerial + 1,
          _target!.column,
          _target!.row,
          _selected,
        );
  bool get saving => _saving;
  bool get incompatible {
    _ensureRules();
    return _rulesIncompatible;
  }

  Map<Cell, List<int>> get targets {
    _ensureRules();
    return {
      for (final entry in _rulesTargets.entries)
        if (entry.value.containsKey(_selected))
          entry.key: entry.value[_selected]!,
    };
  }

  /// Every legal endpoint, independent of the selected type and inventory.
  Map<Cell, List<int>> get geometricTargets {
    _ensureRules();
    return {
      for (final entry in _rulesTargets.entries)
        entry.key: entry.value[_selected] ?? const [],
    };
  }

  bool targetHasStock(Cell cell) {
    return availableTypesAt(cell).isNotEmpty;
  }

  Set<TileType> availableTypesAt(Cell cell) {
    _ensureRules();
    return {
      for (final type in _rulesTargets[cell]?.keys ?? const <TileType>[])
        if ((_state?.counts[type] ?? 0) > 0) type,
    };
  }

  bool get canRotate => (targets[_target]?.length ?? 0) > 1;
  bool get canPlace => !_saving && _previewValid;
  bool get _previewValid =>
      _target != null &&
      (_state?.counts[_selected] ?? 0) > 0 &&
      (targets[_target]?.contains(_turns) ?? false);
  bool get closes {
    if (!_previewValid) return false;
    _ensurePreviewRules();
    return _previewRulesClose ??= PathRules.closes(
      _state!.tiles,
      WaterTile(_target!.column, _target!.row, _selected, _turns),
      stations: _stations,
    );
  }

  bool get previewReachesCinema {
    if (!_previewValid || _state!.cinema == null || _state!.reached) {
      return false;
    }
    _ensurePreviewRules();
    return _previewRulesArrives ??= PathRules.arrives(
      [
        ..._state!.tiles,
        WaterTile(_target!.column, _target!.row, _selected, _turns),
      ],
      _state!.cinema!,
      cinemaSize: _state!.cinemaSize,
      stations: _stations,
    );
  }

  Future<WaterState> _loadAuthoritative() {
    final trace = diagnostics?.measuring == true ? diagnostics : null;
    return trace == null
        ? _store.load()
        : trace.trace(BoardDiagnostics.currentOperation, _store.load);
  }

  Future<void> _enqueue(
    Future<void> Function() operation, {
    void Function()? afterLoad,
    int? diagnosticOp,
  }) {
    final trace = diagnostics?.measuring == true ? diagnostics : null;
    if (diagnosticOp != null) trace?.event('queue', 'queued', op: diagnosticOp);
    final next = _pending.then((_) async {
      if (diagnosticOp != null) {
        trace?.event('queue', 'execution_begin', op: diagnosticOp);
      }
      try {
        if (diagnosticOp != null && trace != null) {
          await trace.trace(diagnosticOp, operation);
        } else {
          await operation();
        }
      } catch (_) {
        _message = 'Nem sikerült menteni. Próbáld újra.';
      }
      try {
        if (diagnosticOp != null) {
          trace?.event('store', 'load_begin', op: diagnosticOp);
        }
        _state = await _loadAuthoritative();
        if (diagnosticOp != null) {
          trace?.event(
            'store',
            'load_end',
            op: diagnosticOp,
            data: diagnosticState(),
          );
        }
        if (_selectionRevision != null &&
            _state!.revision != _selectionRevision) {
          _placedSelection = null;
          _selectionRevision = null;
        }
        if (_target != null && !geometricTargets.containsKey(_target)) {
          _target = null;
        }
        afterLoad?.call();
      } catch (_) {
        _message = 'Nem sikerült betölteni a táblát. Próbáld újra.';
      }
      _saving = false;
      if (!_closed) {
        if (diagnosticOp != null) {
          trace?.event('controller', 'notify_begin', op: diagnosticOp);
        }
        notifyListeners();
        if (diagnosticOp != null) {
          trace?.event('controller', 'notify_end', op: diagnosticOp);
        }
      }
    });
    _pending = next;
    return next;
  }

  Future<void> refresh() => _enqueue(() async {
    _message = null;
  });
  Future<void> add([TileType? type]) {
    final trace = diagnostics?.tracesAction('add_stock') == true
        ? diagnostics
        : null;
    final op = trace?.accept('add_stock');
    final chosen = type ?? _selected;
    trace?.event(
      'controller',
      'stock_requested',
      op: op,
      data: {'type': chosen.name, 'before': _state?.counts[chosen]},
    );
    final tiles = _state?.tiles;
    final first =
        tiles != null &&
        tiles.isEmpty &&
        _state!.counts.values.every((n) => n == 0);
    return _enqueue(() async {
      await _store.add(chosen);
      trace?.event('store', 'stock_saved', op: op, data: {'type': chosen.name});
      _message = null;
      if (first) {
        final options = PathRules.targets(tiles, chosen, stations: _stations);
        if (chosen == _selected && options.length == 1) {
          _target = options.keys.single;
          _turns = options.values.single.first;
        }
      }
    }, diagnosticOp: op);
  }

  void selectType(TileType type) {
    final trace = diagnostics?.tracesAction('select_type') == true
        ? diagnostics
        : null;
    final op = trace?.accept('select_type');
    if (_saving) {
      trace?.event('controller', 'rejected', op: op);
      return;
    }
    trace?.event('controller', 'before', op: op, data: diagnosticState());
    _placedSelection = null;
    _selectionRevision = null;
    _selected = type;
    final available = targets[_target];
    if (available == null || (_state?.counts[type] ?? 0) == 0) {
      _turns = 0;
    } else {
      _turns = available.first;
    }
    _message = null;
    if (_target == null &&
        (_state?.counts[type] ?? 0) > 0 &&
        targets.length == 1) {
      _target = targets.keys.single;
      _turns = targets.values.single.first;
    }
    _editRevision++;
    notifyListeners();
    trace?.event('controller', 'applied', op: op, data: diagnosticState());
  }

  void select(Cell cell) {
    final trace = diagnostics?.tracesAction('select_target') == true
        ? diagnostics
        : null;
    final op = trace?.accept('select_target');
    trace?.event('controller', 'before', op: op, data: diagnosticState());
    _ensureRules();
    final types = _rulesTargets[cell];
    if (types == null || _saving) {
      trace?.event('controller', 'rejected', op: op);
      return;
    }
    final available = availableTypesAt(cell);
    if (available.isEmpty) {
      trace?.event('controller', 'rejected', op: op);
      return;
    }
    final oldType = _selected;
    if (!available.contains(_selected) && available.length == 1) {
      _selected = available.single;
    }
    final options = types[_selected];
    if (_target != cell || oldType != _selected) {
      _target = cell;
      _turns = options?.first ?? 0;
    }
    _placedSelection = null;
    _selectionRevision = null;
    _message = null;
    _editRevision++;
    notifyListeners();
    trace?.event('controller', 'applied', op: op, data: diagnosticState());
  }

  void selectAt(double x, double y, double side) {
    final cell = WaterBoard.cellAt(x, y, side, origin: _origin);
    if (cell != null) select(cell);
  }

  void rotate() {
    final trace = diagnostics?.tracesAction('rotate') == true
        ? diagnostics
        : null;
    final op = trace?.accept('rotate');
    trace?.event('controller', 'before', op: op, data: diagnosticState());
    final options = targets[_target];
    if (options == null || options.length < 2 || _saving) {
      trace?.event('controller', 'rejected', op: op);
      return;
    }
    _turns = options[(options.indexOf(_turns) + 1) % options.length];
    _editRevision++;
    notifyListeners();
    trace?.event('controller', 'applied', op: op, data: diagnosticState());
  }

  Future<void> confirm() {
    final trace = diagnostics?.tracesAction('place') == true
        ? diagnostics
        : null;
    final op = trace?.accept('place');
    if (!canPlace) {
      trace?.event('controller', 'rejected', op: op);
      return Future.value();
    }
    final cell = _target!;
    trace?.event(
      'controller',
      'confirm',
      op: op,
      data: {
        ...diagnosticState(),
        'cell': [cell.column, cell.row],
        'type': _selected.name,
        'stock': _state?.counts[_selected],
      },
    );
    final type = _selected;
    final turns = _turns;
    final revision = _state!.revision;
    _saving = true;
    notifyListeners();
    final store = _store;
    if (store is! RevisionedPlacementStore) {
      return _enqueue(() async {
        final result = await store.place(
          cell.column,
          cell.row,
          type,
          turns,
          expectedRevision: revision,
        );
        trace?.event(
          'store',
          'place_result',
          op: op,
          data: {'result': result.name},
        );
        if (result == PlaceResult.placed) {
          _target = null;
          _editRevision++;
        }
        _message = result == PlaceResult.placed
            ? null
            : 'A kiválasztott útvég megváltozott. Válassz újra.';
      }, diagnosticOp: op);
    }
    trace?.event('queue', 'queued', op: op);
    final next = _pending.then((_) async {
      trace?.event('queue', 'execution_begin', op: op);
      try {
        Future<PlacementCommit> operation() =>
            (store as RevisionedPlacementStore).placeRevisioned(
              cell.column,
              cell.row,
              type,
              turns,
              expectedRevision: revision,
              base: _state,
            );
        final result = trace != null && op != null
            ? await trace.trace(op, operation)
            : await operation();
        trace?.event(
          'store',
          'place_result',
          op: op,
          data: {'result': result.result.name},
        );
        final nextState = result.state;
        if (result.result == PlaceResult.placed &&
            nextState != null &&
            _state?.revision == result.previousRevision &&
            result.previousRevision == revision) {
          trace?.event('controller', 'state_publish_begin', op: op);
          _state = nextState;
          _target = null;
          _placedSelection = null;
          _selectionRevision = null;
          _editRevision++;
          _message = null;
          trace?.event(
            'controller',
            'published',
            op: op,
            data: diagnosticState(),
          );
        } else {
          // Reconcile on a rejected or stale base; never apply a partial delta.
          trace?.event(
            'controller',
            'rejected',
            op: op,
            data: {'result': 'elutasítva vagy elavult revízió'},
          );
          _state = await _loadAuthoritative();
          _message = 'A kiválasztott útvég megváltozott. Válassz újra.';
          if (_target != null && !geometricTargets.containsKey(_target)) {
            _target = null;
            _editRevision++;
          }
        }
      } catch (_) {
        _message = 'Nem sikerült menteni. Próbáld újra.';
        trace?.event(
          'controller',
          'rejected',
          op: op,
          data: {'result': 'mentési hiba'},
        );
        try {
          final authoritative = await _loadAuthoritative();
          _state = authoritative;
          if (_target != null && !geometricTargets.containsKey(_target)) {
            _target = null;
            _editRevision++;
          }
        } catch (_) {
          // Preserve the last known valid state when reconciliation fails.
        }
      }
      _saving = false;
      if (!_closed) {
        trace?.event('controller', 'notify_begin', op: op);
        notifyListeners();
        trace?.event('controller', 'notify_end', op: op);
      }
    });
    _pending = next;
    return next;
  }

  Future<void> reclaim() {
    if (_saving || _state == null || !incompatible) return Future.value();
    final expected = _state!.tiles;
    _saving = true;
    notifyListeners();
    return _enqueue(() async {
      try {
        final success = await _store.reclaim(expected);
        _message = success ? null : 'A tábla időközben megváltozott.';
      } catch (error, stackTrace) {
        debugPrint('WaterController.reclaim failed: $error\n$stackTrace');
        rethrow;
      }
    });
  }

  Future<void> _commitBoardMutation(
    Future<BoardCommit> Function() operation, {
    required String rejectedMessage,
    String Function(BoardCommit)? failureMessage,
    void Function(BoardCommit)? onResult,
    void Function(BoardCommit)? onCommit,
    int? diagnosticOp,
  }) {
    final trace = diagnostics?.measuring == true ? diagnostics : null;
    trace?.event('queue', 'queued', op: diagnosticOp);
    final next = _pending.then((_) async {
      trace?.event('queue', 'execution_begin', op: diagnosticOp);
      try {
        final result = diagnosticOp == null || trace == null
            ? await operation()
            : await trace.trace(diagnosticOp, operation);
        onResult?.call(result);
        trace?.event('controller', 'state_publish_begin', op: diagnosticOp);
        if (result.applied &&
            result.state != null &&
            _state?.revision == result.previousRevision) {
          _state = result.state;
          _message = null;
          onCommit?.call(result);
          if (_target != null && !geometricTargets.containsKey(_target)) {
            _target = null;
            _editRevision++;
          }
          trace?.event(
            'controller',
            'published',
            op: diagnosticOp,
            data: diagnosticState(),
          );
        } else {
          _state = await _loadAuthoritative();
          _message = failureMessage?.call(result) ?? rejectedMessage;
          if (_target != null && !geometricTargets.containsKey(_target)) {
            _target = null;
            _editRevision++;
          }
          if (_selectionRevision != _state?.revision) {
            _placedSelection = null;
            _selectionRevision = null;
          }
          trace?.event(
            'controller',
            'rejected',
            op: diagnosticOp,
            data: {
              ...diagnosticState(),
              if (result is StationDeploymentResult)
                'rejectedReason': result.failure?.name,
            },
          );
        }
      } catch (_) {
        _message = 'Nem sikerült menteni. Próbáld újra.';
        trace?.event(
          'controller',
          'rejected',
          op: diagnosticOp,
          data: {'result': 'mentési hiba'},
        );
        try {
          _state = await _loadAuthoritative();
          if (_target != null && !geometricTargets.containsKey(_target)) {
            _target = null;
            _editRevision++;
          }
          if (_selectionRevision != _state?.revision) {
            _placedSelection = null;
            _selectionRevision = null;
          }
        } catch (_) {
          // Keep the last valid world if reconciliation also fails.
        }
      }
      _saving = false;
      if (!_closed) {
        trace?.event('controller', 'notify_begin', op: diagnosticOp);
        notifyListeners();
        trace?.event('controller', 'notify_end', op: diagnosticOp);
      }
    });
    _pending = next;
    return next;
  }

  Future<void> deploy() => deployStation(gardenCinema.key);

  Future<void> deployStation(String key, {int? requestedSize}) {
    final trace = diagnostics?.tracesAction('deploy_station') == true
        ? diagnostics
        : null;
    final op = trace?.accept('deploy_station');
    trace?.event(
      'controller',
      'station_requested',
      op: op,
      data: {'station': key},
    );
    final definition = stationDefinitions[key];
    final size = requestedSize ?? stationSize(key);
    final failure = _saving
        ? StationDeploymentFailure.busy
        : definition == null
        ? StationDeploymentFailure.unknownStation
        : !definition.allowedSizes.contains(size)
        ? StationDeploymentFailure.invalidSize
        : _state?.legacyRecoveryRequired == true
        ? StationDeploymentFailure.recoveryRequired
        : _state == null
        ? StationDeploymentFailure.busy
        : null;
    if (failure != null) {
      _lastStationDeployment = StationDeploymentResult(
        false,
        _state?.revision ?? 0,
        null,
        failure: failure,
      );
      _message = _deploymentMessage(key, size, failure);
      trace?.event(
        'controller',
        'rejected',
        op: op,
        data: {'rejectedReason': failure.name},
      );
      if (!_saving) notifyListeners();
      return Future.value();
    }
    _lastStationDeployment = null;
    final existing = _state!.stations[key];
    if (existing != null) {
      showFootprint(existing.anchor, existing.size, key: key);
      trace?.event(
        'controller',
        'rejected',
        op: op,
        data: {'result': 'már lerakva'},
      );
      return Future.value();
    }
    _stationSizes[key] = size;
    final preview = _target;
    final previewType = _selected;
    final previewTurns = _turns;
    Cell? deployed;
    _saving = true;
    notifyListeners();
    final store = _store;
    final base = _state!;
    Future<StationDeploymentResult> deployWithFreshRevision(
      Future<StationDeploymentResult> Function(WaterState) deployOn,
    ) async {
      final result = await deployOn(base);
      if (result.failure != StationDeploymentFailure.staleRevision) {
        return result;
      }
      final fresh = await _loadAuthoritative();
      if (fresh.revision == base.revision) return result;
      _state = fresh;
      return deployOn(fresh);
    }

    if (store is RevisionedBoardMutationStore) {
      final revisioned = store as RevisionedBoardMutationStore;
      Future<StationDeploymentResult> deployOn(WaterState state) =>
          revisioned.deployRevisioned(
            key,
            preview,
            base: state,
            size: size,
            previewType: previewType,
            previewTurns: previewTurns,
          );
      return _commitBoardMutation(
        () => deployWithFreshRevision(deployOn),
        rejectedMessage: _deploymentMessage(key, size, null),
        onResult: (result) =>
            _lastStationDeployment = result as StationDeploymentResult,
        failureMessage: (result) => _deploymentMessage(
          key,
          size,
          (result as StationDeploymentResult).failure,
        ),
        onCommit: (result) {
          if ((result as StationDeploymentResult).discardPreview &&
              _target != null) {
            _target = null;
            _editRevision++;
          }
          final cell = result.cell;
          if (cell != null) {
            trace?.event(
              'controller',
              'station_placed',
              op: op,
              data: {
                'cell': [cell.column, cell.row],
                'station': key,
                'extent': size,
              },
            );
          }
          if (cell != null) showFootprint(cell, size, key: key);
        },
        diagnosticOp: op,
      );
    }
    return _enqueue(
      () async {
        final result = await deployWithFreshRevision(
          (state) => store is MultiStationWaterBoardStore
              ? store.deployStationResult(
                  key,
                  preview,
                  expectedRevision: state.revision,
                  size: size,
                  previewType: previewType,
                  previewTurns: previewTurns,
                )
              : key == gardenCinema.key
              ? store.deployResult(
                  preview,
                  expectedRevision: state.revision,
                  size: size,
                )
              : Future.value(
                  StationDeploymentResult(
                    false,
                    state.revision,
                    null,
                    failure: StationDeploymentFailure.unknownStation,
                  ),
                ),
        );
        _lastStationDeployment = result;
        if (!result.applied) {
          _message = _deploymentMessage(key, size, result.failure);
        } else {
          _message = null;
          deployed = result.cell;
        }
      },
      afterLoad: () {
        if (deployed != null &&
            _lastStationDeployment?.discardPreview == true &&
            _target != null) {
          _target = null;
          _editRevision++;
        }
        final station = _state?.stations[key];
        if (deployed != null &&
            station?.anchor == deployed &&
            station?.size == size) {
          showFootprint(deployed!, size, key: key);
          trace?.event(
            'controller',
            'station_placed',
            op: op,
            data: {
              'cell': [deployed!.column, deployed!.row],
              'station': key,
              'extent': size,
            },
          );
          trace?.event(
            'controller',
            'published',
            op: op,
            data: diagnosticState(),
          );
        } else {
          trace?.event(
            'controller',
            'rejected',
            op: op,
            data: {'rejectedReason': _lastStationDeployment?.failure?.name},
          );
        }
      },
      diagnosticOp: op,
    );
  }

  Future<void> reset(int expectedRevision) {
    if (_saving) return Future.value();
    _saving = true;
    notifyListeners();
    final store = _store;
    final base = _state;
    if (store is RevisionedBoardMutationStore &&
        base != null &&
        base.revision == expectedRevision) {
      return _commitBoardMutation(
        () =>
            (store as RevisionedBoardMutationStore).resetRevisioned(base: base),
        rejectedMessage: 'A tábla időközben megváltozott.',
        onCommit: (_) {
          _origin = const Cell(3, 3);
          _selected = TileType.straight;
          _target = null;
          _placedSelection = null;
          _selectionRevision = null;
          _turns = 0;
          _editRevision++;
        },
      );
    }
    return _enqueue(() async {
      if (await _store.reset(expectedRevision)) {
        _origin = const Cell(3, 3);
        _selected = TileType.straight;
        _target = null;
        _placedSelection = null;
        _selectionRevision = null;
        _turns = 0;
        _message = null;
      } else {
        _message = 'A tábla időközben megváltozott.';
      }
    });
  }

  Future<void> markRewardShown() =>
      markNamedRewardShown(gardenCinema.rewardKey!);

  void selectPlaced(Cell cell) {
    final trace = diagnostics?.tracesAction('select_placed') == true
        ? diagnostics
        : null;
    final op = trace?.accept('select_placed');
    trace?.event('controller', 'before', op: op, data: diagnosticState());
    if (_saving || _state == null) {
      trace?.event('controller', 'rejected', op: op);
      return;
    }
    final station = _state!.stationOwners[cell];
    final tile = _state!.roadOwners[cell];
    if (station == null && tile == null) {
      trace?.event('controller', 'rejected', op: op);
      return;
    }
    _placedSelection = station != null
        ? PlacedSelection.station(station)
        : PlacedSelection.road(tile!);
    _selectionRevision = _state!.revision;
    _target = null;
    _editRevision++;
    notifyListeners();
    trace?.event('controller', 'applied', op: op, data: diagnosticState());
  }

  void closeSelection() {
    _placedSelection = null;
    _selectionRevision = null;
    notifyListeners();
  }

  Future<void> deleteSelection() {
    final selection = _placedSelection;
    final revision = _selectionRevision;
    final store = _store;
    if (_saving ||
        selection == null ||
        revision == null ||
        store is! MultiStationWaterBoardStore) {
      return Future.value();
    }
    _saving = true;
    notifyListeners();
    if (store is RevisionedBoardMutationStore &&
        _state != null &&
        _state!.revision == revision) {
      final base = _state!;
      return _commitBoardMutation(
        () => (store as RevisionedBoardMutationStore).deleteRevisioned(
          selection,
          base: base,
        ),
        rejectedMessage: 'A kijelölt elem időközben megváltozott.',
        onCommit: (_) {
          _placedSelection = null;
          _selectionRevision = null;
          _editRevision++;
        },
      );
    }
    return _enqueue(() async {
      final deleted = await store.deletePlaced(
        selection,
        expectedRevision: revision,
      );
      _placedSelection = null;
      _selectionRevision = null;
      _message = deleted ? null : 'A kijelölt elem időközben megváltozott.';
    });
  }

  Future<void> toggleStationCards() => _enqueue(() async {
    final store = _store;
    if (store is MultiStationWaterBoardStore) {
      final state = await _loadAuthoritative();
      await store.setStationCardsVisible(!state.showStationCards);
    }
  });

  Future<void> markNamedRewardShown(String rewardKey) {
    if (_state?.earnedRewards.contains(rewardKey) != true ||
        _state!.shownRewards.contains(rewardKey)) {
      return Future.value();
    }
    final next = _pending.then((_) async {
      final current = _state;
      if (current == null ||
          !current.earnedRewards.contains(rewardKey) ||
          current.shownRewards.contains(rewardKey)) {
        return;
      }
      try {
        final store = _store;
        if (store is MultiStationWaterBoardStore) {
          await store.markNamedRewardShown(rewardKey);
        } else if (rewardKey == gardenCinema.rewardKey) {
          await store.markRewardShown();
        } else {
          return;
        }
        if (_state == current) {
          _state = current.copyWith(
            shownRewards: {...current.shownRewards, rewardKey},
          );
          if (!_closed) _rewardChanges.value++;
        }
      } catch (_) {
        _message = 'Nem sikerült menteni. Próbáld újra.';
        if (!_closed) notifyListeners();
      }
    });
    _pending = next;
    return next;
  }

  Future<void> close() async {
    _closed = true;
    await _pending;
  }

  @override
  void dispose() {
    _cameraChanges.dispose();
    _rewardChanges.dispose();
    super.dispose();
  }
}
