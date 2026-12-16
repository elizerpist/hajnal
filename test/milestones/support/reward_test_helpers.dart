import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';

/// Wait for the chosen viewport-sized provider, then decode that exact image.
Future<void> waitForRewardImage(WidgetTester tester) => waitForDecodedImage(
  tester,
  find.descendant(of: find.byType(RewardPage), matching: find.byType(Image)),
);

Future<void> waitForDecodedImage(WidgetTester tester, Finder image) async {
  final stopwatch = Stopwatch()..start();
  while (image.evaluate().isEmpty &&
      stopwatch.elapsed < const Duration(seconds: 15)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
  }
  expect(image, findsOneWidget, reason: 'image provider did not load');
  final provider = tester.widget<Image>(image).image;
  Object? decodeError;
  await tester.runAsync(
    () => precacheImage(
      provider,
      tester.element(image),
      onError: (error, stackTrace) => decodeError = error,
    ),
  );
  expect(decodeError, isNull, reason: 'image must decode before pixel checks');
  await tester.pumpAndSettle();
}
