import 'dart:async';
import 'package:flutter/foundation.dart';
import '../domain/path_rules.dart';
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
  WaterState? get state => _state;
  String? get message => _message;
  int get boardSize => WaterBoard.size;
  Cell get lookout => PathRules.lookout;
  bool get fullyClosed =>
      _state != null &&
      !incompatible &&
      TileType.values.every(
        (type) => PathRules.targets(_state!.tiles, type).isEmpty,
      );
  TileType get selected => _selected;
  Cell? get target => _target;
  int get turns => _turns;
  bool get saving => _saving;
  bool get incompatible =>
      _state != null && !PathRules.compatible(_state!.tiles);
  Map<Cell, List<int>> get targets => _state == null || incompatible
      ? {}
      : PathRules.targets(_state!.tiles, _selected);
  bool get canRotate => (targets[_target]?.length ?? 0) > 1;
  bool get canPlace =>
      !_saving &&
      _target != null &&
      (_state?.counts[_selected] ?? 0) > 0 &&
      (targets[_target]?.contains(_turns) ?? false);
  bool get closes =>
      canPlace &&
      PathRules.closes(
        _state!.tiles,
        WaterTile(_target!.column, _target!.row, _selected, _turns),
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
        final options = PathRules.targets(tiles, chosen);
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
    final cell = WaterBoard.cellAt(x, y, side);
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
    _saving = true;
    _target = null;
    notifyListeners();
    return _enqueue(() async {
      final result = await _store.place(cell.column, cell.row, type, turns);
      _message = result == PlaceResult.placed
          ? null
          : 'A kiválasztott útvég megváltozott. Válassz újra.';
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

  Future<void> close() async {
    _closed = true;
    await _pending;
  }
}
