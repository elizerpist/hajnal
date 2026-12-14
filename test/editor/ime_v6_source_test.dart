import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/presentation/ime_transition.dart';

Map<String, Object?> event(
  String stage,
  int id,
  double inset, {
  double target = 560,
}) => {
  'stage': stage,
  'generation': id,
  'inset': inset,
  'target': target,
  'opening': target > inset,
};

void main() {
  test(
    'prepare owns first target, converts once, ignores stale end and null',
    () {
      final tracker = HajnalImeTransitionTracker();
      tracker.resolve(0);
      tracker.platformSample(event('prepare', 1, 0), 2);
      expect(tracker.resolve(280).inset, 0);
      tracker.platformSample(event('start', 1, 0), 2);
      tracker.platformSample(event('progress', 1, 200), 2);
      tracker.platformSample(
        event('start', 1, 200, target: 800),
        2,
      ); // duplicate must not replace bounds
      var value = tracker.resolve(280);
      expect(value.inset, 100);
      expect(value.progress, closeTo(100 / 280, .0001));
      tracker.platformSample(null, 2);
      expect(tracker.resolve(280).inset, 100);
      tracker.platformSample(event('prepare', 2, 200, target: 0), 2);
      tracker.platformSample(event('start', 2, 200, target: 0), 2);
      tracker.platformSample(event('end', 1, 560), 2);
      expect(tracker.resolve(0).inset, 100);
      tracker.platformSample(event('progress', 2, 80, target: 0), 2);
      expect(tracker.resolve(0).inset, 40);
      tracker.platformSample(event('end', 2, 0, target: 0), 2);
      expect(tracker.resolve(0).inset, 0);
      tracker.platformSample(event('prepare', 3, 0), 2);
      expect(tracker.resolve(280).inset, 0);
      tracker.platformSample(event('start', 3, 0), 2);
      tracker.platformSample(event('progress', 3, 280), 2);
      expect(tracker.resolve(280).progress, .5);
      tracker.platformSample(event('end', 3, 560), 2);
      value = tracker.resolve(
        0,
      ); // stale Flutter metrics must not reverse the end
      expect(value.inset, 280);
      expect(value.phase, HajnalImePhase.open);
      expect(tracker.resolve(280).inset, 280);
    },
  );
  test(
    'iOS first opening uses WILL bounds and keeps Flutter frame geometry',
    () {
      final tracker = HajnalImeTransitionTracker();
      tracker.resolve(0);
      tracker.platformSample({
        'stage': 'metrics',
        'generation': 1,
        'target': 840,
      }, 3);
      expect(tracker.resolve(20).progress, closeTo(20 / 280, .0001));
      expect(tracker.resolve(100).inset, 100);
      expect(tracker.resolve(100).progress, closeTo(100 / 280, .0001));
      tracker.platformSample(null, 3);
      expect(tracker.resolve(280).phase, HajnalImePhase.open);
      tracker.platformSample({
        'stage': 'metrics',
        'generation': 2,
        'target': 0,
      }, 3);
      expect(tracker.resolve(140).progress, .5);
      tracker.platformSample(null, 3);
      expect(tracker.resolve(0).inset, 0);
    },
  );
  test(
    'cancel before start releases prepare without reusing an old endpoint',
    () {
      final tracker = HajnalImeTransitionTracker();
      tracker.resolve(0);
      tracker.platformSample(event('prepare', 1, 0), 2);
      tracker.platformSample(event('cancel', 1, 0), 2);
      expect(tracker.resolve(0).inset, 0);
      tracker.platformSample(event('prepare', 2, 0), 2);
      tracker.platformSample(event('start', 2, 0), 2);
      tracker.platformSample(event('progress', 2, 200), 2);
      expect(tracker.resolve(280).inset, 100);
    },
  );
  test('malformed channel data cannot change a held frame or generation', () {
    final tracker = HajnalImeTransitionTracker();
    tracker.resolve(0);
    tracker.platformSample(event('prepare', 1, 0), 1);
    tracker.platformSample(event('start', 1, 0, target: 280), 1);
    tracker.platformSample(event('progress', 1, 100, target: 280), 1);
    for (final invalid in [
      {'stage': 'progress', 'generation': 1, 'inset': double.nan},
      {'stage': 'end', 'generation': -1, 'inset': 0},
      'invalid',
    ]) {
      tracker.platformSample(invalid, 1);
      expect(tracker.resolve(280).inset, 100);
    }
  });
  test(
    'new generation with a taller keyboard continues from painted header',
    () {
      final tracker = HajnalImeTransitionTracker();
      final header = HajnalImeHeaderMotion();
      tracker.resolve(0);
      tracker.platformSample(event('prepare', 1, 0), 2);
      header.sample(tracker.resolve(280), 100);
      tracker.platformSample(event('start', 1, 0), 2);
      header.sample(tracker.resolve(280), 100);
      tracker.platformSample(event('progress', 1, 280), 2);
      expect(header.sample(tracker.resolve(280), 100), .5);
      tracker.platformSample(event('prepare', 2, 280, target: 800), 2);
      expect(header.sample(tracker.resolve(400), 100), .5);
      tracker.platformSample(event('start', 2, 280, target: 800), 2);
      expect(header.sample(tracker.resolve(400), 100), .5);
      tracker.platformSample(event('progress', 2, 560, target: 800), 2);
      final middle = header.sample(tracker.resolve(400), 100);
      expect(middle, greaterThan(.5));
      expect(middle, lessThan(1));
      tracker.platformSample(event('end', 2, 800, target: 800), 2);
      expect(header.sample(tracker.resolve(400), 100), 1);
    },
  );
  test('header full opening, V5 closing and reversal remain continuous', () {
    final tracker = HajnalImeTransitionTracker();
    final header = HajnalImeHeaderMotion();
    double sample(double inset, {bool settled = false}) => header.sample(
      tracker.sample(inset, targetInset: 280, settled: settled),
      100,
    );
    expect(sample(0), 0);
    expect(sample(100), closeTo(100 / 280, .0001));
    expect(sample(280, settled: true), 1);
    expect(sample(200), 1);
    expect(sample(50), .5);
    final before = sample(40);
    expect(before, .4);
    expect(sample(40), before);
    final after = sample(41);
    expect(after, greaterThan(before));
    expect(after, lessThan(.41));
    expect(sample(280), 1);
  });
}
