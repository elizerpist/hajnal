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

/// Owns a reusable engine mesh. Construction and disposal happen outside paint.
class PreparedTexturedTriangles {
  PreparedTexturedTriangles(
    List<ui.Offset> points,
    List<ui.Offset> textureCoordinates,
  ) : _mesh = ui.Vertices(
        ui.VertexMode.triangles,
        points,
        textureCoordinates: textureCoordinates,
      );

  final ui.Vertices _mesh;
  bool _disposed = false;

  void draw(ui.Canvas canvas, ui.Paint paint) {
    if (_disposed) throw StateError('The prepared triangle mesh is disposed');
    _submit(canvas, _mesh, paint);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _mesh.dispose();
  }
}

void _submit(ui.Canvas canvas, ui.Vertices mesh, ui.Paint paint) =>
    canvas.drawVertices(mesh, ui.BlendMode.srcOver, paint);

void _draw(ui.Canvas canvas, ui.Vertices mesh, ui.Paint paint) {
  try {
    _submit(canvas, mesh, paint);
  } finally {
    mesh.dispose();
  }
}
