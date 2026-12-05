import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';

void main() {
  testWidgets(
    'a cached reward is marked only after its route becomes visible',
    (tester) async {
      const asset = 'assets/artwork/milestones/rewards/holdsteg_nagy_fogas.png';
      var presented = 0;
      late BuildContext homeContext;
      late MaterialPageRoute<void> route;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Builder(
            builder: (context) {
              homeContext = context;
              return Scaffold(
                body: TextButton(
                  onPressed: () {
                    route = MaterialPageRoute<void>(
                      builder: (_) => RewardPage(
                        asset: asset,
                        onPresented: () => presented++,
                      ),
                    );
                    Navigator.of(context).push(route);
                  },
                  child: const Text('Open'),
                ),
              );
            },
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(const AssetImage(asset), homeContext),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(route.animation!.value, 0);
      expect(presented, 0, reason: 'the opening route is still transparent');
      await tester.pump(const Duration(milliseconds: 1));
      expect(route.animation!.value, greaterThan(0));
      expect(presented, 1);
      await tester.pumpAndSettle();
      expect(presented, 1, reason: 'the presentation callback is idempotent');
    },
  );

  testWidgets('closing the still invisible route does not mark its reward', (
    tester,
  ) async {
    const asset = 'assets/artwork/milestones/rewards/holdsteg_nagy_fogas.png';
    var presented = 0;
    late BuildContext homeContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Builder(
          builder: (context) {
            homeContext = context;
            return Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RewardPage(
                      asset: asset,
                      onPresented: () => presented++,
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            );
          },
        ),
      ),
    );
    await tester.runAsync(
      () => precacheImage(const AssetImage(asset), homeContext),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    expect(presented, 0);
    Navigator.of(homeContext).pop();
    await tester.pumpAndSettle();
    expect(presented, 0);
  });

  testWidgets('a viewer without a route marks a visible loaded image once', (
    tester,
  ) async {
    const asset = 'assets/artwork/milestones/rewards/holdsteg_nagy_fogas.png';
    var presented = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, _) => Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (_) =>
                  RewardPage(asset: asset, onPresented: () => presented++),
            ),
          ],
        ),
        home: const SizedBox(),
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(asset),
        tester.element(find.byType(RewardPage)),
      ),
    );
    await tester.pumpAndSettle();
    expect(presented, 1);
    await tester.pump();
    expect(presented, 1);
  });
}
