enum HajnalImePhase { closed, opening, open, closing }

/// One logical-pixel sample shared by every editor presentation layer.
class HajnalImeTransition {
  const HajnalImeTransition({
    this.phase = HajnalImePhase.closed,
    this.inset = 0,
    this.progress = 0,
    this.generation = 0,
    this.nativeStage,
    this.nativeFraction,
    this.nativeInset,
    this.flutterInset = 0,
  });

  final HajnalImePhase phase;
  final double inset;
  final double progress;
  final int generation;
  final String? nativeStage;
  final double? nativeFraction;
  final double? nativeInset;
  final double flutterInset;
  bool get active => inset > 0;
}

/// Infers direction from real samples; never advances an animation by time.
class HajnalImeTransitionTracker {
  HajnalImeTransition _value = const HajnalImeTransition();
  double _openExtent = 0;
  int _generation = 0;
  String? _nativeStage;
  double? _nativeFraction;
  double? _nativeInset;
  double? _nativeTarget;
  double? _metricsTarget;
  double? _lastMetrics;
  bool _settled = true;
  bool _endpointPending = false;
  bool _structured = false;
  bool _ownsNative = false;

  /// Channel boundary: physical pixels enter here and are converted once.
  void platformSample(Object? event, double devicePixelRatio) {
    if (!devicePixelRatio.isFinite || devicePixelRatio <= 0) return;
    if (event is Map) {
      final stage = event['stage'];
      if (stage == 'metrics') {
        final id = event['generation'];
        final target = event['target'];
        if (id is int &&
            id > _generation &&
            target is num &&
            target.isFinite &&
            target >= 0) {
          _generation = id;
          _metricsTarget = target / devicePixelRatio;
          _nativeStage = 'metrics';
          _settled = false;
        }
        return;
      }
      final id = event['generation'];
      final pixels = event['inset'];
      final target = event['target'];
      if (stage is! String ||
          !const [
            'prepare',
            'start',
            'progress',
            'end',
            'cancel',
          ].contains(stage) ||
          id is! int ||
          id < 0 ||
          pixels is! num ||
          !pixels.isFinite ||
          pixels < 0 ||
          target is! num ||
          !target.isFinite ||
          target < 0) {
        return;
      }
      if (stage == 'cancel') {
        if (id != _generation || !_ownsNative) return;
        _ownsNative = false;
        _nativeInset = null;
        _nativeTarget = null;
        _nativeStage = 'cancel';
        _settled = true;
        _endpointPending = true;
        return;
      }
      if (stage == 'prepare') {
        if (id <= _generation) return;
        _generation = id;
        _structured = true;
        _ownsNative = true;
        // Keep the last painted frame until native start supplies its bounds.
        _nativeInset = _value.inset;
        _nativeTarget = null;
      } else {
        if (!_structured || id != _generation || !_ownsNative) return;
        if (stage == 'start') {
          if (_nativeTarget != null) return;
          _nativeTarget = target / devicePixelRatio;
        } else if (_nativeTarget == null) {
          return;
        }
        _nativeInset = pixels / devicePixelRatio;
      }
      _nativeStage = stage;
      final fraction = event['fraction'];
      _nativeFraction = fraction is num && fraction.isFinite
          ? fraction.toDouble().clamp(0, 1)
          : null;
      _settled = stage == 'end';
      _endpointPending = _settled;
      if (_settled) _ownsNative = false;
      return;
    }
    // Legacy numeric samples and UIKit completion remain supported.
    if (_structured) return;
    if (event != null && (event is! num || !event.isFinite || event < 0)) {
      return;
    }
    _nativeInset = event is num ? event / devicePixelRatio : null;
    _settled = event == null;
    _endpointPending = event == null;
  }

  void platformError() {
    _generation = 0;
    _nativeStage = null;
    _nativeFraction = null;
    _metricsTarget = null;
    _nativeInset = null;
    _nativeTarget = null;
    _structured = false;
    _ownsNative = false;
    _settled = false;
    _endpointPending = false;
  }

  HajnalImeTransition resolve(double metrics) {
    if (_lastMetrics != metrics) {
      final first = _lastMetrics == null;
      _lastMetrics = metrics;
      if (_nativeInset == null && !first && !_endpointPending) _settled = false;
    }
    _endpointPending = false;
    final inset = _nativeInset ?? metrics;
    final value = sample(
      inset,
      targetInset: _structured
          ? _nativeTarget
          : _nativeInset != null
          ? metrics
          : _metricsTarget,
      settled: _settled,
    );
    // Do not hand an endpoint back to a delayed Flutter frame from an older phase.
    if (_structured && !_ownsNative && (metrics - inset).abs() < .5) {
      _nativeInset = null;
    }
    return value;
  }

  HajnalImeTransition sample(
    double inset, {
    double? targetInset,
    bool settled = false,
  }) {
    inset = inset.isFinite && inset > 0 ? inset : 0;
    if (targetInset != null && targetInset.isFinite && targetInset > 0) {
      _openExtent = targetInset;
    }
    if (settled && inset > 0) _openExtent = inset;
    final phase = inset == 0
        ? HajnalImePhase.closed
        : settled
        ? HajnalImePhase.open
        : inset > _value.inset
        ? HajnalImePhase.opening
        : inset < _value.inset
        ? HajnalImePhase.closing
        : _value.phase;
    // No endpoint can be inferred from the first intermediate iOS sample.
    // Geometry always uses inset; normalized progress waits for a real extent.
    final progress = _openExtent > 0
        ? (inset / _openExtent).clamp(0.0, 1.0)
        : 0.0;
    return _value = HajnalImeTransition(
      phase: phase,
      inset: inset,
      progress: progress,
      generation: _generation,
      nativeStage: _nativeStage,
      nativeFraction: _nativeFraction,
      nativeInset: _nativeInset,
      flutterInset: _lastMetrics ?? inset,
    );
  }
}

/// Shared presentation geometry: full opening travel, preserved V5 closing.
class HajnalImeHeaderMotion {
  double _progress = 0;
  double _lastInset = 0;
  double _startInset = 0;
  double _startProgress = 0;
  double _endInset = 0;
  bool _opening = false;
  int _generation = 0;

  double sample(HajnalImeTransition value, double headerHeight) {
    final inset = value.inset;
    if (value.generation != _generation) {
      _generation = value.generation;
      _opening = false;
    }
    if (inset <= 0) {
      _progress = 0;
      _opening = false;
    } else if (inset > _lastInset) {
      if (!_opening) {
        _startInset = _lastInset;
        _startProgress = _progress;
        _endInset = value.progress > 0 ? inset / value.progress : 0;
        _opening = true;
      }
      if (_endInset <= _startInset && value.progress > 0) {
        _endInset = inset / value.progress;
      }
      final remaining = _endInset - _startInset;
      if (remaining > 0) {
        final fraction = ((inset - _startInset) / remaining).clamp(0.0, 1.0);
        _progress = _startProgress + (1 - _startProgress) * fraction;
      }
    } else if (inset < _lastInset) {
      _opening = false;
      // A partial opening can close without first jumping to the old full height.
      final closing = (inset / (headerHeight > 0 ? headerHeight : 1)).clamp(
        0.0,
        1.0,
      );
      if (closing < _progress) _progress = closing;
    } else if (value.phase == HajnalImePhase.open) {
      _progress = 1;
    }
    _lastInset = inset;
    return _progress;
  }
}
