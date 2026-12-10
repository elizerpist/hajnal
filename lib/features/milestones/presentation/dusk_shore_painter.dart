import 'package:flutter/rendering.dart';

import '../../../core/colored_triangles.dart';
import 'board_camera.dart';
import 'dusk_materials.dart';
import 'dusk_surface.dart';

/// One textured mesh; UVs come from the uncropped world contour, never the camera.
void paintDuskShore(
  Canvas canvas,
  Iterable<DuskShoreEdge> edges,
  DuskMaterials materials,
  BoardCamera camera, {
  required bool perspective,
  int Function()? diagnosticNow,
  void Function(Map<String, Object?>)? onStats,
}) {
  final started = diagnosticNow?.call();
  var visited = 0;
  final positions = <Offset>[];
  final uv = <Offset>[];
  final drop = Offset(0, camera.calibrationSide * camera.zoom / 7 * .14);
  for (final edge in edges) {
    if (started != null) visited++;
    final a = camera.project(edge.a / 128), b = camera.project(edge.b / 128);
    final normal =
        camera.project(((edge.a + edge.b) / 2 + edge.outward * 3) / 128) -
        camera.project((edge.a + edge.b) / 256);
    if (perspective && normal.dy < -1e-9) continue;
    final c = perspective
        ? b + drop
        : camera.project((edge.b + edge.outward * materials.rimDepth) / 128);
    final d = perspective
        ? a + drop
        : camera.project((edge.a + edge.outward * materials.rimDepth) / 128);
    final bounds = Rect.fromPoints(a, c).expandToInclude(Rect.fromPoints(b, d));
    if (!bounds.overlaps(camera.viewport.inflate(2))) continue;
    final u0 = edge.start / materials.shoreRepeat * materials.rock.width;
    final u1 = edge.end / materials.shoreRepeat * materials.rock.width;
    final v = materials.rock.height.toDouble();
    positions.addAll([a, b, c, a, c, d]);
    uv.addAll([
      Offset(u0, 0),
      Offset(u1, 0),
      Offset(u1, v),
      Offset(u0, 0),
      Offset(u1, v),
      Offset(u0, v),
    ]);
  }
  final meshUs = started == null ? null : diagnosticNow!() - started;
  void report() => onStats?.call({
    'shore_mesh_us': meshUs,
    'shore_edges_visited': visited,
    'shore_vertices': positions.length,
    'shore_submit_us': started == null
        ? null
        : diagnosticNow!() - started - meshUs!,
  });
  if (positions.isEmpty) {
    report();
    return;
  }
  drawTexturedTriangles(
    canvas,
    positions,
    uv,
    Paint()
      ..isAntiAlias = false
      ..filterQuality = FilterQuality.low
      ..shader = materials.rock.shader(
        TileMode.repeated,
        TileMode.clamp,
        Matrix4.identity().storage,
      ),
  );
  report();
}
