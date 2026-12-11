import 'dart:ui';

/// Immutable render bounds in fixed world-pixel buckets, in source order.
/// Consumers supply their own conservative bounds; camera queries do no I/O.
class WorldBoundsIndex<T> {
  WorldBoundsIndex(Iterable<T> input, Rect Function(T) boundsFor) {
    for (final item in input) {
      final index = _items.length;
      final rect = boundsFor(item);
      _items.add(item);
      _bounds.add(rect);
      for (
        var y = (rect.top / 256).floor();
        y <= (rect.bottom / 256).floor();
        y++
      ) {
        for (
          var x = (rect.left / 256).floor();
          x <= (rect.right / 256).floor();
          x++
        ) {
          (_cells[(x, y)] ??= []).add(index);
        }
      }
    }
  }

  final _items = <T>[];
  final _bounds = <Rect>[];
  final Map<(int, int), List<int>> _cells = {};

  List<T> visible(Rect worldBounds, {bool exact = false}) {
    final indices = <int>{};
    for (
      var y = (worldBounds.top / 256).floor();
      y <= (worldBounds.bottom / 256).floor();
      y++
    ) {
      for (
        var x = (worldBounds.left / 256).floor();
        x <= (worldBounds.right / 256).floor();
        x++
      ) {
        indices.addAll(_cells[(x, y)] ?? const []);
      }
    }
    final ordered = indices.toList()..sort();
    return [
      for (final index in ordered)
        if (!exact || _bounds[index].overlaps(worldBounds)) _items[index],
    ];
  }
}
