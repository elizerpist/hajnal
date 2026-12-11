import 'dart:ui';

import 'forest_geometry.dart';
import 'prepared_terrain.dart';

/// Maps immutable fragment identities to reusable world-space dry masks.
class PreparedForestSources {
  final Expando<PreparedTerrainSource> _fragments = Expando();
  final Expando<PreparedTerrainSource> _whole = Expando();

  List<PreparedTerrainSource> resolve(ForestGeometry geometry) {
    final fragments = geometry.fragments.toList(growable: false);
    if (fragments.isEmpty) {
      final existing = _whole[geometry];
      if (existing != null) return [existing];
      final path = geometry.land;
      return [
        _whole[geometry] = PreparedTerrainSource(
          key: geometry,
          path: path,
          bounds: path.getBounds(),
          forest: true,
        ),
      ];
    }
    return [
      for (final fragment in fragments)
        _fragments[fragment] ??= _source(fragment),
    ];
  }

  PreparedTerrainSource _source(ForestLandFragment fragment) {
    final Path path = fragment.land.shift(fragment.origin);
    return PreparedTerrainSource(
      key: fragment,
      path: path,
      bounds: path.getBounds(),
      forest: true,
    );
  }
}
