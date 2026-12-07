import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/painting.dart' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Owns the decoded SVG pictures used by one forest renderer.
///
/// Call [prepare] outside build and paint, await it, then use [draw] in world
/// coordinates (128 units per cell). A newer preparation supersedes an older
/// one. Dispose with the renderer; no UI or game state is stored here.
class ForestPictureCatalog {
  ForestPictureCatalog({AssetBundle? bundle, this.maximumPictures = 64})
    : assert(maximumPictures > 0),
      _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final int maximumPictures;
  final Map<String, PictureInfo> _pictures = {};
  Future<void> _queue = Future<void>.value();
  int _revision = 0;
  bool _disposed = false;

  int get length => _pictures.length;
  bool contains(String asset) => _pictures.containsKey(asset);

  /// Returns false if another request or disposal superseded this request.
  /// The requested scene must fit in the bounded cache.
  Future<bool> prepare(Iterable<String> assets) {
    if (_disposed) throw StateError('ForestPictureCatalog is disposed');
    final wanted = assets.toSet();
    if (wanted.length > maximumPictures) {
      throw ArgumentError('Forest scene exceeds the picture cache limit');
    }
    final revision = ++_revision;
    final result = _queue.then((_) => _prepare(wanted, revision));
    _queue = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return result;
  }

  Future<bool> _prepare(Set<String> wanted, int revision) async {
    if (_disposed || revision != _revision) return false;
    final loaded = <String, PictureInfo>{};
    try {
      await Future.wait([
        for (final asset in wanted)
          if (!_pictures.containsKey(asset))
            () async {
              // Only SVG text may cross the decoder isolate, not the bundle.
              final svg = await _bundle.loadString(asset, cache: false);
              loaded[asset] = await vg.loadPicture(
                SvgStringLoader(svg),
                null,
              );
            }(),
      ]);
    } catch (_) {
      for (final picture in loaded.values) {
        picture.picture.dispose();
      }
      rethrow;
    }
    if (_disposed || revision != _revision) {
      for (final picture in loaded.values) {
        picture.picture.dispose();
      }
      return false;
    }
    while (_pictures.length + loaded.length > maximumPictures) {
      final oldest = _pictures.keys.firstWhere((key) => !wanted.contains(key));
      _pictures.remove(oldest)!.picture.dispose();
    }
    for (final asset in wanted) {
      final picture = _pictures.remove(asset) ?? loaded.remove(asset)!;
      _pictures[asset] = picture;
    }
    return true;
  }

  /// Draws an entire SVG into its world rectangle, rotating about its centre.
  /// The caller applies the shared world-to-screen camera exactly once.
  bool draw(
    ui.Canvas canvas,
    String asset,
    ui.Rect worldBounds, {
    int quarterTurns = 0,
  }) {
    final picture = _pictures[asset];
    if (picture == null || _disposed || worldBounds.isEmpty) return false;
    final turns = quarterTurns % 4;
    final source = picture.size;
    if (source.isEmpty) return false;
    final width = turns.isOdd ? worldBounds.height : worldBounds.width;
    final height = turns.isOdd ? worldBounds.width : worldBounds.height;
    canvas.save();
    canvas.translate(worldBounds.center.dx, worldBounds.center.dy);
    canvas.rotate(turns * math.pi / 2);
    canvas.scale(width / source.width, height / source.height);
    canvas.translate(-source.width / 2, -source.height / 2);
    canvas.drawPicture(picture.picture);
    canvas.restore();
    return true;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _revision++;
    for (final picture in _pictures.values) {
      picture.picture.dispose();
    }
    _pictures.clear();
  }
}
