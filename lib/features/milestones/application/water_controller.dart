import 'dart:async';
import 'package:flutter/foundation.dart';
import '../domain/water_board.dart';
import 'water_board_store.dart';

class WaterController extends ChangeNotifier {
  WaterController(this._store) {
    unawaited(_enqueue(() async {}));
  }
  final WaterBoardStore _store;
  Future<void> _pending = Future.value();
  bool _closed = false;
  WaterState? _state;
  String? _message;
  WaterState? get state => _state;
  String? get message => _message;
  int get boardSize => WaterBoard.size;
  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _pending.then((_) async {
      try {
        await operation();
      } catch (_) {
        _message = 'Nem sikerült menteni. Próbáld újra.';
      }
      try {
        _state = await _store.load();
      } catch (_) {
        _state = null;
        _message = 'Nem sikerült betölteni a táblát. Próbáld újra.';
      }
      if (!_closed) notifyListeners();
    });
    _pending = next;
    return next;
  }

  Future<void> refresh() => _enqueue(() async {
    _message = null;
  });

  Future<void> add(TileType type) => _enqueue(() async {
    await _store.add(type);
    _message = null;
  });
  Future<void> place(int column, int row, TileType type, int turns) =>
      _enqueue(() async {
        final result = await _store.place(column, row, type, turns);
        _message = switch (result) {
          PlaceResult.placed => null,
          PlaceResult.occupied => 'Ez a mező már foglalt.',
          PlaceResult.empty => 'Előbb kérj egy lapkát.',
        };
      });
  Future<void> tap(double x, double y, double side, TileType type, int turns) {
    final cell = WaterBoard.cellAt(x, y, side);
    return cell == null
        ? Future.value()
        : place(cell.column, cell.row, type, turns);
  }

  Future<void> close() async {
    _closed = true;
    await _pending;
  }
}
