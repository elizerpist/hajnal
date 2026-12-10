import 'dart:ui' as ui;

/// Submits one colored triangle mesh through the engine rendering boundary.
void drawColoredTriangles(
  ui.Canvas canvas,
  List<ui.Offset> points,
  List<ui.Color> colors,
) {
  canvas.drawVertices(
    ui.Vertices(ui.VertexMode.triangles, points, colors: colors),
    ui.BlendMode.srcOver,
    ui.Paint()..isAntiAlias = false,
  );
}
