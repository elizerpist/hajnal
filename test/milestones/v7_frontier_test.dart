import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_focus.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';

class FocusStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 1},
    [const WaterTile(4, 3, TileType.straight, 0)],
    stations: const {'lookout': StationState('lookout', Cell(3, 3), 1, true)},
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FrontierStore implements MultiStationWaterBoardStore {
  final counts = <TileType, int>{
    TileType.straight: 13,
    TileType.curve: 11,
    TileType.tee: 8,
  };
  final roads = <WaterTile>[
    const WaterTile(3, 7, TileType.straight, 0),
    const WaterTile(4, 7, TileType.curve, 3),
  ];
  final stations = <String, StationState>{
    'lookout': const StationState('lookout', Cell(2, 7), 1, true),
  };
  int revision = 0;
  List<StationFootprint> get footprints => [
    for (final s in stations.values)
      StationFootprint(s.anchor, s.size, key: s.key),
  ];
  @override
  Future<WaterState> load() async =>
      WaterState(counts, roads, stations: stations, revision: revision);
  @override
  Future<Cell?> deployStation(
    String key,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  }) async {
    const anchor = Cell(2, 9);
    if (!PathRules.cinemaCandidates(
      roads,
      stations: footprints,
      milestone: vampireCastle,
      size: size,
    ).contains(anchor)) {
      return null;
    }
    stations[key] = StationState(key, anchor, size, false);
    revision++;
    return anchor;
  }

  @override
  Future<StationDeploymentResult> deployStationResult(
    String key,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  }) async {
    final cell = await deployStation(
      key,
      preview,
      expectedRevision: expectedRevision,
      size: size,
      previewType: previewType,
      previewTurns: previewTurns,
    );
    return StationDeploymentResult(
      cell != null,
      expectedRevision ?? revision,
      cell == null ? null : await load(),
      cell: cell,
      failure: cell == null ? StationDeploymentFailure.noFootprint : null,
    );
  }

  @override
  Future<PlaceResult> place(
    int x,
    int y,
    TileType type,
    int turns, {
    int? expectedRevision,
  }) async {
    if (!(PathRules.targets(
          roads,
          type,
          stations: footprints,
        )[Cell(x, y)]?.contains(turns) ??
        false)) {
      return PlaceResult.invalid;
    }
    if (counts[type] == 0) return PlaceResult.empty;
    roads.add(WaterTile(x, y, type, turns));
    counts[type] = counts[type]! - 1;
    revision++;
    return PlaceResult.placed;
  }

  @override
  Future<void> add(TileType type) async {
    counts[type] = counts[type]! + 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RejectedStationStore extends FrontierStore {
  @override
  Future<Cell?> deployStation(
    String key,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  }) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (key, name) in [
    ('leghajokikoto', 'Léghajókikötő'),
    ('viharkertesz', 'Viharkertész'),
  ]) {
    test('a failed $key placement names the actual station', () async {
      final controller = WaterController(RejectedStationStore());
      await controller.refresh();
      await controller.deployStation(key, requestedSize: 3);
      expect(controller.message, contains(name));
      expect(controller.message, isNot(contains('Kilátó')));
      controller.dispose();
    });
  }
  test(
    'D=3 station leaves the other-type frontier visible and selectable',
    () async {
      final store = FrontierStore();
      final c = WaterController(store);
      await c.refresh();
      expect(c.selected, TileType.straight);
      await c.deployStation('vampirkastely', requestedSize: 3);
      const end = Cell(4, 8);
      expect(c.targets, isEmpty);
      expect(c.fullyClosed, isFalse);
      expect(
        BoardFrame.capture(c, 350).targets.keys,
        contains(end),
        reason: 'frame must include geometrically valid cells for all types',
      );
      c.selectPlaced(const Cell(2, 9));
      expect(BoardFrame.capture(c, 350).targets.keys, contains(end));
      c.closeSelection();
      c.select(end);
      expect(c.target, end);
      expect(c.canPlace, isFalse);
      c.selectType(TileType.curve);
      expect(c.target, end);
      expect(c.canPlace, isTrue);
      final before = store.counts[TileType.curve];
      await c.confirm();
      expect(store.counts[TileType.curve], before! - 1);
      expect(store.roads.last.column, 4);
      expect(store.roads.last.row, 8);
      c.dispose();
    },
  );

  test(
    'stock changes do not close geometry and a sole type is selected',
    () async {
      final store = FrontierStore();
      store.counts[TileType.curve] = 0;
      store.counts[TileType.tee] = 0;
      final c = WaterController(store);
      await c.refresh();
      await c.deployStation('vampirkastely', requestedSize: 3);
      const end = Cell(4, 8);
      expect(c.geometricTargets.keys, contains(end));
      expect(c.targetHasStock(end), isFalse);
      expect(c.fullyClosed, isFalse);
      c.select(end);
      expect(c.target, isNull);
      await c.add(TileType.curve);
      expect(c.targetHasStock(end), isTrue);
      c.select(end);
      expect(c.selected, TileType.curve);
      expect(c.target, end);
      expect(c.canPlace, isTrue);
      c.dispose();
    },
  );

  test('station camera focus sees the committed topology', () async {
    final store = FrontierStore();
    final c = WaterController(store);
    await c.refresh();
    var focusCalls = 0;
    c.stationFocusResolver = (station, origin) {
      focusCalls++;
      expect(c.state!.stations['vampirkastely']?.anchor, const Cell(2, 9));
      expect(c.geometricTargets.keys, contains(const Cell(4, 8)));
      return origin;
    };
    await c.deployStation('vampirkastely', requestedSize: 3);
    expect(focusCalls, 1);
    c.dispose();
  });

  for (final perspective in [false, true]) {
    test(
      'station focus exposes nearby endpoint outside HUD, 3D=$perspective',
      () async {
        final c = WaterController(FocusStore());
        await c.refresh();
        while (c.origin.column > 0) {
          c.move(-1, 0);
        }
        while (c.origin.row > 0) {
          c.move(0, -1);
        }
        final projection = perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        BoardCamera camera(Cell origin, List<Rect> occlusions) => BoardCamera(
          viewport: const Rect.fromLTWH(0, 0, 350, 350),
          calibrationSide: 350,
          worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
          viewportFocus: projection.project(const Offset(.5, .5)) * 350,
          projection: projection,
          occlusions: occlusions,
        );
        const endpoint = Offset(5.5, 3.5);
        final hidden = camera(c.origin, const []).project(endpoint);
        final hud = [Rect.fromCenter(center: hidden, width: 36, height: 36)];
        c.stationFocusResolver = (station, origin) => focusBoardOnStation(
          camera: camera(origin, hud),
          origin: origin,
          station: station,
        );
        c.showFootprint(const Cell(3, 3), 1, key: 'lookout');
        final visible = camera(c.origin, hud);
        expect(visible.tryUnproject(visible.project(endpoint)), isNotNull);
        final moved = c.origin;
        c.move(1, 0);
        expect(c.origin, Cell(moved.column + 1, moved.row));
        c.dispose();
      },
    );
  }
}
