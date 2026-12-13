import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import '../../../core/raster_asset_cache.dart';
import '../../../core/raster_image.dart';
import '../domain/walk_network.dart';
import '../domain/walk_projection.dart';
import '../domain/walk_session.dart';
import 'walk_assets.dart';
import 'walk_catalog.dart';
import 'walk_camera_view.dart';
import 'walk_diagnostics.dart';
import 'walk_tiles.dart';
import 'walk_quality.dart';
import 'walk_view_data.dart';

class _ProjectedScene {
  const _ProjectedScene(this.projection, this.scene);
  final WalkProjection projection;
  final WalkScene scene;
}

/// The sole session writer and owner of atomic map/coverage publication.
class WalkController extends ChangeNotifier {
  WalkController(this.assets) {
    cache = RasterAssetCache(
      _loadImage,
      _imagesChanged,
      maximumBytes: 64 * 1024 * 1024,
      estimateBytes: _imageBytes,
    );
    diagnostics = WalkDiagnostics(counters, contextData: diagnosticContext);
  }
  final WalkAssets assets;
  late final RasterAssetCache cache;
  late final WalkDiagnostics diagnostics;
  final pose = ValueNotifier<WalkPose>(const WalkPose((x: 0, y: 0), 0));
  final overlayChanged = ValueNotifier(0), tilesChanged = ValueNotifier(0);
  final _opening = Stopwatch()..start();
  WalkCatalog? catalog;
  WalkSession? _session;
  WalkNetwork? _network;
  WalkScene? scene;
  WalkTileSnapshot tiles = WalkTileSnapshot.empty;
  WalkCameraView? currentView;
  WalkPoint? _prefetchFocus;
  final _maps = <String, _ProjectedScene>{};
  final _loads = <String, Future<_ProjectedScene>>{};
  final _cameras = <String, WalkCameraView>{};
  Set<String> _paintedKeys = {};
  WalkTileSnapshot? _paintedSnapshot;
  String? _paintedMap;
  final quality = WalkQuality();
  Stopwatch? _switchWatch, _coldWatch;
  int? _coldRevision;
  String? _switchMeasurementMap;
  Set<String> _requiredKeys = {}, _switchKeys = {};
  bool _disposed = false,
      _closing = false,
      _background = false,
      _publicationScheduled = false;
  bool _confirmationScheduled = false;
  bool get _inactive => _disposed || _closing;
  bool usable = false, switching = false;
  String? pendingMap, _retryTarget;
  Object? error, switchError;
  int _switchRevision = 0, _cameraRevision = 0;
  int overlayComputations = 0,
      pageBuilds = 0,
      basePaints = 0,
      decorationPaints = 0,
      roadPaints = 0,
      overlayPaints = 0,
      foregroundPaints = 0,
      actorPaints = 0;
  int cameraEvents = 0,
      panEvents = 0,
      pinchEvents = 0,
      movementTicks = 0,
      cameraDuringMovement = 0,
      panDuringMovement = 0;
  int vectorLoadRequests = 0, vectorPreparations = 0, staticCreations = 0;
  int lastPrice = 0;
  double desiredDensity = 1;
  int get staticPaints => basePaints + decorationPaints + foregroundPaints;
  int get balance => _session?.balance ?? 0;
  bool get moving => _session?.phase == WalkPhase.moving;
  bool get canAdvance => moving && !switching && !_background && !_inactive;
  Duration get movementElapsed => _session?.movementElapsed ?? Duration.zero;
  String get mapKey => scene?.id ?? 'alkony36';
  String get mapName => scene?.name ?? 'Klasszikus';
  RasterImage? get panda => cache['@panda'];
  RasterImage? preview(String id) => cache['@preview/$id'];
  Map<String, int> _prices = const {};
  Map<String, int> get prices => _prices;
  Future<void>? _load;
  Future<void> preparation = Future.value();
  Map<String, int> counters() => {
    'camera_event': cameraEvents,
    'camera_during_movement': cameraDuringMovement,
    'pan_during_movement': panDuringMovement,
    'pan_event': panEvents,
    'pinch_event': pinchEvents,
    'movement_tick': movementTicks,
    'base_paint': basePaints,
    'decoration_paint': decorationPaints,
    'road_paint': roadPaints,
    'overlay_paint': overlayPaints,
    'foreground_paint': foregroundPaints,
    'actor_paint': actorPaints,
    'static_paint': staticPaints,
    'page_build': pageBuilds,
    'overlay_compute': overlayComputations,
    'static_creation': staticCreations,
    'vector_load_request': vectorLoadRequests,
    'vector_prepare': vectorPreparations,
    'decode': cache.decodes,
    'cache_miss': cache.misses,
    'queue_length': cache.queueLength,
    'stale_request': cache.staleResponses,
    'active_bytes': cache.bytes,
    'peak_bytes': cache.peakBytes,
    'reserved_bytes': cache.reservedBytes,
    'cache_budget': cache.maximumBytes,
    ...quality.counters(),
  };
  Map<String, Object?> diagnosticContext() => {
    'map': mapKey,
    'viewport': '${currentView?.width}×${currentView?.height}',
    'dpr': currentView?.dpr,
    'zoom': currentView?.scale,
    'desired_density': desiredDensity,
    'used_density': tiles.density,
    'cache_budget': cache.maximumBytes,
    'active_bytes': cache.bytes,
    'reserved_bytes': cache.reservedBytes,
    'peak_bytes': cache.peakBytes,
    'baseline_policy':
        'active full LOD1 protected; inactive retires after confirmed frame',
    'frame_confirmation':
        'Flutter post-frame paint confirmation; not display-present',
    'switch_revision': _switchRevision,
    'camera_revision': _cameraRevision,
  };
  Future<void> open() => _inactive ? Future.value() : (_load ??= _open());
  Future<void> _open() async {
    try {
      catalog = WalkCatalog.fromJson(await assets.loadCatalog());
      if (_inactive) return;
      _network = WalkNetwork.fromJson(await assets.loadJson(catalog!.graph));
      if (_inactive) return;
      _session = WalkSession(_network!);
      final loaded = await _loadMap('alkony36');
      if (_inactive) return;
      scene = loaded.scene;
      _publishOverlay();
      _publishPose();
      notifyListeners();
    } catch (e) {
      if (!_inactive) {
        error = e;
        notifyListeners();
      }
    }
  }

  Future<RasterImage> _loadImage(String key) {
    if (key == '@panda') {
      return assets.loadImage(catalog!.panda.asset);
    }
    if (key.startsWith('@preview/')) {
      return assets.loadImage(catalog!.map(key.substring(9)).preview);
    }
    return assets.loadImage(catalog!.tiles[key]!.asset!);
  }

  Future<_ProjectedScene> _loadMap(String id) => _loads.putIfAbsent(
    id,
    () async {
      final roads = <WalkRoadChunk>[];
      try {
        final definition = catalog!.map(id);
        final projection = WalkProjection.fromJson(
          await assets.loadJson(definition.geometry),
          network: _network!,
        );
        if (projection.width != definition.width ||
            projection.height != definition.height) {
          throw const FormatException('Projection/catalog dimensions differ');
        }
        if (_inactive) throw StateError('Closed walk route');
        final roadJson = await assets.loadJson(definition.roads);
        for (final raw in roadJson['chunks'] as List) {
          final row = raw as Map<String, dynamic>;
          final bounds = rect(row['bounds']);
          final asset = text(row['asset']);
          if (_inactive) throw StateError('Disposed walk route');
          vectorLoadRequests++;
          final picture = await assets.loadVector(asset);
          roads.add(WalkRoadChunk(picture, bounds, row['clipBounds'] == true));
          vectorPreparations++;
        }
        if (_inactive) throw StateError('Disposed walk route');
        WalkPoint point(PathPoint p) => (x: p.x, y: p.y);
        final result = _ProjectedScene(
          projection,
          WalkScene(
            definition: definition,
            start: point(projection.nodes['kilato']!),
            regions: List.unmodifiable(
              projection.segments.values.map(
                (s) => WalkRegion(
                  s.id,
                  s.route,
                  s.index,
                  List.unmodifiable(s.polygon.map(point)),
                ),
              ),
            ),
            roads: List.unmodifiable(roads),
          ),
        );
        _maps[id] = result;
        staticCreations++;
        return result;
      } catch (e) {
        for (final road in roads) {
          road.picture.dispose();
        }
        _loads.remove(id);
        rethrow;
      }
    },
  );

  void updateViewport(
    WalkCameraView view, {
    bool pan = false,
    bool pinch = false,
  }) {
    if (_inactive || scene == null) return;
    final previous = currentView;
    currentView = view.bounded(scene!.width, scene!.height);
    if (previous != null) {
      _prefetchFocus = walkPrefetchFocus(previous, currentView!);
    }
    final moved =
        previous != null &&
        (previous.x != view.x ||
            previous.y != view.y ||
            previous.scale != view.scale);
    if (moved) {
      cameraEvents++;
      if (canAdvance) cameraDuringMovement++;
      if (pinch) {
        pinchEvents++;
      } else if (pan) {
        panEvents++;
        if (canAdvance) panDuringMovement++;
      }
    }
    _cameraRevision++;
    desiredDensity = _density(currentView!);
    _publishTiles();
    if (switching && pendingMap != null) return;
    preparation = _prepareActive(_cameraRevision);
  }

  Set<String> get _sharedKeys => {
    '@panda',
    for (final map in catalog!.maps) '@preview/${map.id}',
  };
  double _density(WalkCameraView view, {bool hysteresis = true}) {
    final need = view.scale * view.dpr;
    var result = 16.0;
    for (final n in [1.0, 2.0, 4.0, 8.0, 16.0]) {
      if (n >= need) {
        result = n;
        break;
      }
    }
    if (hysteresis && result < desiredDensity) {
      var retained = desiredDensity;
      while (retained > result && need <= retained * .5 * .85) {
        retained *= .5;
      }
      return retained;
    }
    return result;
  }

  Set<String> _needed(
    WalkMapDefinition map,
    WalkCameraView view,
    double density, {
    bool margin = false,
    bool fallback = false,
  }) {
    if (fallback) return map.baselineKeys;
    final visible = view.visible.inflate(
      margin ? walkPrefetchMargin / view.scale : 0,
    );
    final result = <String>{};
    for (final layer in map.layers) {
      final candidates = layer.levels
          .firstWhere((l) => l.density == density)
          .tilesIn(visible);
      final ordered = margin
          ? prioritizeWalkTiles(
              candidates,
              _prefetchFocus ??
                  (x: view.visible.center.dx, y: view.visible.center.dy),
            )
          : candidates;
      for (final tile in ordered) {
        if (tile.asset != null) result.add(tile.key);
      }
    }
    return result;
  }

  int _imageBytes(String key) {
    if (key == '@panda') return catalog!.panda.decodedBytes;
    if (key.startsWith('@preview/')) {
      return catalog!.map(key.substring(9)).previewBytes;
    }
    return catalog!.tiles[key]!.decodedBytes;
  }

  Set<String> get _protectedKeys => {
    ..._requiredKeys,
    ..._switchKeys,
    ...tiles.keys,
    ..._paintedKeys,
  };

  void _budget() {
    final keys = _protectedKeys;
    var requiredBytes = 0, decodeBytes = cache.reservedBytes;
    for (final key in keys) {
      final size = _imageBytes(key);
      requiredBytes += size;
      decodeBytes = math.max(decodeBytes, size);
    }
    cache.protect(keys);
    // Manifest demand includes rounded LOD overcoverage and the active LOD1
    // safety baseline. Only the final 16 MiB may hold discardable prefetch.
    cache.maximumBytes = requiredBytes + decodeBytes + 16 * 1024 * 1024;
  }

  Future<void> _prepareActive(int revision) async {
    final active = scene!, view = currentView!;
    desiredDensity = _density(view);
    final required = {
      ..._needed(active.definition, view, desiredDensity),
      ..._sharedKeys,
      ..._needed(active.definition, view, 1, fallback: true),
    };
    _requiredKeys = required;
    _budget();
    final extra = <String>{};
    final next = math.min(16.0, desiredDensity * 2);
    if (view.scale * view.dpr > desiredDensity * .7) {
      extra.addAll(_needed(active.definition, view, next, margin: true));
    }
    extra.addAll(
      _needed(active.definition, view, desiredDensity, margin: true),
    );
    var prefetchBytes = 0;
    final boundedExtra = <String>{};
    for (final key in extra.difference(required)) {
      final size = _imageBytes(key);
      if (prefetchBytes + size > 16 * 1024 * 1024) continue;
      boundedExtra.add(key);
      prefetchBytes += size;
    }
    final cold = required.any((key) => cache[key] == null);
    if (cold) _coldWatch ??= Stopwatch()..start();
    if (_coldWatch != null) _coldRevision = revision;
    try {
      await cache.prepare(required, protected: _protectedKeys);
      if (_inactive ||
          (switching && pendingMap != null) ||
          revision != _cameraRevision ||
          scene != active) {
        return;
      }
      _publishTiles();
      if (required.every((key) => cache[key] != null) && tiles.complete) {
        if (!usable) {
          usable = true;
          error = null;
          notifyListeners();
        }
        // Optional prediction never owns first-usable or cold completion.
        await cache
            .prepare({...required, ...boundedExtra}, protected: _protectedKeys)
            .catchError((Object error, StackTrace stack) {});
      }
    } catch (e) {
      if (!_inactive && revision == _cameraRevision && !switching) {
        if (!usable) {
          error = e;
        } else {
          switchError = e;
        }
        notifyListeners();
      }
    }
  }

  void _imagesChanged() {
    if (_inactive || _publicationScheduled) return;
    _publicationScheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _publicationScheduled = false;
      if (!_inactive && (!switching || pendingMap == null)) _publishTiles();
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  void _publishTiles() {
    if (_inactive || scene == null || currentView == null) return;
    final next = composeWalkTiles(
      scene!.definition,
      currentView!.visible,
      cache,
      desiredDensity: desiredDensity,
    );
    tiles = next;
    cache.protect(_protectedKeys);
    tilesChanged.value++;
  }

  Future<void> switchMap(String id) {
    if (_inactive || catalog == null || currentView == null) {
      return Future.value();
    }
    catalog!.map(id);
    final revision = ++_switchRevision;
    _switchWatch = null;
    _switchMeasurementMap = null;
    _coldWatch = null;
    if (id == mapKey) {
      pendingMap = null;
      switching = false;
      _switchKeys = {};
      switchError = null;
      preparation = _prepareActive(_cameraRevision);
      notifyListeners();
      return preparation;
    }
    _cameras[mapKey] = currentView!;
    switching = true;
    pendingMap = id;
    _retryTarget = id;
    switchError = null;
    final watch = Stopwatch()..start();
    notifyListeners();
    return preparation = _prepareSwitch(id, revision, watch);
  }

  Future<void> _prepareSwitch(String id, int revision, Stopwatch watch) async {
    final resourceZone = Zone.current;
    try {
      final target = await _loadMap(id);
      if (_inactive || revision != _switchRevision) return;
      var cameraRevision = -1;
      late WalkCameraView targetView;
      late Set<String> required;
      do {
        cameraRevision = _cameraRevision;
        final source = currentView!, saved = _cameras[id];
        final point = target.projection.poseAt(_session!.progress);
        targetView =
            WalkCameraView(
              scale: saved?.scale ?? source.scale,
              x: saved?.x ?? source.x,
              y: saved?.y ?? source.y,
              width: source.width,
              height: source.height,
              dpr: source.dpr,
              top: source.top,
            ).focus(
              (x: point.x, y: point.y),
              target.scene.width,
              target.scene.height,
              onlyIfHidden: saved != null,
            );
        final density = _density(targetView, hysteresis: false);
        required = {
          ..._needed(target.scene.definition, targetView, density),
          ..._sharedKeys,
          ..._needed(target.scene.definition, targetView, 1, fallback: true),
        };
        _switchKeys = required;
        _budget();
        await cache.prepare(required, protected: _protectedKeys);
        if (_inactive || revision != _switchRevision) return;
      } while (cameraRevision != _cameraRevision);
      final density = _density(targetView, hysteresis: false);
      final snapshot = composeWalkTiles(
        target.scene.definition,
        targetView.visible,
        cache,
        desiredDensity: density,
      );
      if (!snapshot.complete || !required.every((key) => cache[key] != null)) {
        throw StateError('Incomplete target map');
      }
      SchedulerBinding.instance.scheduleFrameCallback((_) {
        if (_inactive || revision != _switchRevision) return;
        if (cameraRevision != _cameraRevision) {
          preparation = resourceZone.run(
            () => _prepareSwitch(id, revision, watch),
          );
          return;
        }
        scene = target.scene;
        currentView = targetView;
        tiles = snapshot;
        desiredDensity = density;
        _requiredKeys = required;
        _switchKeys = {};
        pendingMap = null;
        usable = true;
        _switchWatch = watch;
        _switchMeasurementMap = id;
        _publishPose();
        overlayChanged.value++;
        tilesChanged.value++;
        notifyListeners();
      });
      SchedulerBinding.instance.scheduleFrame();
    } catch (e) {
      if (!_inactive && revision == _switchRevision) {
        switching = false;
        pendingMap = null;
        _switchKeys = {};
        switchError = e;
        preparation = _prepareActive(_cameraRevision);
        notifyListeners();
      }
    }
  }

  Future<void> retryMap() =>
      _retryTarget == null ? Future.value() : switchMap(_retryTarget!);
  void setBackground(bool value) {
    if (_inactive) return;
    _background = value;
    quality.pause(value);
  }

  void memoryPressure() {
    cache.protect(_protectedKeys);
    cache.trim();
  }

  void confirmFrame() {
    if (_inactive || !usable || !tiles.complete) return;
    // Tests without a widget tree can explicitly confirm the current snapshot.
    // With paint evidence, a prepared but unpainted scene is never confirmed.
    if (_paintedSnapshot != null &&
        (!identical(_paintedSnapshot, tiles) || _paintedMap != mapKey)) {
      return;
    }
    _paintedKeys = Set.of(tiles.keys);
    _budget();
    if (diagnostics.firstUsableMs == null) {
      diagnostics.firstUsableMs = _opening.elapsedMilliseconds;
      diagnostics.openingCounters = Map.unmodifiable(counters());
      _opening.stop();
    }
    if (_coldWatch != null &&
        _coldRevision == _cameraRevision &&
        _requiredKeys.every((key) => cache[key] != null) &&
        tiles.density >= desiredDensity) {
      diagnostics.recordCold(mapKey, _coldWatch!.elapsedMilliseconds);
      _coldWatch = null;
    }
    if (switching && pendingMap == null) {
      if (_switchWatch != null && _switchMeasurementMap == mapKey) {
        diagnostics.recordSwitch(mapKey, _switchWatch!.elapsedMilliseconds);
        _switchWatch = null;
        _switchMeasurementMap = null;
      }
      switching = false;
      notifyListeners();
    }
  }

  void paintedFrame({
    WalkTileSnapshot? snapshot,
    String? map,
    double? requiredDensity,
  }) {
    if (_inactive || !usable) return;
    final painted = snapshot ?? tiles;
    _paintedSnapshot = painted;
    _paintedMap = map ?? mapKey;
    if (!_confirmationScheduled) {
      _confirmationScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _confirmationScheduled = false;
        confirmFrame();
      });
    }
    quality.painted(
      complete: painted.complete,
      undersampled:
          painted.density + 1e-8 <
          (requiredDensity ??
              (currentView?.scale ?? 1) * (currentView?.dpr ?? 1)),
    );
  }

  /// Stops new work at accepted pop; reverse-transition images remain owned.
  void beginClose() {
    if (_inactive) return;
    _closing = true;
    _switchRevision++;
    _cameraRevision++;
    _opening.stop();
    quality.pause(true);
    cache.protect({...tiles.keys, ..._paintedKeys, '@panda'});
    cache.cancelPending();
  }

  void addStep() {
    if (_inactive || _session == null || switching) return;
    _session!.addStep();
    if (!moving) _publishOverlay();
    notifyListeners();
  }

  bool select(String segmentId) {
    if (_inactive ||
        switching ||
        !usable ||
        _session == null ||
        !_session!.begin(segmentId)) {
      return false;
    }
    lastPrice = _session!.activePlan!.cost;
    overlayChanged.value++;
    notifyListeners();
    return true;
  }

  bool tap(double x, double y, double scale) {
    if (moving || switching || scene == null) return false;
    WalkRegion? best;
    var bestEdge = double.infinity, bestDistance = double.infinity;
    final tolerance = scale < 1 ? 3 / scale : 0.0;
    for (final region in scene!.regions) {
      final inside = _inside(region.polygon, x, y),
          edge = _edgeDistance(region.polygon, x, y);
      if (!inside && edge > tolerance) continue;
      final cx =
              region.polygon.fold(0.0, (v, p) => v + p.x) /
              region.polygon.length,
          cy =
              region.polygon.fold(0.0, (v, p) => v + p.y) /
              region.polygon.length;
      final rank = inside ? -1.0 : edge,
          distance = (cx - x) * (cx - x) + (cy - y) * (cy - y);
      if (rank < bestEdge || (rank == bestEdge && distance < bestDistance)) {
        bestEdge = rank;
        bestDistance = distance;
        best = region;
      }
    }
    return best != null && prices.containsKey(best.id) && select(best.id);
  }

  void advance(Duration elapsed, {bool reducedMotion = false}) {
    if (_inactive || !canAdvance) return;
    final arrived = _session!.advance(elapsed);
    movementTicks++;
    _publishPose(reducedMotion: reducedMotion);
    if (arrived) {
      _publishOverlay();
      notifyListeners();
    }
  }

  void _publishOverlay() {
    _prices = Map.unmodifiable({
      for (final e in _session!.reachable.entries) e.key: e.value.cost,
    });
    overlayComputations++;
    overlayChanged.value++;
  }

  void _publishPose({bool reducedMotion = false}) {
    final point = _maps[mapKey]!.projection.poseAt(_session!.progress);
    final bob = moving && !reducedMotion
        ? math
                  .sin(movementElapsed.inMicroseconds / 200000 * math.pi * 2)
                  .abs() *
              1.2
        : 0.0;
    pose.value = WalkPose((x: point.x, y: point.y), bob);
  }

  static bool _inside(List<WalkPoint> polygon, double x, double y) {
    var inside = false;
    for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final a = polygon[i], b = polygon[j];
      if ((a.y > y) != (b.y > y) &&
          x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x) {
        inside = !inside;
      }
    }
    return inside;
  }

  static double _edgeDistance(List<WalkPoint> polygon, double x, double y) {
    var distance = double.infinity;
    for (var i = 0; i < polygon.length; i++) {
      final a = polygon[i], b = polygon[(i + 1) % polygon.length];
      final dx = b.x - a.x, dy = b.y - a.y, length = dx * dx + dy * dy;
      final t = length == 0
          ? 0
          : (((x - a.x) * dx + (y - a.y) * dy) / length).clamp(0, 1);
      distance = math.min(
        distance,
        math.sqrt(
          math.pow(x - a.x - t * dx, 2) + math.pow(y - a.y - t * dy, 2),
        ),
      );
    }
    return distance;
  }

  @override
  void dispose() {
    if (_disposed) return;
    beginClose();
    _disposed = true;
    _switchRevision++;
    _opening.stop();
    _session?.dispose();
    for (final map in _maps.values) {
      map.scene.dispose();
    }
    _maps.clear();
    cache.dispose();
    diagnostics.dispose();
    quality.dispose();
    pose.dispose();
    overlayChanged.dispose();
    tilesChanged.dispose();
    super.dispose();
  }
}
