import 'dart:async';
import 'dart:convert';
import '../application/serial_preparation.dart';
import '../../../core/raster_material.dart';
import 'forest_geometry.dart';
import 'dart:math' as math;

import 'dusk_materials.dart';

import 'package:flutter/painting.dart' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Owns the decoded SVG pictures used by one forest renderer.
///
/// Call [prepare] outside build and paint, await it, then use [draw] in world
/// coordinates (128 units per cell). A newer preparation supersedes an older
/// one. Dispose with the renderer; no UI or game state is stored here.
class ForestPictureCatalog {
  ForestPictureCatalog({
    AssetBundle? bundle,
    this.maximumPictures = 64,
    this.scheduled = true,
  }) : assert(maximumPictures > 0),
       _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final int maximumPictures;
  final bool scheduled;
  final Map<String, PictureInfo> _pictures = {};
  Future<void> _queue = Future<void>.value();
  int _revision = 0;
  bool _disposed = false;

  DuskMaterials? _duskMaterials;
  DuskMaterials? get duskMaterials => _duskMaterials;
  Future<void>? _materialRequest;

  Future<void> prepareDuskMaterials() => _materialRequest ??= () async {
    if (_disposed) throw StateError('ForestPictureCatalog is disposed');
    try {
      final materials = await _loadDuskMaterials();
      if (_disposed) {
        materials.dispose();
        return;
      }
      _duskMaterials = materials;
    } catch (_) {
      _materialRequest = null;
      rethrow;
    }
  }();

  Future<DuskMaterials> _loadDuskMaterials() async {
    const root = 'assets/artwork/milestones/dusk/';
    final metadata =
        jsonDecode(
              await _bundle.loadString('${root}materials/composition_map.json'),
            )
            as Map<String, dynamic>;
    final meadow = metadata['meadow'] as Map<String, dynamic>;
    final shore = metadata['shore'] as Map<String, dynamic>;
    final period = meadow['period_world_units'] as List;
    final images = <RasterMaterial>[];
    try {
      Future<RasterMaterial> image(String asset) async {
        final bytes = await _bundle.load('$root$asset');
        final result = await RasterMaterial.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        images.add(result);
        return result;
      }

      final loaded = await Future.wait([
        image(meadow['asset'] as String),
        image(shore['asset'] as String),
        _bundle.loadString('$root${(metadata['basic'] as Map)['mask']}').then((
          svg,
        ) {
          final path = RegExp(r'<path\s+d="([^"]+)"').firstMatch(svg)?.group(1);
          if (path == null) {
            throw const FormatException('Missing Basic land mask');
          }
          return parseForestPath(path);
        }),
      ]);
      return DuskMaterials(
        loaded[0] as RasterMaterial,
        loaded[1] as RasterMaterial,
        loaded[2] as ui.Path,
        ui.Size((period[0] as num).toDouble(), (period[1] as num).toDouble()),
        (shore['repeat_along_world_units'] as num).toDouble(),
        (shore['rim_2d_depth_world_units'] as num).toDouble(),
      );
    } catch (_) {
      for (final image in images) {
        image.dispose();
      }
      rethrow;
    }
  }

  int get length => _pictures.length;
  bool contains(String asset) => _pictures.containsKey(asset);

  /// Returns false if another request or disposal superseded this request.
  /// The requested scene must fit in the bounded cache.
  Future<bool> prepare(Iterable<String> assets) {
    return _request(assets, partial: false).then((result) => result != null);
  }

  /// Publishes successfully decoded pictures even when another asset fails.
  /// A null result means the scene was superseded or disposed.
  Future<Set<String>?> prepareAvailable(
    Iterable<String> assets, {
    void Function(Map<String, int>)? onTimings,
    bool Function()? current,
  }) => _request(assets, partial: true, onTimings: onTimings, current: current);

  Future<Set<String>?> _request(
    Iterable<String> assets, {
    required bool partial,
    void Function(Map<String, int>)? onTimings,
    bool Function()? current,
  }) {
    if (_disposed) throw StateError('ForestPictureCatalog is disposed');
    final wanted = assets.toSet();
    if (wanted.length > maximumPictures) {
      throw ArgumentError('Forest scene exceeds the picture cache limit');
    }
    final revision = ++_revision;
    final stopwatch = onTimings == null ? null : (Stopwatch()..start());
    final result = _queue.then(
      (_) => _prepare(
        wanted,
        revision,
        partial,
        onTimings: onTimings,
        stopwatch: stopwatch,
        current: current,
      ),
    );
    _queue = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return result;
  }

  Future<Set<String>?> _prepare(
    Set<String> wanted,
    int revision,
    bool partial, {
    void Function(Map<String, int>)? onTimings,
    Stopwatch? stopwatch,
    bool Function()? current,
  }) async {
    bool valid() =>
        !_disposed && revision == _revision && (current?.call() ?? true);
    if (!valid()) return null;
    final queueUs = stopwatch?.elapsedMicroseconds ?? 0;
    final hits = onTimings == null
        ? 0
        : wanted.where(_pictures.containsKey).length;
    var maxReadUs = 0;
    var maxDecodeUs = 0;
    final loaded = <String, PictureInfo>{};
    final failed = <String>{};
    Object? firstError;
    StackTrace? firstStack;
    try {
      Future<void> prepareOne(String asset) async {
        if (!valid() || _pictures.containsKey(asset)) {
          return;
        }
        try {
          // Only SVG text may cross the decoder isolate, not the bundle.
          final readStart = stopwatch?.elapsedMicroseconds;
          final svg = await _bundle.loadString(asset, cache: false);
          if (!valid()) return;
          final decodeStart = stopwatch?.elapsedMicroseconds;
          loaded[asset] = await vg.loadPicture(SvgStringLoader(svg), null);
          if (readStart != null && decodeStart != null) {
            maxReadUs = math.max(maxReadUs, decodeStart - readStart);
            maxDecodeUs = math.max(
              maxDecodeUs,
              stopwatch!.elapsedMicroseconds - decodeStart,
            );
          }
        } catch (error, stack) {
          failed.add(asset);
          firstError ??= error;
          firstStack ??= stack;
        }
      }

      if (scheduled) {
        // A cache hit is not a preparation job: yielding for every retained
        // picture would delay warm edits even though no decode is needed.
        await prepareSerially(
          wanted.where((asset) => !_pictures.containsKey(asset)),
          prepareOne,
          valid,
        );
      } else {
        await Future.wait(wanted.map(prepareOne));
      }
      if (firstError != null && !partial && valid()) {
        Error.throwWithStackTrace(firstError!, firstStack!);
      }
      if (valid()) {
        onTimings?.call({
          'queue_us': queueUs,
          'read_us': maxReadUs,
          'decode_us': maxDecodeUs,
          'hits': hits,
          'misses': wanted.length - hits,
        });
      }
    } catch (_) {
      for (final picture in loaded.values) {
        picture.picture.dispose();
      }
      rethrow;
    }
    if (!valid()) {
      for (final picture in loaded.values) {
        picture.picture.dispose();
      }
      return null;
    }
    while (_pictures.length + loaded.length > maximumPictures) {
      final oldest = _pictures.keys.firstWhere((key) => !wanted.contains(key));
      _pictures.remove(oldest)!.picture.dispose();
    }
    for (final asset in wanted) {
      final picture = _pictures.remove(asset) ?? loaded.remove(asset);
      if (picture != null) _pictures[asset] = picture;
    }
    return failed;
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
    _duskMaterials?.dispose();
    _duskMaterials = null;
  }
}
