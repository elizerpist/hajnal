import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';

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
  test(
    'world extends after the old coordinates without changing view scale',
    () {
      expect(WaterBoard.size, 16);
      expect(WaterBoard.viewSize, 7);
      expect(
        WaterBoard.cellAt(5, 5, 70, origin: const Cell(9, 9)),
        const Cell(9, 9),
      );
      expect(
        WaterBoard.cellAt(65, 65, 70, origin: const Cell(9, 9)),
        const Cell(15, 15),
      );
      expect(
        PathRules.geometryValid([
          const WaterTile(15, 14, TileType.straight, 0),
        ]),
        isTrue,
      );
      expect(
        PathRules.geometryValid([
          const WaterTile(16, 14, TileType.straight, 0),
        ]),
        isFalse,
      );
      expect(
        PathRules.geometryValid([
          const WaterTile(14, 16, TileType.straight, 0),
        ]),
        isFalse,
      );
    },
  );
  test('3x3 footprint fits at 13,13 but never beyond the new edge', () {
    expect(
      PathRules.geometryValid(
        [],
        stations: [const StationFootprint(Cell(13, 13), 3, key: 'holdsteg')],
      ),
      isTrue,
    );
    expect(
      PathRules.geometryValid(
        [],
        stations: [const StationFootprint(Cell(14, 13), 3, key: 'holdsteg')],
      ),
      isFalse,
    );
    expect(
      PathRules.geometryValid(
        [],
        stations: [const StationFootprint(Cell(15, 15), 1, key: 'holdsteg')],
      ),
      isTrue,
    );
  });
  test('roads and their plus target continue through the former edge', () {
    const root = StationFootprint(Cell(4, 6), 1, key: 'lookout');
    final roads = [
      for (var x = 5; x <= 13; x++) WaterTile(x, 6, TileType.straight, 0),
    ];
    expect(
      PathRules.targets(roads, TileType.straight, stations: [root]),
      contains(const Cell(14, 6)),
    );
    roads.add(const WaterTile(14, 6, TileType.straight, 0));
    expect(
      PathRules.targets(roads, TileType.straight, stations: [root]),
      contains(const Cell(15, 6)),
    );
    roads.add(const WaterTile(15, 6, TileType.straight, 0));
    expect(
      PathRules.targets(roads, TileType.straight, stations: [root]),
      isEmpty,
    );
  });
  test('196 occupied cells are not full; 256 are full', () {
    const root = StationFootprint(Cell(0, 0), 1, key: 'lookout');
    List<WaterTile> roads(int extent) => [
      for (var y = 0; y < extent; y++)
        for (var x = 0; x < extent; x++)
          if (x != 0 || y != 0) WaterTile(x, y, TileType.straight, 0),
    ];
    final oldFilled = PathRules.stationAvailability(
      roads(14),
      stations: [root],
    );
    expect(oldFilled[1]!.freeCells, 60);
    expect(oldFilled[1]!.failure, isNot(StationDeploymentFailure.boardFull));
    final full = PathRules.stationAvailability(roads(16), stations: [root]);
    expect(full[1]!.freeCells, 0);
    expect(full[1]!.failure, StationDeploymentFailure.boardFull);
  });
  test('controller can pan and focus all the way to the new edge', () async {
    final controller = WaterController(_Store());
    await controller.refresh();
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });
    controller.move(100, 100);
    expect(controller.origin, const Cell(12, 12));
    expect(controller.canMove(1, 0), isFalse);
    controller.showCell(const Cell(15, 15));
    expect(controller.visible(const Cell(15, 15)), isTrue);
    controller.showFootprint(const Cell(13, 13), 3);
    expect(controller.visible(const Cell(15, 15)), isTrue);
    controller.move(-100, -100);
    expect(controller.origin, const Cell(-3, -3));
  });
  test(
    'existing camera scale and positions stay unchanged at multiple zooms',
    () {
      for (final perspective in [false, true]) {
        final projection = perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        for (final zoom in [0.75, 1.0, 1.5]) {
          BoardCamera camera(Rect bounds) => BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 350, 350),
            calibrationSide: 350,
            worldFocus: const Offset(7, 7),
            viewportFocus: projection.project(const Offset(.5, .5)) * 350,
            projection: projection,
            zoom: zoom,
            worldBounds: bounds,
            constrainZoomOut: false,
          );
          final old = camera(const Rect.fromLTWH(0, 0, 14, 14));
          final expanded = camera(const Rect.fromLTWH(0, 0, 16, 16));
          for (final point in [
            const Offset(5.5, 6.5),
            const Offset(7.5, 8.5),
          ]) {
            expect(expanded.project(point), old.project(point));
            expect(expanded.uprightScale(point), old.uprightScale(point));
          }
        }
      }
    },
  );
  for (final perspective in [false, true]) {
    test(
      'new edge is visible and hit-testable at unchanged calibration ($perspective)',
      () async {
        final c = WaterController(_Store());
        await c.refresh();
        addTearDown(() async {
          await c.close();
          c.dispose();
        });
        final projection = perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        final camera = BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 350, 350),
          calibrationSide: 350,
          worldFocus: const Offset(14.5, 14.5),
          viewportFocus: projection.project(const Offset(.5, .5)) * 350,
          projection: projection,
        );
        expect(camera.worldBounds, const Rect.fromLTWH(0, 0, 16, 16));
        for (final cell in [const Cell(14, 14), const Cell(15, 15)]) {
          final screen = camera.project(
            Offset(cell.column + .5, cell.row + .5),
          );
          expect(camera.cellAt(screen), cell);
        }
        expect(camera.cellAt(camera.project(const Offset(16.1, 15.5))), isNull);
        final frame = BoardFrame.capture(c, 350, camera: camera);
        expect(
          frame.visibleCells,
          containsAll([const Cell(14, 14), const Cell(15, 15)]),
        );
      },
    );
  }
}
