import 'dart:async';
import 'package:flutter/foundation.dart';
import '../domain/forest_choice.dart';
import '../domain/path_rules.dart';
import '../domain/milestone_definition.dart';
import '../domain/water_board.dart';
import 'water_board_store.dart';
import 'board_diagnostics.dart';

class WaterController extends ChangeNotifier {
  WaterController(this._store) {
    unawaited(_enqueue(() async {}));
  }
  final WaterBoardStore _store;
  BoardDiagnostics? diagnostics;
  Map<String, Object?> diagnosticState() => {
    'origin': [_origin.column, _origin.row],
    'zoom': zoom,
    'cameraRevision': _cameraChanges.value,
    'worldRevision': _state?.revision,
    'perspective': _state?.perspective,
    'extended': _state?.extended,
    'cardsEnabled': _state?.showStationCards,
    'roads': _state?.tiles.length,
    'stations': _state?.stations.length,
  };
  Future<void> _pending = Future.value();
  bool _closed = false;
  bool _saving = false;
  WaterState? _state;
  String? _message;
  TileType _selected = TileType.straight;
  Cell? _target;
  int _turns = 0;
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
    final trace = diagnostics?.recording == true ? diagnostics : null;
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
    final trace = diagnostics?.recording == true ? diagnostics : null;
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
    const minimum = -3;
    const maximum = 10;
    return (_origin.column + dx).clamp(minimum, maximum) != _origin.column ||
        (_origin.row + dy).clamp(minimum, maximum) != _origin.row;
  }

  void move(int dx, int dy) {
    final trace = diagnostics?.recording == true ? diagnostics : null;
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
            (_origin.column + dx).clamp(-3, 10),
            (_origin.row + dy).clamp(-3, 10),
          );
    _cameraChanged(diagnosticOp: op);
    trace?.event('camera', 'applied', op: op, data: diagnosticState());
  }

  void showCell(Cell cell) {
    if (zoom < 1 && cameraVisibilityResolver != null) {
      if (!visible(cell)) {
        _origin = Cell(
          (cell.column - 3).clamp(-3, 10),
          (cell.row - 3).clamp(-3, 10),
        );
        _cameraChanged();
      }
      return;
    }
    final half = WaterBoard.viewSize / (2 * zoom);
    _origin = Cell(
      _origin.column.clamp(
        (cell.column + 1 - 3.5 - half).ceil().clamp(-3, 10),
        (cell.column - 3.5 + half).floor().clamp(-3, 10),
      ),
      _origin.row.clamp(
        (cell.row + 1 - 3.5 - half).ceil().clamp(-3, 10),
        (cell.row - 3.5 + half).floor().clamp(-3, 10),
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
        (centerX - 3.5).round().clamp(-3, 10),
        (centerY - 3.5).round().clamp(-3, 10),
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
      final current = await _store.load();
      await _store.setPerspective(!current.perspective);
    });
  }

  Future<void> toggleTileEngine() => _enqueue(() async {
    final store = _store;
    if (store is MultiStationWaterBoardStore) {
      final current = await store.load();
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
      _state == null || _target == null || !canPlace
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
  bool get canPlace =>
      !_saving &&
      _target != null &&
      (_state?.counts[_selected] ?? 0) > 0 &&
      (targets[_target]?.contains(_turns) ?? false);
  bool get closes {
    if (!canPlace) return false;
    _ensurePreviewRules();
    return _previewRulesClose ??= PathRules.closes(
      _state!.tiles,
      WaterTile(_target!.column, _target!.row, _selected, _turns),
      stations: _stations,
    );
  }

  bool get previewReachesCinema {
    if (!canPlace || _state!.cinema == null || _state!.reached) return false;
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

  Future<void> _enqueue(
    Future<void> Function() operation, {
    void Function()? afterLoad,
    int? diagnosticOp,
  }) {
    final trace = diagnostics?.recording == true ? diagnostics : null;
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
        _state = await _store.load();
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
        _state = null;
        _target = null;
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
    final chosen = type ?? _selected;
    final tiles = _state?.tiles;
    final first =
        tiles != null &&
        tiles.isEmpty &&
        _state!.counts.values.every((n) => n == 0);
    return _enqueue(() async {
      await _store.add(chosen);
      _message = null;
      if (first) {
        final options = PathRules.targets(tiles, chosen, stations: _stations);
        if (chosen == _selected && options.length == 1) {
          _target = options.keys.single;
          _turns = options.values.single.first;
        }
      }
    });
  }

  void selectType(TileType type) {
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
    notifyListeners();
  }

  void select(Cell cell) {
    _ensureRules();
    final types = _rulesTargets[cell];
    if (types == null || _saving) return;
    final available = availableTypesAt(cell);
    if (available.isEmpty) return;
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
    notifyListeners();
  }

  void selectAt(double x, double y, double side) {
    final cell = WaterBoard.cellAt(x, y, side, origin: _origin);
    if (cell != null) select(cell);
  }

  void rotate() {
    final options = targets[_target];
    if (options == null || options.length < 2 || _saving) return;
    _turns = options[(options.indexOf(_turns) + 1) % options.length];
    notifyListeners();
  }

  Future<void> confirm() {
    final trace = diagnostics?.recording == true ? diagnostics : null;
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
    _target = null;
    notifyListeners();
    return _enqueue(() async {
      final result = await _store.place(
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
      _message = result == PlaceResult.placed
          ? null
          : 'A kiválasztott útvég megváltozott. Válassz újra.';
    }, diagnosticOp: op);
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

  Future<void> deploy() => deployStation(gardenCinema.key);

  Future<void> deployStation(String key, {int? requestedSize}) {
    if (_saving || _state == null || incompatible) return Future.value();
    if (!stationDefinitions.containsKey(key)) return Future.value();
    final existing = _state!.stations[key];
    if (existing != null) {
      showFootprint(existing.anchor, existing.size, key: key);
      return Future.value();
    }
    final revision = _state!.revision;
    final size = requestedSize ?? stationSize(key);
    _stationSizes[key] = size;
    final preview = _target;
    final previewType = _selected;
    final previewTurns = _turns;
    Cell? deployed;
    _saving = true;
    notifyListeners();
    return _enqueue(
      () async {
        final store = _store;
        final cell = store is MultiStationWaterBoardStore
            ? await store.deployStation(
                key,
                preview,
                expectedRevision: revision,
                size: size,
                previewType: previewType,
                previewTurns: previewTurns,
              )
            : key == gardenCinema.key
            ? await store.deploy(
                preview,
                expectedRevision: revision,
                size: size,
              )
            : null;
        final name = stationDefinitions[key]!.label;
        if (cell == null) {
          _message =
              'Ehhez a pályához most nincs elérhető hely a $name számára $size×$size méretben.';
        } else {
          _message = null;
          deployed = cell;
        }
      },
      afterLoad: () {
        final station = _state?.stations[key];
        if (deployed != null &&
            station?.anchor == deployed &&
            station?.size == size) {
          showFootprint(deployed!, size, key: key);
        }
      },
    );
  }

  Future<void> reset(int expectedRevision) {
    if (_saving) return Future.value();
    _saving = true;
    notifyListeners();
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

  Future<void> markRewardShown() => _enqueue(() => _store.markRewardShown());

  void selectPlaced(Cell cell) {
    if (_saving || _state == null) return;
    final station = _state!.stationOwners[cell];
    final tile = _state!.roadOwners[cell];
    if (station == null && tile == null) return;
    _placedSelection = station != null
        ? PlacedSelection.station(station)
        : PlacedSelection.road(tile!);
    _selectionRevision = _state!.revision;
    _target = null;
    notifyListeners();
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
      final state = await store.load();
      await store.setStationCardsVisible(!state.showStationCards);
    }
  });

  Future<void> markNamedRewardShown(String rewardKey) => _enqueue(() async {
    final store = _store;
    if (store is MultiStationWaterBoardStore) {
      await store.markNamedRewardShown(rewardKey);
    } else if (rewardKey == gardenCinema.rewardKey) {
      await store.markRewardShown();
    }
  });

  Future<void> close() async {
    _closed = true;
    await _pending;
  }

  @override
  void dispose() {
    _cameraChanges.dispose();
    super.dispose();
  }
}
