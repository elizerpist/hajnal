import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';

class _RewardStore implements MultiStationWaterBoardStore {
  int writes = 0;

  @override
  Future<WaterState> load() async =>
      WaterState(const {}, const [], earnedRewards: const {'rambo_panda'});

  @override
  Future<void> markNamedRewardShown(String? key) async {
    writes++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('first presentation writes once without rebuilding the board', () async {
    final store = _RewardStore();
    final controller = WaterController(store);
    await controller.refresh();
    var boardUpdates = 0;
    var rewardUpdates = 0;
    controller.addListener(() => boardUpdates++);
    controller.rewardChanges.addListener(() => rewardUpdates++);

    await controller.markNamedRewardShown('rambo_panda');
    await controller.markNamedRewardShown('rambo_panda');

    expect(store.writes, 1);
    expect(controller.state!.shownRewards, contains('rambo_panda'));
    expect(boardUpdates, 0);
    expect(rewardUpdates, 1);
    await controller.close();
    controller.dispose();
  });
}
