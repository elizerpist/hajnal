import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../../../core/retained_picture.dart';
import '../domain/walk_network.dart';
import '../domain/walk_session.dart';
import 'walk_assets.dart';
import 'walk_diagnostics.dart';
import 'walk_view_data.dart';

class WalkController extends ChangeNotifier {
  WalkController(this.assets) {
    diagnostics = WalkDiagnostics(counters);
  }
  final WalkAssets assets;
  late final WalkDiagnostics diagnostics;
  final pose = ValueNotifier<WalkPose>(const WalkPose((x: 0, y: 0), 0));
  final overlayChanged = ValueNotifier(0);
  final _opening = Stopwatch()..start();
  WalkSession? _session;
  WalkScene? scene;
  Object? error;
  bool _disposed = false, usable = false;
  int overlayComputations = 0,
      pageBuilds = 0,
      staticPaints = 0,
      actorPaints = 0;
  int vectorLoadRequests = 0, vectorPreparations = 0, staticCreations = 0;
  int lastPrice = 0;
  int get balance => _session?.balance ?? 0;
  bool get moving => _session?.phase == WalkPhase.moving;
  Duration get movementElapsed => _session?.movementElapsed ?? Duration.zero;
  Map<String, int> _prices = const {};
  Map<String, int> get prices => _prices;
  Map<String, int> counters() => {
    'vector_load_request': vectorLoadRequests,
    'vector_prepare': vectorPreparations,
    'static_creation': staticCreations,
    'overlay_compute': overlayComputations,
    'page_build': pageBuilds,
    'static_paint': staticPaints,
    'actor_paint': actorPaints,
  };

  Future<void>? _load;
  Future<void> open() => _load ??= _open();
  Future<void> _open() async {
    final loaded = <RetainedPicture>[];
    try {
      final json = await assets.loadNetwork();
      if (_disposed) return;
      final network = WalkNetwork.fromJson(json);
      final pandaData = json['panda'] as Map<String, dynamic>;
      final vectors = json['vectors'] as Map<String, dynamic>;
      for (final name in ['map', 'foreground', 'panda']) {
        vectorLoadRequests++;
        final picture = await assets.loadVector(vectors[name] as String);
        loaded.add(picture);
        vectorPreparations++;
        if (_disposed) return;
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
        map: loaded[0],
        foreground: loaded[1],
        panda: loaded[2],
        pandaWidth: (pandaData['width'] as num).toDouble(),
        pandaHeight: (pandaData['height'] as num).toDouble(),
        pandaFoot: (
          x: (pandaData['foot'][0] as num).toDouble(),
          y: (pandaData['foot'][1] as num).toDouble(),
        ),
      );
      loaded.clear(); // Ownership transfers to the complete scene.
      usable = true;
      _publishOverlay();
      _publishPose();
      notifyListeners();
    } catch (e) {
      if (!_disposed) {
        error = e;
        notifyListeners();
      }
    } finally {
      for (final picture in loaded) {
        picture.dispose();
      }
    }
  }

  void confirmFrame() {
    if (!_disposed && usable && diagnostics.firstUsableMs == null) {
      diagnostics.firstUsableMs = _opening.elapsedMilliseconds;
      diagnostics.openingCounters = Map.unmodifiable(counters());
      _opening.stop();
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
    _opening.stop();
    _session?.dispose();
    scene?.map.dispose();
    scene?.foreground.dispose();
    scene?.panda.dispose();
    diagnostics.dispose();
    pose.dispose();
    overlayChanged.dispose();
    super.dispose();
  }
}
