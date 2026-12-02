import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/dictation/data/pcm_windows.dart';
import 'package:hajnal/core/dictation/data/pcm_window_worker.dart';

void main() {
  test('PCM16 is decoded across packet boundaries and emitted in windows', () {
    final windows = PcmWindows(samplesPerWindow: 3);
    expect(windows.add([0, 0, 255]), isEmpty);
    final first = windows.add([127, 0, 128, 0]);
    expect(first, hasLength(1));
    expect(first.single[0], 0);
    expect(first.single[1], closeTo(32767 / 32768, 0.00001));
    expect(first.single[2], -1);
    windows.add([64]);
    expect(windows.finish(), [0.5]);
  });
  test('worker emits complete and final PCM windows in order', () async {
    final actual = <List<double>>[];
    final worker = await PcmWindowWorker.start(actual.add, samplesPerWindow: 2);
    worker.add([0, 0, 0]);
    worker.add([64, 0, 128]);
    await worker.finish();
    expect(actual, [
      [0, 0.5],
      [-1],
    ]);
  });
}
