/// Shared nearest-rank p95 and conventional median, preserving sample order
/// for consecutive over-budget frames. Units are supplied by the caller.
class TimingDistribution {
  TimingDistribution(Iterable<num> samples, {num? budget}) {
    final ordered = samples.toList();
    n = ordered.length;
    if (budget != null) {
      var run = 0;
      overBudget = 0;
      longestOverBudget = 0;
      for (final sample in ordered) {
        run = sample > budget ? run + 1 : 0;
        if (run > 0) overBudget = overBudget! + 1;
        if (run > longestOverBudget!) longestOverBudget = run;
      }
    }
    if (n == 0) return;
    ordered.sort();
    median = n.isOdd
        ? ordered[n ~/ 2]
        : (ordered[n ~/ 2 - 1] + ordered[n ~/ 2]) / 2;
    p95 = ordered[(n * .95).ceil() - 1];
  }
  late final int n;
  num? median, p95;
  int? overBudget, longestOverBudget;
}
