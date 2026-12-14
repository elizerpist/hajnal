import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/presentation/ime_transition.dart';

void main() {
  test(
    'real samples open, close and reverse with measured endpoint progress',
    () {
      final tracker = HajnalImeTransitionTracker();
      expect(tracker.sample(0).phase, HajnalImePhase.closed);
      final start = tracker.sample(20, targetInset: 240);
      expect(start.phase, HajnalImePhase.opening);
      expect(start.progress, closeTo(1 / 12, .0001));
      expect(tracker.sample(120, targetInset: 240).progress, .5);
      expect(tracker.sample(240, settled: true).phase, HajnalImePhase.open);
      final closing = tracker.sample(100);
      expect(closing.phase, HajnalImePhase.closing);
      expect(closing.inset, 100);
      expect(closing.progress, closeTo(100 / 240, .0001));
      expect(tracker.sample(160).phase, HajnalImePhase.opening);
      expect(tracker.sample(0).phase, HajnalImePhase.closed);
      expect(tracker.sample(24).progress, .1);
      expect(tracker.sample(0).phase, HajnalImePhase.closed);
      expect(tracker.sample(20, targetInset: 200).progress, .1);
    },
  );

  test(
    'unknown first endpoint is not invented from its first intermediate sample',
    () {
      final tracker = HajnalImeTransitionTracker();
      expect(tracker.sample(20).progress, 0);
      expect(tracker.sample(120).progress, 0);
      expect(tracker.sample(240, settled: true).progress, 1);
      expect(tracker.sample(120).progress, .5);
      expect(tracker.sample(double.nan).inset, 0);
      expect(tracker.sample(-4).active, isFalse);
    },
  );
  test('silence between closing samples never changes its known extent', () {
    final tracker = HajnalImeTransitionTracker();
    tracker.sample(240, settled: true);
    for (var frame = 0; frame < 5; frame++) {
      final closing = tracker.sample(120);
      expect(closing.phase, HajnalImePhase.closing);
      expect(closing.progress, .5);
    }
    final reverse = tracker.sample(180);
    expect(reverse.phase, HajnalImePhase.opening);
    expect(reverse.progress, .75);
    expect(tracker.sample(0).phase, HajnalImePhase.closed);
  });
}
