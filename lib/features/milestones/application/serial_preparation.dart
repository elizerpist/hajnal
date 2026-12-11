import 'dart:async';

/// Starts at most one task at a time and stops scheduling superseded work.
Future<void> prepareSerially<T>(
  Iterable<T> items,
  Future<void> Function(T item) prepare,
  bool Function() current,
) async {
  var first = true;
  for (final item in items) {
    if (!first) {
      await Zone.root.run(() => Future<void>.delayed(Duration.zero));
    }
    if (!current()) return;
    first = false;
    await prepare(item);
  }
}
