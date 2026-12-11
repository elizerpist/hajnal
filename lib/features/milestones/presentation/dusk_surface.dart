import 'dart:math' as math;
import 'package:flutter/rendering.dart';

import '../domain/water_view_data.dart';
import 'board_land_shapes.dart';
import 'dusk_materials.dart';
import 'forest_geometry.dart';

typedef BasicLandPiece = ({Cell cell, String road, int turns, bool preview});
typedef LegacyCinemaLand = ({Cell cell, int extent, String asset});
typedef DuskShoreEdge = ({
  Offset a,
  Offset b,
  Offset outward,
  double start,
  double end,
});

/// Derived dry geometry only. Existing forest fragments and bridges are inputs.
class DuskSurface {
  DuskSurface(
    ForestGeometry geometry,
    List<BasicLandPiece> basic,
    LegacyCinemaLand? cinema,
    DuskMaterials materials, {
    Cell? previewCell,
    int Function()? diagnosticNow,
    void Function(Map<String, Object?>)? onPrepared,
  }) {
    final started = diagnosticNow?.call();
    var unionUs = 0, unionCount = 0, containsUs = 0, containsCount = 0;
    var artworkMaskUs = 0, portBuildUs = 0;
    bool contains(Path path, Offset point) {
      if (diagnosticNow == null) return path.contains(point);
      final begin = diagnosticNow();
      final result = path.contains(point);
      containsUs += diagnosticNow() - begin;
      containsCount++;
      return result;
    }

    final ports = <Offset, Map<int, ({Path land, bool extra})>>{};
    Path unite(Path a, Path b) {
      final begin = diagnosticNow?.call();
      final result = Path.combine(PathOperation.union, a, b);
      if (begin != null) {
        unionUs += diagnosticNow!() - begin;
        unionCount++;
      }
      return result;
    }

    void addPorts(
      Path land,
      Cell cell,
      int extent,
      int turns,
      Iterable<({Offset point, int side, String surface})> gates,
      bool extra,
    ) {
      for (final gate in gates.where((gate) => gate.surface == 'earth')) {
        var point = gate.point;
        for (var i = 0; i < turns % 4; i++) {
          point = Offset(extent * 128 - point.dy, point.dx);
        }
        point += Offset(cell.column * 128.0, cell.row * 128.0);
        (ports[point] ??= {})[(gate.side + turns) % 4] = (
          land: land,
          extra: extra,
        );
      }
    }

    Path world(Path path, Cell cell, int extent, int turns) {
      final far = extent * 128.0;
      final matrix = Matrix4.identity()
        ..translateByDouble(
          cell.column * 128 + far / 2,
          cell.row * 128 + far / 2,
          0,
          1,
        )
        ..rotateZ(turns * math.pi / 2)
        ..translateByDouble(-far / 2, -far / 2, 0, 1);
      return path.transform(matrix.storage);
    }

    for (final piece in geometry.pieces.where(
      (piece) => piece.cell != previewCell,
    )) {
      final art = geometry.catalog.artworks[piece.artworkId]!;
      final maskStarted = diagnosticNow?.call();
      var local = parseForestPath(art.land);
      for (final cut in art.waterCuts) {
        local = Path.combine(
          PathOperation.difference,
          local,
          parseForestPath(cut),
        );
      }
      if (maskStarted != null) artworkMaskUs += diagnosticNow!() - maskStarted;
      final portStarted = diagnosticNow?.call();
      addPorts(
        world(local, piece.cell, art.extent, piece.turns),
        piece.cell,
        art.extent,
        piece.turns,
        art.ports,
        false,
      );
      if (portStarted != null) portBuildUs += diagnosticNow!() - portStarted;
    }
    final extraStarted = diagnosticNow?.call();
    var extra = Path();
    Path? cinemaLand;
    for (final piece in basic.where((piece) => !piece.preview)) {
      final land = materials.basicLand.shift(
        Offset(piece.cell.column * 128.0, piece.cell.row * 128.0),
      );
      extra = unite(extra, land);
      final id = switch (piece.road.split('/').last) {
        'road_straight.svg' => 'straight_meadow',
        'road_curve.svg' => 'curve_meadow',
        'road_tee.svg' => 'tee_glade',
        _ => null,
      };
      if (id != null) {
        addPorts(
          land,
          piece.cell,
          1,
          piece.turns,
          geometry.catalog.artworks[id]!.ports,
          true,
        );
      }
    }
    if (cinema != null) {
      final land = legacyCinemaOutline(
        cinema.extent == 2,
      ).shift(Offset(cinema.cell.column * 128.0, cinema.cell.row * 128.0));
      cinemaLand = land;
      extra = unite(extra, land);
      final far = cinema.extent * 128.0;
      final southWest = cinema.extent == 1 ? 64.0 : 192.0;
      addPorts(land, cinema.cell, cinema.extent, 0, [
        (point: const Offset(64, 0), side: 0, surface: 'earth'),
        (point: Offset(far, 64), side: 1, surface: 'earth'),
        (point: Offset(southWest, far), side: 2, surface: 'earth'),
        (point: Offset(0, southWest), side: 3, surface: 'earth'),
      ], true);
    }
    const normals = [Offset(0, -1), Offset(1, 0)];
    for (final entry in ports.entries) {
      for (var side = 0; side < 2; side++) {
        final a = entry.value[side], b = entry.value[side + 2];
        if (a == null || b == null || (!a.extra && !b.extra)) continue;
        final normal = normals[side];
        final tangent = Offset(-normal.dy, normal.dx);
        // Both actual dry cross-sections bound the shoulder, not the road stroke.
        ({double width, double depth}) crossSection(Path land, Offset inward) {
          final limit = identical(land, cinemaLand) ? 96.0 : 40.0;
          for (var depth = 40.0; depth <= limit; depth += 8) {
            final center = entry.key + inward * depth;
            if (!contains(land, center)) continue;
            var width = 0.0;
            for (var w = 1.0; w <= 64; w++) {
              if (!contains(land, center + tangent * w) ||
                  !contains(land, center - tangent * w)) {
                break;
              }
              width = w;
            }
            if (width > 9) return (width: width, depth: depth);
          }
          return (width: 0, depth: 0);
        }

        final first = crossSection(a.land, -normal);
        final second = crossSection(b.land, normal);
        if (first.width == 0 || second.width == 0) continue;
        extra = unite(
          extra,
          Path()..addPolygon([
            entry.key - normal * first.depth - tangent * first.width,
            entry.key - normal * first.depth + tangent * first.width,
            entry.key + normal * second.depth + tangent * second.width,
            entry.key + normal * second.depth - tangent * second.width,
          ], true),
        );
      }
    }
    extraLand = extra;
    final extraUs = extraStarted == null
        ? null
        : diagnosticNow!() - extraStarted;
    final geometryStarted = diagnosticNow?.call();
    final geometryLand = geometry.land;
    final geometryUs = geometryStarted == null
        ? null
        : diagnosticNow!() - geometryStarted;
    final land = unite(geometryLand, extra);
    final edges = <DuskShoreEdge>[];
    final contourStarted = diagnosticNow?.call();
    // Extract the complete world contour once, before projection or culling.
    for (final metric in land.computeMetrics()) {
      var distance = 0.0;
      var a = metric.getTangentForOffset(0)!.position;
      while (distance < metric.length) {
        final end = math.min(distance + 5, metric.length);
        final b = metric.getTangentForOffset(end)!.position;
        final direction = b - a;
        if (direction.distance > 1e-6) {
          var outward =
              Offset(-direction.dy, direction.dx) / direction.distance;
          if (contains(land, (a + b) / 2 + outward)) outward = -outward;
          edges.add((a: a, b: b, outward: outward, start: distance, end: end));
        }
        a = b;
        distance = end;
      }
    }
    shore = List.unmodifiable(edges);
    if (started != null) {
      onPrepared?.call({
        'surface_total_us': diagnosticNow!() - started,
        'surface_geometry_land_us': geometryUs,
        'surface_artwork_mask_us': artworkMaskUs,
        'surface_port_build_us': portBuildUs,
        'surface_extra_mask_us': extraUs,
        'surface_union_us': unionUs,
        'surface_union_count': unionCount,
        'surface_contour_us': diagnosticNow() - contourStarted!,
        'surface_contains_us': containsUs,
        'surface_contains_count': containsCount,
        'surface_edges': edges.length,
        'surface_measurement':
            'phase costs; union/contains are nested; includes diagnostic overhead',
      });
    }
  }
  late final Path extraLand;
  late final List<DuskShoreEdge> shore;
}
