import 'package:flutter/rendering.dart';

import '../../../core/colored_triangles.dart';
import 'board_camera.dart';
import 'dusk_materials.dart';
import 'dusk_surface.dart';

/// Projects an already selected edge list before the paint phase.
PreparedDuskShoreMesh prepareDuskShoreMesh(
  Iterable<DuskShoreEdge> edges,
  DuskMaterials materials,
  BoardCamera camera, {
  required bool perspective,
  int Function()? diagnosticNow,
}) {
  final started = diagnosticNow?.call();
  var visited = 0;
  final positions = <Offset>[];
  final uv = <Offset>[];
  final drop = Offset(0, camera.calibrationSide * camera.zoom / 7 * .14);
  for (final edge in edges) {
    visited++;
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
  final mesh = positions.isEmpty
      ? null
      : PreparedTexturedTriangles(positions, uv);
  final paint = positions.isEmpty
      ? null
      : (Paint()
          ..isAntiAlias = false
          ..filterQuality = FilterQuality.low
          ..shader = materials.rock.shader(
            TileMode.repeated,
            TileMode.clamp,
            Matrix4.identity().storage,
          ));
  return PreparedDuskShoreMesh._(
    mesh,
    paint,
    visited,
    positions.length,
    started == null ? null : diagnosticNow!() - started,
  );
}

/// Owns camera-specific native vertices and their material until replacement.
class PreparedDuskShoreMesh {
  PreparedDuskShoreMesh._(
    this._mesh,
    this._paint,
    this.visitedEdges,
    this.vertexCount,
    this.prepareUs,
  );
  final PreparedTexturedTriangles? _mesh;
  final Paint? _paint;
  final int visitedEdges, vertexCount;
  final int? prepareUs;
  bool _disposed = false;

  void paint(
    Canvas canvas, {
    int Function()? diagnosticNow,
    void Function(Map<String, Object?>)? onStats,
  }) {
    if (_disposed) throw StateError('The prepared shore mesh is disposed');
    final started = diagnosticNow?.call();
    if (_mesh != null) _mesh.draw(canvas, _paint!);
    onStats?.call({
      'shore_mesh_us': prepareUs,
      'shore_mesh_phase': 'before_paint',
      'shore_edges_visited': visitedEdges,
      'shore_vertices': vertexCount,
      'shore_submit_us': started == null ? null : diagnosticNow!() - started,
    });
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _mesh?.dispose();
  }
}

/// Diagnostic baseline: retain the original eager mesh lifetime and signature.
void paintDuskShore(
  Canvas canvas,
  Iterable<DuskShoreEdge> edges,
  DuskMaterials materials,
  BoardCamera camera, {
  required bool perspective,
  int Function()? diagnosticNow,
  void Function(Map<String, Object?>)? onStats,
}) {
  final mesh = prepareDuskShoreMesh(
    edges,
    materials,
    camera,
    perspective: perspective,
    diagnosticNow: diagnosticNow,
  );
  try {
    mesh.paint(
      canvas,
      diagnosticNow: diagnosticNow,
      onStats: onStats == null
          ? null
          : (stats) => onStats({...stats, 'shore_mesh_phase': 'paint'}),
    );
  } finally {
    mesh.dispose();
  }
}
