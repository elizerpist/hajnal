import 'forest_catalog.dart';

/// One pure asset manifest shared by resource preparation and rendering adapters.
({Set<String> svg, Set<String> images}) forestAssetsFor(
  ForestCatalog catalog,
  Iterable<String> artworkIds,
) {
  final artwork = artworkIds
      .map((id) => catalog.artworks[id])
      .whereType<ForestArtwork>()
      .toList();
  return (
    svg: {
      for (final art in artwork) art.ground,
      for (final art in artwork)
        if (art.actor != null) art.actor!.sprite.asset,
      for (final art in artwork)
        for (final prop in [...art.props, ...art.shoreSlots])
          catalog.sprites[prop.sprite]!.asset,
    },
    images: {
      for (final art in artwork)
        if (art.screenSurface != null) art.screenSurface!.contentAsset,
    },
  );
}
