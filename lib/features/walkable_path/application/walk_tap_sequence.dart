/// One pointer sequence may become a tap only on its final UP.
class WalkTapSequence {
  final _pointers = <int>{};
  bool _eligible = false;
  int get pointerCount => _pointers.length;
  double _x = 0, _y = 0, _slop = 0;
  void down(int id, double x, double y, double slop) {
    if (_pointers.isEmpty) {
      _eligible = true;
      _x = x;
      _y = y;
      _slop = slop;
    } else {
      _eligible = false;
    }
    _pointers.add(id);
  }

  void move(double x, double y) {
    if ((x - _x) * (x - _x) + (y - _y) * (y - _y) > _slop * _slop) {
      _eligible = false;
    }
  }

  bool up(int id, double x, double y) {
    move(x, y);
    _pointers.remove(id);
    final tap = _eligible && _pointers.isEmpty;
    if (_pointers.isEmpty) _eligible = false;
    return tap;
  }

  void invalidate() => _eligible = false;

  void cancel(int id) {
    _pointers.remove(id);
    _eligible = false;
  }
}
