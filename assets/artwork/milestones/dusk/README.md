# Alkony / Dusk parallel map artwork
Artwork only. Canonical coverage is the R04 forest catalog at `92c634181057ee912954422b25dac54be18e9b48`. Classic assets and gameplay metadata are unchanged.

- `tiles/`: 9 Extended SVG grounds: 3 straight, 3 curves and 3 junctions.
- `stations/`: 22 catalog SVG grounds. The two legacy cinema sizes are in `legacy/`; together the pack covers 8 station families at 1×1, 2×2, 3×3.
- `props/`: 37 independent SVG decorations, including all 3 airships. ViewBoxes and pins are preserved.
- `legacy/`: 15 corresponding SVGs, including base/Basic paths, separate panda, and fallback cinema layers. Names match the existing `sea/` filenames.
- `previews/`: 33 transparent 256×256 PNG picker images (31 catalog images and two fallback cinemas); panda may appear in previews but is not part of a ground SVG.
- `water/indigo_reflection.svg`: one portrait backdrop for both views, already painted with static ripples and reflection. Treat as one image, not a pattern.

Color in the new pack is material-specific, with the old footprints, road anchors/widths, orientations, viewBoxes and pins retained. The art introduces new light/shadow and vegetation on the surfaces. The projected bank wall is assembled from shared geometry by the app: the new source surfaces do not bake taller borders into the playable footprint. Thumbnail bank faces are illustrative. Full-screen reward media and the physical placement/camera logic are out of artwork scope.

[Implementation handoff](../../../../docs/implementation/merfoldkovek/HAJNAL_ALKONY_MAP_IMPLEMENTATION.md)

## Alkony II

Új, festett, lágy fényű dioráma: folytonos tereptextúra az egész állomáson, újragondolt állomásobjektumok és külön panda, tört víztükör és anyagspecifikus árnyalás. A festett objektumok és a víz optimalizált, beágyazott WebP-rétegeket használnak az SVG-kben; az út és a portok geometriája továbbra is vektoros. A dinamikus Kertmozi-vetítés kompozitálását és a játéktér cellaszerződését az artwork nem módosítja. A 3D világ peremének árnyalása és a futásidejű illesztés a külön appintegráció része.

[Alkony II integráció és pixel-átvétel](../../../../docs/implementation/merfoldkovek/HAJNAL_ALKONY_II_ARTWORK_HANDOFF.md)
