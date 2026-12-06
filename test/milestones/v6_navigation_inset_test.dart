import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

class _EarnedRewardStore implements MultiStationWaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {},
    [],
    earnedRewards: const {'rambo_panda'},
    shownRewards: const {'rambo_panda'},
  );

  @override
  Future<void> markNamedRewardShown(String? rewardKey) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('last earned reward scrolls fully above system navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = WaterController(_EarnedRewardStore());
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 24, bottom: 48),
            viewPadding: const EdgeInsets.only(top: 24, bottom: 48),
          ),
          child: child!,
        ),
        home: WaterPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -3000),
    );
    await tester.pumpAndSettle();
    final button = find.widgetWithText(OutlinedButton, 'Rambópanda');
    expect(button, findsOneWidget);
    final rect = tester.getRect(button);
    expect(rect.height, greaterThanOrEqualTo(48));
    expect(rect.bottom, lessThanOrEqualTo(892 - 48));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(RewardPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
