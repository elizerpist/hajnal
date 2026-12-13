import 'dart:async';
import 'async/serial_preparation.dart';
import 'raster_image.dart';

/// One serial decoder and byte-bounded LRU shared by raster consumers.
/// The caller protects published frames until their last paint has completed.
class RasterAssetCache {
  RasterAssetCache(
    this.load,
    this.changed, {
    int maximumBytes = 24 * 1024 * 1024,
    this.estimateBytes,
  }) : _maximumBytes = maximumBytes;
  final Future<RasterImage> Function(String) load;
  final void Function() changed;
  final int Function(String)? estimateBytes;
  int _maximumBytes;
  int get maximumBytes => _maximumBytes;
  set maximumBytes(int value) {
    if (value <= 0) throw ArgumentError.value(value, 'maximumBytes');
    _maximumBytes = value;
    _evict(room: reservedBytes);
  }

  final _images = <String, RasterImage>{};
  Set<String> _wanted = {}, _protected = {};
  Future<void> _queue = Future.value();
  int _revision = 0;
  bool _disposed = false;
  int bytes = 0, reservedBytes = 0, peakBytes = 0;
  int misses = 0, decodes = 0, staleResponses = 0;
  int get length => _images.length;
  int get queueLength =>
      _wanted.where((key) => !_images.containsKey(key)).length;
  RasterImage? operator [](String asset) => _images[asset];

  void protect(Set<String> keys) {
    if (_disposed) return;
    _protected = Set.of(keys);
  }

  void cancelPending() {
    _revision++;
    _wanted = {};
  }

  /// Ordered wanted keys give the newest viewport priority after an in-flight
  /// decode. Superseded queues stop; a still-needed running decode is reused.
  Future<void> prepare(Set<String> wanted, {Set<String>? protected}) {
    if (_disposed) return Future.value();
    _wanted = Set.of(wanted);
    _protected = Set.of(protected ?? wanted);
    for (final asset in wanted) {
      final image = _images.remove(asset);
      if (image != null) _images[asset] = image;
    }
    final revision = ++_revision;
    if (wanted.every(_images.containsKey)) return Future.value();
    final task = _queue.then(
      (_) => prepareSerially(
        wanted,
        _prepareImage,
        () => !_disposed && revision == _revision,
      ),
    );
    _queue = task.catchError((Object error, StackTrace stack) {});
    return task;
  }

  Future<void> _prepareImage(String asset) async {
    if (_images.containsKey(asset) ||
        (!_wanted.contains(asset) && !_protected.contains(asset))) {
      return;
    }
    final estimate = estimateBytes?.call(asset);
    if (estimate != null) {
      if (estimate <= 0) {
        throw StateError('Invalid raster byte estimate: $asset');
      }
      _evict(room: estimate);
      if (bytes + estimate > maximumBytes) {
        if (_protected.contains(asset)) {
          throw StateError('Published raster frames exceed cache byte budget');
        }
        _wanted.remove(asset);
        return; // Discardable prediction is dropped before decoding.
      }
      reservedBytes = estimate;
      _recordPeak(bytes + reservedBytes);
    }
    misses++;
    RasterImage image;
    try {
      image = await load(asset);
      decodes++;
    } catch (error) {
      if (_protected.contains(asset)) rethrow;
      _wanted.remove(asset);
      return; // A failed optional prediction cannot invalidate a usable view.
    } finally {
      reservedBytes = 0;
    }
    // Legacy callers may omit estimates; still report their real decode peak.
    _recordPeak(bytes + image.bytes);
    if (estimate != null && image.bytes != estimate) {
      image.dispose();
      throw StateError('Decoded raster size differs from manifest: $asset');
    }
    if (_disposed ||
        (!_wanted.contains(asset) && !_protected.contains(asset))) {
      staleResponses++;
      image.dispose();
      return;
    }
    _evict(room: image.bytes);
    if (bytes + image.bytes > maximumBytes) {
      image.dispose();
      if (_protected.contains(asset)) {
        throw StateError('Published raster frames exceed cache byte budget');
      }
      return;
    }
    _images[asset] = image;
    bytes += image.bytes;
    if (_wanted.contains(asset)) changed();
  }

  void _recordPeak(int value) {
    if (value > peakBytes) peakBytes = value;
  }

  void _evict({int room = 0, bool allUnprotected = false}) {
    for (final asset in _images.keys.toList()) {
      if (!allUnprotected && bytes + room <= maximumBytes) break;
      if (_protected.contains(asset)) continue;
      final image = _images.remove(asset)!;
      bytes -= image.bytes;
      image.dispose();
    }
  }

  void trim() {
    _wanted.removeWhere((key) => !_protected.contains(key));
    _evict(allUnprotected: true);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    cancelPending();
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _protected = {};
    bytes = 0;
  }
}
