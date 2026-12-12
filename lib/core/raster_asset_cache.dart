import 'dart:async';
import 'async/serial_preparation.dart';
import 'raster_image.dart';

/// Serial decoding, byte-bounded LRU, with the current viewport pinned.
class RasterAssetCache {
  RasterAssetCache(
    this.load,
    this.changed, {
    this.maximumBytes = 24 * 1024 * 1024,
  });
  final Future<RasterImage> Function(String) load;
  final void Function() changed;
  final int maximumBytes;
  final _images = <String, RasterImage>{};
  Set<String> _wanted = {};
  Future<void> _queue = Future.value();
  int _revision = 0;
  bool _disposed = false;
  int bytes = 0, misses = 0, decodes = 0;
  int get length => _images.length;
  RasterImage? operator [](String asset) => _images[asset];

  Future<void> prepare(Set<String> wanted) {
    if (_disposed) return Future.value();
    _wanted = Set.of(wanted);
    for (final asset in wanted) {
      final image = _images.remove(asset);
      if (image != null) _images[asset] = image;
    }
    final revision = ++_revision;
    if (wanted.every(_images.containsKey)) return Future.value();
    final task = _queue.then(
      (_) => prepareSerially(wanted, (asset) async {
        if (_images.containsKey(asset)) return;
        misses++;
        final image = await load(asset);
        decodes++;
        if (_disposed) {
          image.dispose();
          return;
        }
        if (image.bytes > maximumBytes) {
          image.dispose();
          throw StateError('Raster asset exceeds cache byte budget: $asset');
        }
        _images[asset] = image;
        bytes += image.bytes;
        _evict();
        if (bytes > maximumBytes) {
          _images.remove(asset);
          bytes -= image.bytes;
          image.dispose();
          throw StateError('Visible raster assets exceed cache byte budget');
        }
        changed();
      }, () => !_disposed && revision == _revision),
    );
    _queue = task.catchError((Object error, StackTrace stack) {});
    return task;
  }

  void _evict() {
    for (final asset in _images.keys.toList()) {
      if (bytes <= maximumBytes) break;
      if (_wanted.contains(asset)) continue;
      final image = _images.remove(asset)!;
      bytes -= image.bytes;
      image.dispose();
    }
  }

  void dispose() {
    _disposed = true;
    _revision++;
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    bytes = 0;
  }
}
