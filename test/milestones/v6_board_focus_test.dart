import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_focus.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';

BoardCamera cameraFor(
  Cell origin, {
  Size viewport = const Size(380, 380),
  double zoom = 1,
  bool perspective = false,
  List<Rect> occlusions = const [],
}) => BoardCamera(
  viewport: Offset.zero & viewport,
  calibrationSide: 380,
  worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
  viewportFocus: Offset(viewport.width / 2, viewport.height / 2),
  projection: perspective
      ? BoardProjection.perspective()
      : BoardProjection.flat(),
  zoom: zoom,
  occlusions: occlusions,
);

bool visible(BoardCamera camera, Offset world) =>
    camera.tryUnproject(camera.project(world)) != null;

Offset gateTarget(StationGate gate) =>
    Offset(gate.neighbor.column + .5, gate.neighbor.row + .5);

StationFocusData focusView(
  StationFootprint station, [
  Iterable<StationGate>? gates,
]) => StationFocusData(
  station.anchor,
  station.size,
  (gates ?? station.gates).map(
    (gate) => StationGateView(gate.cell, gate.neighbor, gate.side),
  ),
);

class _FocusStore implements WaterBoardStore {
  _FocusStore(this.board);
  final WaterState board;
  @override
  Future<WaterState> load() async => board;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('controller exposes an immutable, usable gate view for focus', () async {
    final controller = WaterController(
      _FocusStore(
        WaterState({}, [const WaterTile(3, 7, TileType.straight, 1)]),
      ),
    );
    await controller.refresh();
    StationFocusData? captured;
    controller.stationFocusResolver = (station, origin) {
      captured = station;
      return origin;
    };
    controller.showFootprint(const Cell(2, 7), 1, key: 'lookout');
    expect(captured!.anchor, const Cell(2, 7));
    expect(captured!.size, 1);
    expect(
      captured!.gates,
      isEmpty,
      reason: 'vertical road cannot join the east gate',
    );
    expect(
      () =>
          captured!.gates.add(const StationGateView(Cell(2, 7), Cell(3, 7), 1)),
      throwsUnsupportedError,
    );
    controller.dispose();
  });

  test(
    'keeps origin when the complete station and its entrance are visible',
    () {
      const origin = Cell(0, 0);
      const station = StationFootprint(Cell(3, 3), 1, key: 'lookout');
      expect(
        focusBoardOnStation(
          camera: cameraFor(origin),
          origin: origin,
          station: focusView(station),
        ),
        origin,
      );
    },
  );

  test('moves the minimum whole number of cells to reveal the entrance', () {
    const origin = Cell(0, 0);
    const station = StationFootprint(Cell(8, 3), 1, key: 'lookout');
    expect(
      focusBoardOnStation(
        camera: cameraFor(origin),
        origin: origin,
        station: focusView(station),
      ),
      const Cell(3, 0),
    );
    expect(
      focusBoardOnStation(
        camera: cameraFor(origin, zoom: 2),
        origin: origin,
        station: focusView(station),
      ),
      const Cell(5, 0),
    );
  });

  test(
    'avoids HUD covering the gate using the closest deterministic origin',
    () {
      const origin = Cell(2, 2);
      const station = StationFootprint(Cell(4, 4), 1, key: 'lookout');
      const hud = [Rect.fromLTWH(180, 120, 40, 35)];
      final start = cameraFor(origin, occlusions: hud);
      expect(visible(start, gateTarget(station.gates.single)), isFalse);
      final result = focusBoardOnStation(
        camera: start,
        origin: origin,
        station: focusView(station),
      );
      final again = focusBoardOnStation(
        camera: start,
        origin: origin,
        station: focusView(station),
      );
      expect(result, again);
      expect(result, const Cell(2, 1));
      expect(
        (result.column - origin.column).abs() + (result.row - origin.row).abs(),
        1,
      );
      expect(
        visible(
          cameraFor(result, occlusions: hud),
          gateTarget(station.gates.single),
        ),
        isTrue,
      );
    },
  );

  for (final perspective in [false, true]) {
    for (final zoom in [1.0, 1.5, 2.0]) {
      for (final viewport in [const Size(380, 380), const Size(412, 700)]) {
        test(
          'station and open gate at world edges: 3D=$perspective zoom=$zoom viewport=$viewport',
          () {
            for (final anchor in [const Cell(0, 0), const Cell(13, 13)]) {
              const origin = Cell(3, 3);
              final station = StationFootprint(anchor, 3, key: 'garden_cinema');
              final input = cameraFor(
                origin,
                viewport: viewport,
                zoom: zoom,
                perspective: perspective,
                occlusions: const [Rect.fromLTWH(0, 0, 48, 48)],
              );
              final result = focusBoardOnStation(
                camera: input,
                origin: origin,
                station: focusView(station),
              );
              expect(result.column, inInclusiveRange(-3, WaterBoard.size - 4));
              expect(result.row, inInclusiveRange(-3, WaterBoard.size - 4));
              final camera = cameraFor(
                result,
                viewport: viewport,
                zoom: zoom,
                perspective: perspective,
                occlusions: const [Rect.fromLTWH(0, 0, 48, 48)],
              );
              final usable = station.gates.where(
                (gate) =>
                    gate.neighbor.column >= 0 &&
                    gate.neighbor.column < WaterBoard.size &&
                    gate.neighbor.row >= 0 &&
                    gate.neighbor.row < WaterBoard.size,
              );
              expect(
                usable.any((gate) => visible(camera, gateTarget(gate))),
                isTrue,
              );
              expect(
                visible(camera, Offset(anchor.column + 1.5, anchor.row + 1.5)),
                isTrue,
              );
            }
          },
        );
      }
    }
  }

  test('when footprint cannot fit, entrance takes priority over center', () {
    const origin = Cell(0, 0);
    const station = StationFootprint(Cell(4, 4), 3, key: 'lookout');
    const viewport = Size(180, 180);
    final result = focusBoardOnStation(
      camera: cameraFor(origin, viewport: viewport, zoom: 2),
      origin: origin,
      station: focusView(station),
    );
    final resultCamera = cameraFor(result, viewport: viewport, zoom: 2);
    expect(visible(resultCamera, gateTarget(station.gates.single)), isTrue);
  });

  test('an explicitly selected gate takes priority over all other gates', () {
    const origin = Cell(0, 0);
    const station = StationFootprint(Cell(8, 6), 3, key: 'garden_cinema');
    final west = station.gates.singleWhere((gate) => gate.side == 3);
    final result = focusBoardOnStation(
      camera: cameraFor(origin, zoom: 2),
      origin: origin,
      station: focusView(station, [west]),
    );
    expect(visible(cameraFor(result, zoom: 2), gateTarget(west)), isTrue);
  });

  test(
    'two-cell lookout fits with its east gate at all zooms and projections',
    () {
      const origin = Cell(3, 3);
      const station = StationFootprint(Cell(7, 7), 2, key: 'lookout');
      for (final perspective in [false, true]) {
        for (final zoom in [1.0, 1.5, 2.0]) {
          final result = focusBoardOnStation(
            camera: cameraFor(origin, zoom: zoom, perspective: perspective),
            origin: origin,
            station: focusView(station),
          );
          final camera = cameraFor(
            result,
            zoom: zoom,
            perspective: perspective,
          );
          expect(visible(camera, const Offset(8, 8)), isTrue);
          expect(visible(camera, gateTarget(station.gates.single)), isTrue);
        }
      }
    },
  );

  test('2x compact lookout at 8,8 reveals the east gate at 11.5,8.5', () {
    const origin = Cell(3, 3);
    const station = StationFootprint(Cell(8, 8), 3, key: 'lookout');
    final result = focusBoardOnStation(
      camera: cameraFor(origin, zoom: 2),
      origin: origin,
      station: focusView(station),
    );
    expect(
      visible(cameraFor(result, zoom: 2), const Offset(11.5, 8.5)),
      isTrue,
    );
  });
}
