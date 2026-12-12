import 'walk_network.dart';

enum WalkPhase { ready, moving, disposed }

/// Owns the sole write path for this route's disposable in-memory progress.
class WalkSession {
  WalkSession(this.network, {String startVertex = 'kilato'})
    : _vertex = startVertex {
    final start = network.vertices[startVertex];
    if (start == null) throw ArgumentError.value(startVertex, 'startVertex');
    _pose = start;
    _refreshReachable();
  }

  final WalkNetwork network;
  WalkPhase _phase = WalkPhase.ready;
  int _balance = 0;
  String _vertex;
  late PathPoint _pose;
  Map<String, WalkPlan> _reachable = const {};
  WalkPlan? _activePlan;
  Duration _movementElapsed = Duration.zero;

  WalkPhase get phase => _phase;
  int get balance => _balance;
  String get vertex => _vertex;
  PathPoint get pose => _pose;
  Map<String, WalkPlan> get reachable => _reachable;
  WalkPlan? get activePlan => _activePlan;
  Duration get movementElapsed => _movementElapsed;

  void addStep() {
    if (_phase == WalkPhase.disposed) return;
    _balance++;
    if (_phase == WalkPhase.ready) _refreshReachable();
  }

  bool begin(String segmentId) {
    if (_phase != WalkPhase.ready) return false;
    final plan = _reachable[segmentId];
    if (plan == null || plan.cost > _balance) return false;
    _balance -= plan.cost;
    _activePlan = plan;
    _movementElapsed = Duration.zero;
    _phase = WalkPhase.moving;
    return true;
  }

  /// Absolute time within this move; the controller owns clock pause/resume.
  bool advance(Duration elapsed) {
    final plan = _activePlan;
    if (_phase != WalkPhase.moving ||
        plan == null ||
        elapsed < _movementElapsed) {
      return false;
    }
    _movementElapsed = elapsed > plan.duration ? plan.duration : elapsed;
    _pose = plan.poseAt(_movementElapsed);
    if (_movementElapsed < plan.duration) return false;
    _vertex = plan.destination;
    _pose = network.vertices[_vertex]!;
    _activePlan = null;
    _phase = WalkPhase.ready;
    _refreshReachable();
    return true;
  }

  void dispose() {
    _phase = WalkPhase.disposed;
    _activePlan = null;
    _reachable = const {};
  }

  void _refreshReachable() {
    _reachable = network.reachablePlans(_vertex, _balance);
  }
}
