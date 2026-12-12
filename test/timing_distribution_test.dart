import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/diagnostics/timing_distribution.dart';

void main() {
  test('timings keep median/p95 and chronological runs separate', () {
    final stats = TimingDistribution([10, 20, 30, 5], budget: 16.7);
    expect(stats.n, 4);
    expect(stats.median, 15);
    expect(stats.p95, 30);
    expect(stats.overBudget, 2);
    expect(stats.longestOverBudget, 2);
    final interleaved = TimingDistribution([20, 10, 30, 5], budget: 16.7);
    expect(interleaved.median, stats.median);
    expect(interleaved.longestOverBudget, 1);
    expect(TimingDistribution([1, 2, 3]).median, 2);
    expect(TimingDistribution([]).p95, isNull);
    expect(TimingDistribution([]).overBudget, isNull);
    expect(TimingDistribution([], budget: 8.33).longestOverBudget, 0);
  });
}
