import 'dart:ui' as ui;

/// Submits one colored triangle mesh through the engine rendering boundary.
void drawColoredTriangles(
  ui.Canvas canvas,
  List<ui.Offset> points,
  List<ui.Color> colors,
) => _draw(
  canvas,
  ui.Vertices(ui.VertexMode.triangles, points, colors: colors),
  ui.Paint()..isAntiAlias = false,
);

/// The same mesh owner submits texture coordinates without per-face layers.
void drawTexturedTriangles(
  ui.Canvas canvas,
  List<ui.Offset> points,
  List<ui.Offset> textureCoordinates,
  ui.Paint paint,
) => _draw(
  canvas,
  ui.Vertices(
    ui.VertexMode.triangles,
    points,
    textureCoordinates: textureCoordinates,
  ),
  paint,
);

void _draw(ui.Canvas canvas, ui.Vertices mesh, ui.Paint paint) {
  try {
    canvas.drawVertices(mesh, ui.BlendMode.srcOver, paint);
  } finally {
    mesh.dispose();
  }
}
