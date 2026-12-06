import 'package:flutter/rendering.dart';

import '../domain/water_view_data.dart';
import 'board_camera.dart';

/// The nearest legal integer origin that reveals the station and an open gate.
/// If the whole station cannot fit, an entrance takes priority over its center.
/// Equal-distance choices use row, then column order.
Cell focusBoardOnStation({
  required BoardCamera camera,
  required Cell origin,
  required StationFocusData station,
}) {
  final gates = station.gates
      .where((gate) => camera.worldBounds.contains(_gateTarget(gate)))
      .toList(growable: false);
  final xMin = (camera.worldBounds.left - 3).ceil();
  final xMax = (camera.worldBounds.right - 4).floor();
  final yMin = (camera.worldBounds.top - 3).ceil();
  final yMax = (camera.worldBounds.bottom - 4).floor();

  var best = origin;
  var bestScore = -1;
  var bestDistance = 1 << 30;
  for (var y = yMin; y <= yMax; y++) {
    for (var x = xMin; x <= xMax; x++) {
      final candidate = BoardCamera(
        viewport: camera.viewport,
        calibrationSide: camera.calibrationSide,
        worldFocus: Offset(x + 3.5, y + 3.5),
        viewportFocus: camera.viewportFocus,
        projection: camera.projection,
        zoom: camera.zoom,
        worldBounds: camera.worldBounds,
        occlusions: camera.occlusions,
      );
      final endpointVisible = station.nearbyEndpoints.any(
        (cell) => _visible(candidate, Offset(cell.column + .5, cell.row + .5)),
      );
      final score =
          _score(candidate, station, gates) + (endpointVisible ? 4 : 0);
      final distance = (x - origin.column).abs() + (y - origin.row).abs();
      if (score > bestScore ||
          (score == bestScore && distance < bestDistance)) {
        bestScore = score;
        bestDistance = distance;
        best = Cell(x, y);
      }
    }
  }
  return best;
}

Offset _gateTarget(StationGateView gate) =>
    Offset(gate.neighbor.column + .5, gate.neighbor.row + .5);

Offset _gateEdge(StationGateView gate) => Offset(
  gate.cell.column + const [.5, 1.0, .5, 0.0][gate.side],
  gate.cell.row + const [0.0, .5, 1.0, .5][gate.side],
);

bool _visible(BoardCamera camera, Offset world) {
  final actual = camera.tryUnproject(camera.project(world));
  return actual != null && (actual - world).distanceSquared < 1e-10;
}

int _score(
  BoardCamera camera,
  StationFocusData station,
  List<StationGateView> gates,
) {
  final center = Offset(
    station.anchor.column + station.size / 2,
    station.anchor.row + station.size / 2,
  );
  final centerVisible = _visible(camera, center);
  final gateVisible = gates.any(
    (gate) =>
        _visible(camera, _gateEdge(gate)) &&
        _visible(camera, _gateTarget(gate)),
  );
  if ((gateVisible || gates.isEmpty) &&
      _completeFootprintVisible(camera, station)) {
    return 3;
  }
  if (gateVisible && centerVisible) return 2;
  if (gateVisible) return 1;
  return centerVisible ? 0 : -1;
}

bool _completeFootprintVisible(BoardCamera camera, StationFocusData station) {
  const epsilon = 1e-7;
  final left = station.anchor.column.toDouble();
  final top = station.anchor.row.toDouble();
  final right = left + station.size;
  final bottom = top + station.size;
  final corners = [
    Offset(left + epsilon, top + epsilon),
    Offset(right - epsilon, top + epsilon),
    Offset(right - epsilon, bottom - epsilon),
    Offset(left + epsilon, bottom - epsilon),
  ];
  if (!corners.every((point) => _visible(camera, point))) return false;
  final shape = Path()..addPolygon(corners.map(camera.project).toList(), true);
  for (final hud in camera.occlusions) {
    if (!hud.overlaps(shape.getBounds())) continue;
    final covered = Path.combine(
      PathOperation.intersect,
      shape,
      Path()..addRect(hud),
    );
    if (!covered.getBounds().isEmpty) return false;
  }
  return true;
}
