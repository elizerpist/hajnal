import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';

/// Wait for the chosen viewport-sized provider, then decode that exact image.
Future<void> waitForRewardImage(WidgetTester tester) async {
  final image = find.descendant(
    of: find.byType(RewardPage),
    matching: find.byType(Image),
  );
  final stopwatch = Stopwatch()..start();
  while (image.evaluate().isEmpty &&
      stopwatch.elapsed < const Duration(seconds: 15)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
  }
  expect(image, findsOneWidget, reason: 'reward image provider did not load');
  final provider = tester.widget<Image>(image).image;
  await tester.runAsync(() => precacheImage(provider, tester.element(image)));
  await tester.pumpAndSettle();
}
