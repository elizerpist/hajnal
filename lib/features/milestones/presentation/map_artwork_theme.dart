/// Presentation-only asset selection; world identities and geometry stay shared.
enum MapArtworkTheme {
  classic,
  dusk;

  static const _forest = 'assets/artwork/milestones/forest/';
  static const _sea = 'assets/artwork/milestones/sea/';
  static const _dusk = 'assets/artwork/milestones/dusk/';

  String asset(String path) {
    if (this == classic) return path;
    if (path.startsWith(_forest)) {
      return '$_dusk${path.substring(_forest.length)}';
    }
    if (path.startsWith(_sea)) {
      return '${_dusk}legacy/${path.substring(_sea.length)}';
    }
    return path;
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
