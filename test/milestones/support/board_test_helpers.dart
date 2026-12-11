import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Waits for the first usable board, or all world resources when requested.
Future<void> waitForWaterBoard(
  WidgetTester tester, {
  bool complete = false,
}) async {
  final board = find.byKey(
    Key(complete ? 'water-world-complete' : 'water-board'),
  );
  final stopwatch = Stopwatch()..start();
  while (board.evaluate().isEmpty &&
      stopwatch.elapsed < const Duration(seconds: 45)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
  }
  expect(
    board,
    findsOneWidget,
    reason: complete
        ? 'the full water world did not finish loading'
        : 'the water board did not become usable',
  );
  // Readiness is reported in a post-frame callback; let controls receive it.
  await tester.pumpAndSettle();
}

/// Advances both widget microtasks and real asset/database work.
Future<T> finishBoardWork<T>(WidgetTester tester, Future<T> work) async {
  var done = false;
  T? value;
  Object? failure;
  StackTrace? failureStack;
  work.then(
    (result) {
      value = result;
      done = true;
    },
    onError: (Object error, StackTrace stack) {
      failure = error;
      failureStack = stack;
      done = true;
    },
  );
  final deadline = Stopwatch()..start();
  while (!done && deadline.elapsed < const Duration(seconds: 45)) {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
  }
  expect(done, isTrue, reason: 'asynchronous board work did not complete');
  if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  return value as T;
}
