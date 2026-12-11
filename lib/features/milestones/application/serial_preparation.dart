import 'dart:async';

/// Runs serially, yielding at a task or elapsed-work threshold.
/// A running callback cannot be preempted; supersession is checked before each.
Future<void> prepareSerially<T>(
  Iterable<T> items,
  Future<void> Function(T item) prepare,
  bool Function() current, {
  int maxTasksPerTurn = 1,
  Duration maxWorkPerTurn = const Duration(milliseconds: 4),
}) async {
  assert(maxTasksPerTurn > 0);
  assert(!maxWorkPerTurn.isNegative);
  var tasks = 0;
  final work = Stopwatch()..start();
  for (final item in items) {
    if (tasks > 0 &&
        (tasks >= maxTasksPerTurn || work.elapsed >= maxWorkPerTurn)) {
      await Zone.root.run(() => Future<void>.delayed(Duration.zero));
      tasks = 0;
      work.reset();
    }
    if (!current()) return;
    tasks++;
    await prepare(item);
  }
}
