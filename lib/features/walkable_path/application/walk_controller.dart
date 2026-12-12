import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../../../core/raster_asset_cache.dart';
import '../../../core/raster_image.dart';
import '../domain/walk_network.dart';
import '../domain/walk_session.dart';
import 'walk_assets.dart';
import 'walk_diagnostics.dart';
import 'walk_view_data.dart';

class WalkController extends ChangeNotifier {
  WalkController(this.assets) {
    cache = RasterAssetCache(assets.loadImage, () {
      tilesChanged.value++;
    });
    diagnostics = WalkDiagnostics(counters);
  }
  final WalkAssets assets;
  late final RasterAssetCache cache;
  late final WalkDiagnostics diagnostics;
  final pose = ValueNotifier<WalkPose>(const WalkPose((x: 0, y: 0), 0));
  final tilesChanged = ValueNotifier(0), overlayChanged = ValueNotifier(0);
  final _opening = Stopwatch()..start();
  WalkSession? _session;
  WalkScene? scene;
  Object? error;
  bool _disposed = false, usable = false;
  int overlayComputations = 0,
      pageBuilds = 0,
      staticPaints = 0,
      actorPaints = 0;
  int lastPrice = 0;
  int get balance => _session?.balance ?? 0;
  bool get moving => _session?.phase == WalkPhase.moving;
  Duration get movementElapsed => _session?.movementElapsed ?? Duration.zero;
  Map<String, int> _prices = const {};
  Map<String, int> get prices => _prices;
  Map<String, int> counters() => {
    'svg_parse': 0,
    'static_creation': 0,
    'decode': cache.decodes,
    'cache_miss': cache.misses,
    'overlay_compute': overlayComputations,
    'page_build': pageBuilds,
    'static_paint': staticPaints,
    'actor_paint': actorPaints,
  };
  RasterImage? tileImage(String asset) => cache[asset];

  Future<void>? _load;
  Future<void> open() => _load ??= _open();
  Future<void> _open() async {
    try {
      final json = await assets.loadNetwork();
      if (_disposed) return;
      final network = WalkNetwork.fromJson(json);
      final pandaData = json['panda'] as Map<String, dynamic>;
      final panda = await assets.loadImage(pandaData['asset'] as String);
      if (_disposed) {
        panda.dispose();
        return;
      }
      _session = WalkSession(network);
      WalkPoint point(PathPoint p) => (x: p.x, y: p.y);
      scene = WalkScene(
        width: network.width,
        height: network.height,
        start: point(_session!.pose),
        regions: List.unmodifiable(
          network.segments.values.map(
            (s) => WalkRegion(
              s.id,
              s.route,
              s.index,
              List.unmodifiable(s.polygon.map(point)),
            ),
          ),
        ),
        tiles: List.unmodifiable(
          (json['tiles'] as List).map(
            (t) => WalkTile(t as Map<String, dynamic>),
          ),
        ),
        foreground: List.unmodifiable(
          ((json['foreground'] as List?) ?? []).map(
            (t) => WalkTile(t as Map<String, dynamic>),
          ),
        ),
        panda: panda,
        pandaWidth: (pandaData['width'] as num).toDouble(),
        pandaHeight: (pandaData['height'] as num).toDouble(),
        pandaFoot: (
          x: (pandaData['foot'][0] as num).toDouble(),
          y: (pandaData['foot'][1] as num).toDouble(),
        ),
      );
      _publishOverlay();
      _publishPose();
      notifyListeners();
    } catch (e) {
      if (!_disposed) {
        error = e;
        notifyListeners();
      }
    }
  }

  int _viewportGeneration = 0;
  Future<void> viewport(WalkRect rect) async {
    if (_disposed || scene == null) return;
    final generation = ++_viewportGeneration;
    bool intersects(WalkRect a) =>
        a.x < rect.x + rect.width + 24 &&
        a.x + a.width > rect.x - 24 &&
        a.y < rect.y + rect.height + 24 &&
        a.y + a.height > rect.y - 24;
    final wanted = [
      ...scene!.tiles,
      ...scene!.foreground,
    ].where((t) => intersects(t.dest)).map((t) => t.asset).toSet();
    try {
      await cache.prepare(wanted);
      if (!_disposed &&
          generation == _viewportGeneration &&
          !usable &&
          wanted.isNotEmpty &&
          wanted.every((a) => cache[a] != null)) {
        usable = true;
        notifyListeners();
      }
    } catch (e) {
      if (!_disposed && generation == _viewportGeneration) {
        error = e;
        notifyListeners();
      }
    }
  }

  void confirmFrame() {
    if (usable && diagnostics.firstUsableMs == null) {
      diagnostics.firstUsableMs = _opening.elapsedMilliseconds;
    }
  }

  void addStep() {
    if (_disposed || _session == null) return;
    _session!.addStep();
    if (!moving) _publishOverlay();
    notifyListeners();
  }

  bool select(String segmentId) {
    if (_disposed ||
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
    if (moving || scene == null) return false;
    final active = prices;
    final candidates = scene!.regions;
    WalkRegion? best;
    var bestEdge = double.infinity, bestDistance = double.infinity;
    final tolerance = scale < 1 ? 3 / scale : 0.0;
    for (final region in candidates) {
      final inside = _inside(region.polygon, x, y);
      final edge = _edgeDistance(region.polygon, x, y);
      if (!inside && edge > tolerance) continue;
      final cx =
          region.polygon.fold(0.0, (v, p) => v + p.x) / region.polygon.length;
      final cy =
          region.polygon.fold(0.0, (v, p) => v + p.y) / region.polygon.length;
      final rank = inside ? -1.0 : edge;
      final distance = (cx - x) * (cx - x) + (cy - y) * (cy - y);
      if (rank < bestEdge || (rank == bestEdge && distance < bestDistance)) {
        bestEdge = rank;
        bestDistance = distance;
        best = region;
      }
    }
    return best != null && active.containsKey(best.id) && select(best.id);
  }

  void advance(Duration elapsed, {bool reducedMotion = false}) {
    if (_disposed || !moving) return;
    final arrived = _session!.advance(elapsed);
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
    final point = _session!.pose;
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
      final dx = b.x - a.x, dy = b.y - a.y;
      final length = dx * dx + dy * dy;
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
    _disposed = true;
    _session?.dispose();
    cache.dispose();
    scene?.panda.dispose();
    diagnostics.dispose();
    pose.dispose();
    tilesChanged.dispose();
    overlayChanged.dispose();
    super.dispose();
  }
}
