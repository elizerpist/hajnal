import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';

void main() {
  for (final systemBack in [false, true]) {
    testWidgets(
      'closing reward with ${systemBack ? 'system back' : 'button'} reports once',
      (tester) async {
        var closes = 0;
        late BuildContext home;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                home = context;
                return const Scaffold();
              },
            ),
          ),
        );
        Navigator.of(home).push(
          MaterialPageRoute<void>(
            builder: (_) => RewardPage(
              asset: 'missing.png',
              onCloseStarted: () => closes++,
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (systemBack) {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.byTooltip('Vissza'));
        }
        await tester.pumpAndSettle();
        expect(closes, 1);
      },
    );
  }
}
