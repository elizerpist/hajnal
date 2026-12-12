import 'dart:ui' as ui;

/// Owns the engine picture used to retain one independently invalidated layer.
class RetainedPicture {
  RetainedPicture.fromPicture(this._picture);

  RetainedPicture.record(void Function(ui.Canvas) paint, {ui.Rect? bounds})
    : _picture = _record(paint, bounds);

  final ui.Picture _picture;

  static ui.Picture _record(void Function(ui.Canvas) paint, ui.Rect? bounds) {
    final recorder = ui.PictureRecorder();
    paint(ui.Canvas(recorder, bounds));
    return recorder.endRecording();
  }

  void draw(ui.Canvas canvas, {ui.Offset origin = ui.Offset.zero}) {
    if (origin == ui.Offset.zero) {
      canvas.drawPicture(_picture);
      return;
    }
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.drawPicture(_picture);
    canvas.restore();
  }

  void dispose() => _picture.dispose();
}
