# Csillag állomások implementation plan

**Goal:** A két meglévő artworkkel készült állomás és öt háromképes jutalomgaléria bekötése az 1563be8 bázison.
**Architecture:** A `stationDefinitions` és a meglévő katalógus a két kizárólagos runtime definíciógazda; az index csak forrásadat. A meglévő controller → repository → perzisztencia és útelérhetőség mechanizmusát használjuk. A kész renderert és sémát nem módosítjuk. A pályanézet a meglévő immutable állapotot jeleníti meg; preview lokális, mentés kizárólag repository-n át történik.
**Sources:** `docs/implementation/merfoldkovek/HAJNAL_CSILLAG_ALLOMAS_IMPLEMENTACIO_PROMPT.md`, `HAJNAL_CSILLAG_ALLOMAS_ASSET_INDEX.json`, `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md` 5. §, `docs/HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO.md` Screen 21; artwork commit 4a35705; vizuális referenciák: `docs/references/source-of-truth/haladas_naptar_stat.png`, `assets/artwork/milestones/{forest,dusk}/previews/{forditott_obszervatorium,csillagvonat}_{1x1,2x2,3x3}.png`. A régi referenciakép naptári mérföldkő-rácsa helyett az újabb prompt és a meglévő térképes flow irányadó.
**Constraints:** régi mentés, eredeti jutalmak és Kertmozi vászon megőrzése; jutalomütemezés, renderer, artwork kapcsoló, adatbázisséma változatlan; szüneteltetett laghiba körön kívül.

## Independent implementation tasks

1. **Catalog/artwork**: extend `assets/artwork/milestones/forest/catalog.json`, `assets/artwork/milestones/dusk/materials/composition_map.json`, relevant asset manifest and generated templates/fingerprint with exact index records. Test geometry, gate symmetry, artwork decode and source parity. Do not edit milestone domain/repository files.
2. **Stations/rewards**: extend `lib/features/milestones/domain/milestone_definition.dart`, reward image-size lookup, existing selection path and focused repository/gallery tests. Preserve scheduling, existing media keys and cinema canvas; inspect existing idempotence before selecting legacy behavior. Do not edit artwork catalog/templates.
3. **Integration and verification**: extend architecture boundary contracts before production edits, integrate both streams, validate all six size placements and gallery/card states, verify old connected/unconnected saves, 2D/3D both palettes with adjacent path screenshots, dense-board image/card controls, full analysis/tests and template check. Append journal, re-read checklist, commit and push. Build the required HUMAN artifact only after passing checks and journal commit.

## Architecture card

A hibák, elutasítások és tranzakciók gazdája a meglévő `WaterController` / `WaterBoardRepository`; a képi assethibát a meglévő preparation/session kezeli. Új tartós state, új runtime index vagy párhuzamos renderer nem keletkezik. A jelen feladat a meglévő, nagy `WaterPage`-et nem növeli, szerkezetét nem változtatja.

| State | Owner / lifetime | Write/publication |
| --- | --- | --- |
| Station definitions and media | domain milestone registry / immutable | one runtime registry, artwork index only input |
| Selected size and preview | existing controller / screen | no persistence before placement |
| Placed stations, inventory, earned/shown rewards | water repository / persistent | existing repository transaction and domain reachability |
| Gallery rendering and card identity | existing presentation / view lifetime | forwards intent, no storage workflow |
| Geometry and illustration references | forest catalog and dusk composition / immutable | existing catalog pipeline, no new renderer |

## Acceptance checklist

| ID | Source | Code area | Acceptance condition | Verification | Status |
| --- | --- | --- | --- | --- | --- |
| CS-01 | prompt §1, asset index | catalog, domain, selector | both stations 1/2/3 size, four gates, exact index geometry and previews, selectable/placeable without schedule change | source parity, selection/placement and off-center gate tests | DONE |
| CS-02 | prompt §1 | dusk composition, manifest, templates | both themes and six exact compositions; existing archive parity and saves retained | decode/viewBox, template fingerprint check | DONE |
| CS-03 | prompt §2, index | milestone registry, gallery | five galleries each three unique keyed full/card media, original first, canvas stays original | media identity, size IHDR, gallery state/widget tests | DONE |
| CS-04 | prompt §2 | repository, reachability | old connected/unconnected saves retain original inventory/key/shown; no duplicate grant or renewed old notice; existing idempotent rule or explicit handoff decision | legacy repository tests | DONE |
| CS-05 | prompt §3 | map presentation | real placed station with adjacent path/station in both themes and 2D/3D, seams and targets valid | app screenshot/pixel tests | DONE |
| CS-06 | prompt §3 | card/image loading | dedicated bounded cards; no simultaneous 12 full-image decode; dense board card/visibility controls | source/readiness/widget regression tests | DONE |
| CS-07 | AGENTS architecture gate | domain/application/data/presentation | existing owners and boundaries preserved, no duplicate mechanism | architecture suite, inspection | DONE |
| CS-08 | prompt §3 and AGENTS delivery | journal, CI | checks and journal prepared before commit; exact-SHA online HUMAN follows | test results, journal and source inspection | DONE |

**Evidence / limits:** targeted catalog/geometry 34/34, station/regression 81/81 and PNG/legacy 14/14; gallery 5/5, dense visibility 1/1, image matrix 1/1. After the first broad run reported 1213 PASS / 5 FAIL, its two stale test files were corrected and the affected parity, four Holdstég views and off-center gate suite passed 8/8. Full `flutter analyze` is clean; format 527 files unchanged; generated schema-v18 matches and build_runner leaves the generated database source unchanged. The final exact-SHA online CI remains a pre-build delivery gate.

**Visual scope:** 24 real board-view captures; the five-pixel centerline test covers 88/96 gate views, with 8 1×1 south-gate samples covered by the existing label. It does not assert every pixel of every gate; the immutable 1×1 Dusk train artwork has a two-pixel sparkle over the northern centerline. The owner performs physical acceptance.

**Legacy connected save:** the existing idempotent reachability update grants the added images on the next successful map edit, not on load; original reward, `shown` and inventory remain untouched. This is the explicit handoff decision allowed by prompt §2.
