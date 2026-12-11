/// Opt-in counters for measuring the board without changing its state.
abstract final class BoardMetrics {
  static bool enabled = false;
  static int snapshots = 0;
  static int polygonClips = 0;
  static int cardFallbacks = 0;
  static int worldBuilds = 0;
  static int localBuilds = 0;
  static int contourBuilds = 0;
  static int imagePreparations = 0;
  static int templateBuilds = 0;
  static int spatialIndexCellsChanged = 0;
  static int landClipBuilds = 0, landClipHits = 0;

  static void reset() {
    snapshots = 0;
    polygonClips = 0;
    cardFallbacks = 0;
    worldBuilds = 0;
    localBuilds = 0;
    contourBuilds = 0;
    imagePreparations = 0;
    templateBuilds = 0;
    spatialIndexCellsChanged = 0;
    landClipBuilds = landClipHits = 0;
  }
}
