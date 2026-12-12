/// Presentation-only asset selection; world identities and geometry stay shared.
enum MapArtworkTheme {
  classic,
  dusk;

  static const _forest = 'assets/artwork/milestones/forest/';
  static const _sea = 'assets/artwork/milestones/sea/';
  static const _dusk = 'assets/artwork/milestones/dusk/';

  static const _detailedStations = {'forditott_obszervatorium', 'csillagvonat'};
  static const _detailedRoads = {
    'straight_meadow',
    'straight_pines',
    'straight_gorge',
    'curve_meadow',
    'curve_fern',
    'curve_reeds',
    'tee_glade',
    'tee_spring',
    'tee_waypost',
  };
  static const _basicRoads = {
    'legacy/road_straight.svg',
    'legacy/road_curve.svg',
    'legacy/road_tee.svg',
  };

  static String _detail(String path) {
    final dot = path.lastIndexOf('.');
    return '${path.substring(0, dot)}_detail_v4${path.substring(dot)}';
  }

  String asset(String path) {
    var resolved = path;
    if (this == dusk && path.startsWith(_forest)) {
      resolved = '$_dusk${path.substring(_forest.length)}';
    } else if (this == dusk && path.startsWith(_sea)) {
      resolved = '${_dusk}legacy/${path.substring(_sea.length)}';
    }
    final root = this == classic ? _forest : _dusk;
    if (!resolved.startsWith(root)) return resolved;
    final relative = resolved.substring(root.length);
    for (final station in _detailedStations) {
      if (relative == 'props/${station}_hero.svg' ||
          relative == 'props/${station}_annex.svg' ||
          relative == 'previews/${station}_1x1.png' ||
          relative == 'previews/${station}_2x2.png' ||
          relative == 'previews/${station}_3x3.png') {
        return _detail(resolved);
      }
    }
    if (this == dusk &&
        (_basicRoads.contains(relative) ||
            _detailedRoads.any((road) => relative == 'previews/$road.png'))) {
      return _detail(resolved);
    }
    return resolved;
  }

  /// Composition overlays are for the placed ground, never inventory previews.
  String groundAsset(String path) {
    final resolved = asset(path);
    if (this == classic || !resolved.startsWith(_dusk)) return resolved;
    final relative = resolved.substring(_dusk.length);
    if (relative.startsWith('tiles/') ||
        relative.startsWith('stations/') && relative.endsWith('_ground.svg') ||
        relative.startsWith('legacy/garden_cinema_') &&
            relative.endsWith('_ground.svg')) {
      return _detail('${_dusk}composition/$relative');
    }
    return resolved;
  }

  String? get waterAsset =>
      this == dusk ? '${_dusk}water/indigo_reflection.svg' : null;

  String? stationPreview(String station, int size, String? original) {
    if (original != null) return asset(original);
    if (this == dusk &&
        station == 'garden_cinema' &&
        (size == 1 || size == 2)) {
      return '${_dusk}previews/garden_cinema_${size}x$size.png';
    }
    return null;
  }

  String get label => this == classic ? 'Régi' : 'Alkony';
}
