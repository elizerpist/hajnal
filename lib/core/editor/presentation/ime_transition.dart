enum HajnalImePhase { closed, opening, open, closing }

/// One logical-pixel sample shared by every editor presentation layer.
class HajnalImeTransition {
  const HajnalImeTransition({
    this.phase = HajnalImePhase.closed,
    this.inset = 0,
    this.progress = 0,
  });

  final HajnalImePhase phase;
  final double inset;
  final double progress;
  bool get active => inset > 0;
}

/// Infers direction from real samples; never advances an animation by time.
class HajnalImeTransitionTracker {
  HajnalImeTransition _value = const HajnalImeTransition();
  double _openExtent = 0;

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
    );
  }
}
