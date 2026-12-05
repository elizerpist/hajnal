import 'dart:async';
import 'package:flutter/foundation.dart';
import '../domain/path_rules.dart';
import '../domain/milestone_definition.dart';
import '../domain/water_board.dart';
import 'water_board_store.dart';

class WaterController extends ChangeNotifier {
  WaterController(this._store) {
    unawaited(_enqueue(() async {}));
  }
  final WaterBoardStore _store;
  Future<void> _pending = Future.value();
  bool _closed = false;
  bool _saving = false;
  WaterState? _state;
  String? _message;
  TileType _selected = TileType.straight;
  Cell? _target;
  int _turns = 0;
  int _cinemaSize = 1;
  Cell _origin = const Cell(3, 3);
  Cell get origin => _origin;
  bool visible(Cell cell) =>
      cell.column >= _origin.column &&
      cell.column < _origin.column + WaterBoard.viewSize &&
      cell.row >= _origin.row &&
      cell.row < _origin.row + WaterBoard.viewSize;
  void move(int dx, int dy) {
    _origin = Cell(
      (_origin.column + dx).clamp(0, 7),
      (_origin.row + dy).clamp(0, 7),
    );
    notifyListeners();
  }

  void showCell(Cell cell) {
    _origin = Cell(
      _origin.column.clamp(
        (cell.column - 6).clamp(0, 7),
        cell.column.clamp(0, 7),
      ),
      _origin.row.clamp((cell.row - 6).clamp(0, 7), cell.row.clamp(0, 7)),
    );
    notifyListeners();
  }

  void showFootprint(Cell cell, int size) {
    _origin = Cell(
      _origin.column.clamp(
        (cell.column + size - 7).clamp(0, 7),
        cell.column.clamp(0, 7),
      ),
      _origin.row.clamp(
        (cell.row + size - 7).clamp(0, 7),
        cell.row.clamp(0, 7),
      ),
    );
    notifyListeners();
  }

  int get cinemaSize =>
      _state?.cinema != null ? _state!.cinemaSize : _cinemaSize;
  bool get canOpenCinema =>
      _state?.cinema != null &&
      _state!.reached &&
      _state!.rewardEarned &&
      PathRules.arrives(
        _state!.tiles,
        _state!.cinema!,
        cinemaSize: _state!.cinemaSize,
      );
  void toggleCinemaSize() {
    if (_state?.cinema != null || _saving) return;
    _cinemaSize = _cinemaSize == 1 ? 2 : 1;
    notifyListeners();
  }

  Future<void> togglePerspective() {
    return _enqueue(() async {
      final current = await _store.load();
      await _store.setPerspective(!current.perspective);
    });
  }

  WaterState? get state => _state;
  String? get message => _message;
  String get cinemaAsset => gardenCinema.asset;
  String get rewardAsset => gardenCinema.rewardAsset;
  int get boardSize => WaterBoard.viewSize;
  Cell get lookout => PathRules.lookout;
  bool get fullyClosed =>
      _state != null &&
      !incompatible &&
      TileType.values.every(
        (type) => PathRules.targets(
          _state!.tiles,
          type,
          cinema: _state!.cinema,
          cinemaSize: _state!.cinemaSize,
        ).isEmpty,
      );
  TileType get selected => _selected;
  Cell? get target => _target;
  int get turns => _turns;
  bool get saving => _saving;
  bool get incompatible =>
      _state != null &&
      !PathRules.compatible(
        _state!.tiles,
        cinema: _state!.cinema,
        cinemaSize: _state!.cinemaSize,
      );
  Map<Cell, List<int>> get targets => _state == null || incompatible
      ? {}
      : PathRules.targets(
          _state!.tiles,
          _selected,
          cinema: _state!.cinema,
          cinemaSize: _state!.cinemaSize,
        );
  bool get canRotate => (targets[_target]?.length ?? 0) > 1;
  bool get canPlace =>
      !_saving &&
      _target != null &&
      visible(_target!) &&
      (_state?.counts[_selected] ?? 0) > 0 &&
      (targets[_target]?.contains(_turns) ?? false);
  bool get closes =>
      canPlace &&
      PathRules.closes(
        _state!.tiles,
        WaterTile(_target!.column, _target!.row, _selected, _turns),
        cinema: _state!.cinema,
        cinemaSize: _state!.cinemaSize,
      );
  bool get previewReachesCinema =>
      canPlace &&
      _state!.cinema != null &&
      !_state!.reached &&
      PathRules.arrives(
        [
          ..._state!.tiles,
          WaterTile(_target!.column, _target!.row, _selected, _turns),
        ],
        _state!.cinema!,
        cinemaSize: _state!.cinemaSize,
      );

  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _pending.then((_) async {
      try {
        await operation();
      } catch (_) {
        _message = 'Nem sikerült menteni. Próbáld újra.';
      }
      try {
        _state = await _store.load();
        if (_target != null &&
            ((_state!.counts[_selected] ?? 0) == 0 ||
                !(targets[_target]?.contains(_turns) ?? false))) {
          _target = null;
        }
      } catch (_) {
        _state = null;
        _target = null;
        _message = 'Nem sikerült betölteni a táblát. Próbáld újra.';
      }
      _saving = false;
      if (!_closed) notifyListeners();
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
        final options = PathRules.targets(
          tiles,
          chosen,
          cinema: _state?.cinema,
          cinemaSize: _state?.cinemaSize ?? 1,
        );
        if (chosen == _selected && options.length == 1) {
          _target = options.keys.single;
          _turns = options.values.single.first;
        }
      }
    });
  }

  void selectType(TileType type) {
    _selected = type;
    final available = targets[_target];
    if (available == null || (_state?.counts[type] ?? 0) == 0) {
      _target = null;
      _turns = 0;
    } else {
      _turns = available.first;
    }
    _message = null;
    notifyListeners();
  }

  void select(Cell cell) {
    final options = targets[cell];
    if (options == null || _saving || (_state?.counts[_selected] ?? 0) == 0) {
      return;
    }
    if (_target != cell) {
      _target = cell;
      _turns = options.first;
    }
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
    if (!canPlace) return Future.value();
    final cell = _target!;
    final type = _selected;
    final turns = _turns;
    final revision = _state!.revision;
    final wasReached = _state!.reached;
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
      if (result == PlaceResult.placed) {
        final after = await _store.load();
        _message = !wasReached && after.reached
            ? 'Megérkeztél. Koppints a mozi vásznára.'
            : null;
      } else {
        _message = 'A kiválasztott útvég megváltozott. Válassz újra.';
      }
    });
  }

  Future<void> reclaim() {
    if (_saving || _state == null || !incompatible) return Future.value();
    final expected = _state!.tiles;
    _saving = true;
    notifyListeners();
    return _enqueue(() async {
      final success = await _store.reclaim(expected);
      _message = success ? null : 'A tábla időközben megváltozott.';
    });
  }

  Future<void> deploy() {
    if (_saving || _state == null || incompatible) return Future.value();
    final existing = _state!.cinema;
    if (existing != null) {
      showFootprint(existing, _state!.cinemaSize);
      return Future.value();
    }
    final revision = _state!.revision;
    final size = _cinemaSize;
    final preview = _target;
    _saving = true;
    notifyListeners();
    return _enqueue(() async {
      final cell = await _store.deploy(
        preview,
        expectedRevision: revision,
        size: size,
      );
      if (cell == null) {
        _message = 'Ehhez a pályához most nincs elérhető hely a kertmozinak.';
      } else {
        _message = 'A kertmozihoz most 3 új lapka kell.';
        showFootprint(cell, size);
      }
    });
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
        _turns = 0;
        _message = null;
      } else {
        _message = 'A tábla időközben megváltozott.';
      }
    });
  }

  Future<void> markRewardShown() => _enqueue(() => _store.markRewardShown());

  Future<void> close() async {
    _closed = true;
    await _pending;
  }
}
