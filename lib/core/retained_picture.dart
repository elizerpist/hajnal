import 'dart:ui' as ui;

/// Owns the engine picture used to retain one independently invalidated layer.
class RetainedPicture {
  RetainedPicture.record(void Function(ui.Canvas) paint)
    : _picture = _record(paint);

  final ui.Picture _picture;

  static ui.Picture _record(void Function(ui.Canvas) paint) {
    final recorder = ui.PictureRecorder();
    paint(ui.Canvas(recorder));
    return recorder.endRecording();
  }

  void draw(ui.Canvas canvas) => canvas.drawPicture(_picture);
  void dispose() => _picture.dispose();
}
