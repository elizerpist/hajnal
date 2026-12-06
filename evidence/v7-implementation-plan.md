# Erdő V7 implementation and acceptance

Sources: `HAJNAL_ERDO_V7_IMPLEMENTACIOS_PROMPT.md`, `ERDO_V7_ATVETEL.md`,
`erdo-v7/GRAFIKA.md`, `erdo-v7/terkep-es-kepnezo.webp`,
`erdo-v7/allomasok.json`, `erdo-v7/jutalmak.json`, `erdo-v7/probak.json`.

Architecture: `PathRules` owns topology and legal variants; `WaterController`
owns selection, cached topology and intents; `WaterBoardRepository` remains the
only persistence and reward-grant path. `BoardFrame` owns projection and shared
hit geometry; `station_card.dart` owns card layout. UI forwards stable station
and media identities to the existing single-photo viewer. The v18 database and
existing reward ledger remain the source of truth.

Independent implementation ownership after reproducing the frontier case:
1. Path rules and controller frontier selection, cache and focus, with tests.
2. Board scene and station-card geometry, identity and hit targets, with tests.
3. Station/media definitions and forest asset catalog, repository/migration
   verification, with tests.
4. Integrate the viewer, album, UI callbacks and native release smoke checks.

| ID | Source | Code area | Acceptance | Verification | Status |
| --- | --- | --- | --- | --- | --- |
| V7-1 | Prompt §1; matrix rows 1–2; `erdo-v7/probak.json` | PathRules, controller, frame, board | (4,8) remains visible and tappable after station deploy/selection with straight selected; stock, legal variants, occlusion and cache are correct in both projections and shells. | Dart probe; domain, controller and widget tests pass in four camera/shell combinations; Android tap pending | PARTIAL |
| V7-2 | Prompt §2; `erdo-v7/ket-javitas.webp` | Committed Fényszövő SVG/preview | X junction, four gates and other props preserved in rendered ground and preview. | Design and picker widget checks pass; Android 2D/3D visual review pending | PARTIAL |
| V7-3 | Prompt §3; `erdo-v7/terkep-es-kepnezo.webp` | Scene, card layout, viewer, repository | Three independent ordered reachable 48dp cards; each opens only its photo; locks, album, shown, coexistence, reset and restoration preserved. | Widget, per-photo, repository, pixel and edge/zoom tests pass; Android and visual review pending | PARTIAL |
| V7-4 | Prompt §4; `erdo-v7/ket-javitas.webp` | Committed Kilátó assets/viewer | Correct panda image fills screen, old lookout entry opens it. | Asset and single-image checks pass; Android screenshot pending | PARTIAL |
| V7-5 | Prompt §5; `erdo-v7/allomaslapok.webp`, `jutalomkepek.webp` | Definitions, catalog, repository/UI | Airship port 1/2/3 size and three ordered individual rewards, no duplicate grants. | Design, repository and individual map photo tests pass; Android pending | PARTIAL |
| V7-6 | Prompt §6; `erdo-v7/allomaslapok.webp`, `jutalomkepek.webp` | Definitions, catalog, repository/UI | Storm gardener 1/2/3 size and three ordered individual rewards; last rail control accessible. | Design, repository and individual map photo tests pass; Android pending | PARTIAL |
| V7-7 | Prompt verification section | CI, native tests, release | Preserve v18 saves, geometry, stock, seen flags, signer and upgrade; publish exact tested HUMAN APK. | v18 migration and backup tests pass; full CI, signed native upgrade and public download pending | PARTIAL |

The Android (4,8) fixture deploys the station through the UI and then moves it
to the specified coordinate in the stopped app's database before checking the
physical tap. The exact immediate post-placement camera is separately covered
by the four real WaterPage widget scenarios, not yet by a native device test.
