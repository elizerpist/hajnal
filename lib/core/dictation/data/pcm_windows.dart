import 'dart:typed_data';

/// Converts 16 kHz, mono, little-endian PCM16 into bounded model windows.
class PcmWindows {
  PcmWindows({this.samplesPerWindow = 16000 * 30})
    : assert(samplesPerWindow > 0),
      _samples = Float32List(samplesPerWindow);

  final int samplesPerWindow;
  Float32List _samples;
  int _length = 0;
  int? _lowByte;

  List<Float32List> add(List<int> bytes) {
    final completed = <Float32List>[];
    for (final byte in bytes) {
      if (_lowByte == null) {
        _lowByte = byte;
        continue;
      }
      final unsigned = _lowByte! | (byte << 8);
      final signed = unsigned >= 32768 ? unsigned - 65536 : unsigned;
      _samples[_length++] = signed / 32768;
      _lowByte = null;
      if (_length == samplesPerWindow) {
        completed.add(_samples);
        _samples = Float32List(samplesPerWindow);
        _length = 0;
      }
    }
    return completed;
  }

  Float32List finish() {
    if (_lowByte != null) throw StateError('Incomplete PCM sample');
    final result = Float32List.sublistView(_samples, 0, _length);
    _samples = Float32List(samplesPerWindow);
    _length = 0;
    return result;
  }
}
