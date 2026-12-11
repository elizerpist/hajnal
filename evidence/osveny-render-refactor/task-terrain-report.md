# Terrain delta investigation — incomplete

Source: `docs/implementation/merfoldkovek/HAJNAL_OSVENY_RENDER_REFAKTOR_PROMPT.md`, §2–3; checklist RR-06–09; plan task 3. No application changes were made. RR-06, RR-07 terrain preview, RR-08 and RR-09 remain NOT DONE. No prepared terrain switch or API has been delivered. No RED/GREEN tests were added and no performance improvement is claimed.

## Existing ownership and constraints

`ForestBlockCache` owns the local fragment scene and preview promotion. `ForestLandFragment` caches clipped local masks and boundary groups. `DuskSurface` adds basic/cinema/port masks, unions the resulting complete dry topology, then samples each complete contour at five-unit metric intervals. Each edge stores the contour-relative cumulative distance and determines its normal by checking the combined land. `ForestGround` records separately clipped fragment pictures; its dusk surface and these retained pictures do not yet share one dry-coverage contract.

A local edit can alter contour connectivity, its starting point, cumulative lengths and the positions of five-unit samples even far along the same connected contour. Reusing the existing pre-sampled `ForestLandFragment.boundary` directly does not demonstrate equivalent full-union geometry, normals, or UVs, and excludes the extra basic/cinema connector masks. Reusing `DuskSurface` as-is retains the expensive full union and full contour walk. Neither is an acceptable implementation of the task.

## Candidate for a follow-up

Cache chunk-local dry paths and curve perimeter segments with explicit neighboring dependencies, using the same forest, basic, cinema and connector topology. Stitch directed surviving curves across chunk boundaries, cancel internal boundaries, and store stable geometry/normal data separately from contour-relative UV offsets. Recompute affected local curves and only dependent contour prefix distances; retain remote geometric edges. Preview needs its own overlay and exact-input promotion. Test split/merge/holes, internal seams, absolute shader coordinates, and normals against an independent full-union oracle. Skia clipping, curve orientation, contour origin and sampling precision still need to be established experimentally; no equivalence or measured performance result is asserted here. A material UV phase difference requires explicit evaluation rather than an unverified claim of parity.

Baseline verification: `flutter test test/milestones/dusk_surface_hotpath_test.dart` passed under Ubuntu proot; it exercises the current complete-surface implementation only and is not evidence that the requested refactor exists or that phone rendering improved.
