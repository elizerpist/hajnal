import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';

class _Store implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 1, TileType.curve: 1, TileType.tee: 1},
    const [WaterTile(4, 3, TileType.straight, 0)],
    stations: const {'lookout': StationState('lookout', Cell(3, 3), 1, true)},
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('stationary camera reuses target geometry through edits', () async {
    final controller = WaterController(_Store());
    await controller.refresh();
    final cache = BoardFrameGeometryCache();
    final before = BoardFrame.capture(controller, 380, geometryCache: cache);
    expect(before.visibleTargets, isNotEmpty);
    controller.select(before.visibleTargets.first.cell);
    controller.rotate();
    final after = BoardFrame.capture(controller, 380, geometryCache: cache);
    expect(after.visibleTargets.length, before.visibleTargets.length);
    for (var index = 0; index < before.visibleTargets.length; index++) {
      expect(
        identical(after.visibleTargets[index], before.visibleTargets[index]),
        isTrue,
      );
    }
    controller.move(1, 0);
    final moved = BoardFrame.capture(controller, 380, geometryCache: cache);
    expect(
      identical(moved.visibleTargets.first, before.visibleTargets.first),
      isFalse,
    );
    await controller.close();
    controller.dispose();
  });
}
