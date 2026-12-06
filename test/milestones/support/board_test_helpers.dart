import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps real asynchronous asset preparation until the board is rendered.
Future<void> waitForWaterBoard(WidgetTester tester) async {
  final board = find.byKey(const Key('water-board'));
  final stopwatch = Stopwatch()..start();
  while (board.evaluate().isEmpty &&
      stopwatch.elapsed < const Duration(seconds: 15)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
  }
  expect(
    board,
    findsOneWidget,
    reason: 'the water board did not finish loading',
  );
  // Readiness is reported in a post-frame callback; let controls receive it.
  await tester.pumpAndSettle();
}
