# Runtime javítási hullám

Forrás: `runtime-review.md` 1–9, `HAJNAL_OSVENY_HIBRID_36_37_PROMPT.md` §3,5–6; elfogadott terv: `docs/implementation/bejarhato-osveny/HIBRID_TERV_ES_ATVETEL.md`.

Architektúra: a session és az atomikus scene/snapshot publikálás egyetlen írója a WalkController; a megfestett kép lease-e ugyanitt él. A közös RasterAssetCache egyetlen sorát bővítjük előzetes bájtfoglalással. A manifest birtokolja a tile dekódolt méretét és a gyors térindexet. A frame-minőség külön, szűk application helper; a painter csak kész snapshot-azonosságot és minőséget rögzít. A route birtokolja a controllert a reverse transition végéig. Nincs második cache/engine, UI-ban I/O vagy új dependency.

| ID | Forrás / tulajdonos | Elfogadási feltétel | Ellenőrzés | Státusz |
|---|---|---|---|---|
| R01 | review1 / route+controller | popkor cancel, resource release route.completed után egyszer | audit agent route widget teszt | DONE |
| R02 | review2 / controller | prepare utáni viewport revision új cél-előkészítést kér commit helyett | runtime regression | DONE |
| R03 | review3 / cache+catalog+controller | exact tile bytes, decode előtti foglalás, aktív+reserved peak, rounded LOD kétképes manifest budget, csökkenéskor trim | cache és runtime regression | DONE |
| R04 | review4 / controller | target igazolt frame elengedi inaktív baseline/korábbi festett képet | quiet switch+pressure | DONE |
| R05 | review5 / quality+painter | tényleges megfestett állapot, actor-only frame és monoton teljes/leghosszabb idő, background kizárás | runtime quality regression | DONE |
| R06 | review6 / controller | post-frame confirm zár switch/cold/first usable; optional nem késleltet | runtime regression | DONE |
| R07 | review7 / catalog+controller | tilesIn látható keresés és egyszer cache-elt fullLOD1 | strukturális kontroll+regression | DONE |
| R08 | review8 / controller | bounds/text validálás vector load előtt | invalid bounds regression | DONE |
| R09 | review9 / catalog | pontos [1,2,4,8,16], tört density elutasítva | fractional density regression | DONE |

A célzott RED/GREEN bizonyítékok alább szerepelnek. A teljes feature, végső bundle, screenshot, CI/APK és fizikai átvétel a fő végrehajtó feladata; ez a jelentés önmagában nem feature-átadás.

## RED bizonyíték

Ubuntu proot / Flutter 3.41.4:

- `flutter test test/walkable_path_runtime_regression_test.dart --reporter expanded`: **0 PASS / 8 RED**, a hat eredeti regresszió mind elvárt működési hibán bukott; az actor-only minőség 1-et számolt 3 helyett, beginClose API hiányzott. Log: `runtime-regression-red.log`.
- `flutter test --no-pub test/raster_asset_cache_test.dart --reporter expanded`: a két új reservation/manifest teszt a még hiányzó `estimateBytes`/`reservedBytes` API miatt compile-RED. Ez külön API-RED, nem futtatott viselkedési bizonyíték. Log: `runtime-cache-red.log`.

A két DPR grid-próba valódi 512px mag/2px gutter és 1/2/4/8/16 térindex-geometriával, manifestből számolt bájtokkal vizsgál két jelenetet. A natív képek kicsik, a RasterImage byte-contract tesztadapter jelenti a nagy méretet: nem foglalunk több száz MiB-ot a telefonon. Ez könyvelési regresszió; valódi dekóder/GPU/RSS és telefonos biztonság nem következik belőle. A valódi dekódolt méret/manifest eltérés külön cache-tesztben bukik.

A controller továbbra is egyetlen összefüggő scene/session-publication tulajdonos. A minőségi intervallumok külön `WalkQuality` egységbe kerültek; nincs erőforrás-munka a paint során. A controllerben maradó kapcsolódó felelősségek: intent/session, előkészítés/switch revision és cache lease, hit vizsgálat. További általános keretrendszer helyett a meglévő tulajdonos bővült.

## Első GREEN és további szűk ellenőrzés

`flutter test --no-pub --no-test-assets --concurrency=1 test/raster_asset_cache_test.dart test/walkable_path_runtime_regression_test.dart test/walkable_path_hybrid_test.dart --reporter expanded`: **28/28 PASS**, `runtime-targeted-green.log` (8 cache, 10 runtime, 10 megőrzött hybrid-regresszió). Előtte `runtime-targeted-first.log`: 23 PASS / 5 RED; két cache pressure/sorhossz eset, két 16MiB-prediktívperem eset és egy teszt-hiba. A minőségi teszt valódi meglévő Flutter-frame-eket most explicit kér: egy puszta pump üresjáratban nem hoz létre frame-et. A produkciós figyelő továbbra sem kér frame-et.

További prompt-egyezés:

- A pan irányú prioritás és a fix zoomfókusz a meglévő előző/aktuális kameramátrixból származik; csak a discardable képcsempe-sorrendet módosítja. A `runtime-priority-red.log` hiányzó helper API-RED-et, a későbbi részfutás a prioritásteszt PASS állapotát rögzíti.
- A commit utáni, de confirm előtti viewport-frissítés új regressziója `runtime-after-commit-red.log`: kívánt 8 helyett 1 volt. A committed target most is készíthet friss fedést, miközben a mozgás az igazolásig szünetel.
- A `runtime-targeted-final.log` **megszakított részfutás**, nem végső GREEN: az új controller-only teszt natív előkészítését kezdetben FakeAsync-zónából indította. A teszt ezt a többi native-esettel azonos runAsync mintára javította; az új végső futás külön `runtime-architecture-verified.log` alatt szerepel.
- A valódi Page metrics→frame-commit út külön widget-regressziója RED volt (`widget-metrics-red.log`), majd az időben közölt View méret/DPR után PASS. A teljes diagnosztika/widget kör 28/28 PASS (`diagnostics-widget-verified.log`); ebben a route.completed és a metrics ág is szerepel.

Az első testparancs még pub-feloldással ment; a későbbiek `--no-pub` módban futottak. A szintetikus tesztek `--no-test-assets` módban nem másolják újra a teljes generált offline bundle-t. A valódi bundle/font és képi ellenőrzéshez ez a kapcsoló nem helyettesít asset-ellenőrzést.


## Végleges runtime-változás és kapu

A Page `didChangeMetrics` még a transient targetcommit előtt közli a valódi View fizikai méretéből/DPR-éből számolt viewportot. A meglévő `_view` helper kap méret/DPR felülírást; a layout továbbra is a Page kameratulajdonosa. A még aktív régi scene új viewportját a védett teljes LOD1-ből azonnal újrakomponáljuk. A kamera minimuma ugyanaz a `WalkCameraView.minimum` tulajdonos.

Az aktív térkép teljes LOD1 biztonsági fedése védett, manifestből könyvelt kivétel: a látható required fedés után készül, a discardable prediktív perem előtt. Memórianyomáskor a nem látható magas LOD/inaktív/optional adatok ürülnek előbb. A leváltott baseline védelme az első igazolt targetframe-nél lejár. A keret a required és target, az aktuális snapshot és az utolsó ténylegesen festett snapshot egyedi kulcsunióját, egy dekódolási foglalást és legfeljebb 16 MiB prediktív mozgásteret tartalmaz; meg nem festett korábbi snapshotok lease-e nem halmozódik.

Hat külön paintcounter van: `base_paint`, `decoration_paint`, `road_paint`, `overlay_paint`, `actor_paint`, `foreground_paint`. A `static_paint` csak a három rasztersík összege. A hat festőt ténylegesen meghívó célzott teszt mindegyiket 1-nek, a statikust 3-nak igazolja. Ez a számláló önmagában nem teljesítménymérés.

Utolsó runtime csomag: **31/31 PASS** (cache8 + runtime13 + megőrzött hybrid10), majd ugyanebben a parancsban a TELJES `test/architecture/` mappa. A teljes architecture első köre 69 PASS / 2 RED volt; a két szűk dependency-manifest eltérést a fő végrehajtó javította. A három érintett boundary fájl újrafuttatva 24/24 PASS, az új exact UI-import show-list teszttel együtt. Az unchanged architecture fájlokat nem futtattuk újra.

Szimulált 512px-magos kétjelenetes grid, DPR3 és DPR4: keret **294 311 664 B**, aktív/csúcs **292 444 784 B**, futó foglalás az előkészítés lezárásakor **0 B**. Ez a manifest-bájtkönyvelés regressziója; a natív fixture képei kicsik. Nem igazol telefonos biztonságot. A végső valós manifestből számolt keret eltérhet, a codec/GPU/vektor/process-RSS hozzáadódó költségét fizikai mérés nélkül nem számszerűsítjük.


## Végső ellenőrzési napló

Minden alábbi parancs Ubuntu prootban futott, a worktree teljes fizikai útvonaláról, `/home/flutteruser/flutter/bin/flutter` binárissal; nincs Termux-host Flutter, APK build, commit vagy push. A formai ellenőrzés ugyanezen SDK `dart format` parancsa volt.

1. `flutter test --no-pub --no-test-assets --concurrency=1 test/raster_asset_cache_test.dart test/walkable_path_runtime_regression_test.dart test/walkable_path_hybrid_test.dart test/architecture --reporter expanded`: **31/31 runtime/cache/hybrid PASS**, utána **69 architecture PASS / 2 RED**. Log: `runtime-architecture-verified.log`. A hibák a Page typed camera view-importjának és a négy application render-preparation szerződés pontos UI-geometria importjának deklarációi voltak; nem viselkedési kivételek.
2. A fő végrehajtó a két global boundary tulajdonos/reason/scope/removal-condition bejegyzését pontos fájlokra szűkítette. A feature boundary külön ellenőrzi a négy teljes `dart:ui show` listát és a Flutter-mentes domaint; nincs általános allowlist. `flutter test --no-pub --no-test-assets --concurrency=1 test/architecture/boundary_test.dart test/architecture/dependency_graph_test.dart test/architecture/walkable_path_boundary_test.dart --reporter expanded`: **24/24 PASS**, `runtime-boundary-recheck.log`.
3. `flutter test --no-pub --no-test-assets test/walkable_path_widget_test.dart --plain-name "warm walk reuses hybrid resources and graph preparation" --reporter expanded`: **1/1 PASS**, `runtime-static-counters-green.log`. A meglévő meleg, állókamerás próba változatlan zérófeltételei mellett az új decoration/overlay kulcsok is jelen vannak és 0-k; a trace actor paint/movement tick=1, az öt többi festősík/static/decode/miss/build=0. Ez a konkrét fontbundle korábban ellenőrzött helyi testasset-cache-ét használta.

4. `flutter analyze --no-pub lib/core/raster_asset_cache.dart lib/features/walkable_path/application/walk_catalog.dart lib/features/walkable_path/application/walk_controller.dart lib/features/walkable_path/application/walk_quality.dart lib/features/walkable_path/application/walk_tiles.dart lib/features/walkable_path/application/walk_view_data.dart lib/features/walkable_path/presentation/walk_painters.dart lib/features/walkable_path/presentation/walk_page.dart lib/app/hajnal_app.dart test/raster_asset_cache_test.dart test/walkable_path_runtime_regression_test.dart`: **No issues found**, 22,7 s; `runtime-analyze-final.log`. Az első analyze 10 kapcsos-zárójeles info lintet talált (`runtime-analyze.log`), ezeket javítottuk. A végső `git diff --check` tiszta.

Az utolsó formai kör csak a kapcsos zárójeles lint-eket és a közös 64px prediktívperem konstans használatát rendezte; újabb teljes runtime-kört nem indokolt. A H09 kameraátfedéshez a controller külön `pan_during_movement` számlálót is ad: kizárólag tényleges moved && !pinch && pan && canAdvance esetén nő; a tágabb `camera_during_movement` megmarad. Az ehhez tartozó szigorított diagnosztikai regresszió és classifier az audit/fő végrehajtó tulajdona, saját RED/GREEN bizonyítékkal.

Nyitott fizikai ellenőrzések: a végső valós bundle méret/SHA/képegyezés, tényleges decoder/GPU/process-RSS/p95, screenshot és human APK nem e szintetikus runtime-kör bizonyítéka. Ezeket a fő végrehajtó vezeti a feature átvételi checklistjében; a kilenc runtime-review javítás célzott feltételei DONE.


## R10 – ugrásszerű zoom/DPR és helyi hiszterézis

A fő végrehajtó záró kódellenőrzése külön §5 eltérést talált: LOD16-ról need3,9-re váltáskor a korábbi kód a nyers minimum4 küszöbéhez hasonlított, ezért tartósan16-ot tartott. A szomszédos4/8 határ hiszterézise8-at indokol. Az új regresszió valódi fixture-controlleren reprodukálta (`runtime-lod-jump-red.log`: várt8, kapott16). A lefelé lépkedő változat minden szomszédos határ 85%-os küszöbét külön vizsgálja; felfelé a legkisebb elegendő szint azonnal marad.

A teljes érintett runtime-fájl **14/14 PASS** (`runtime-lod-jump-green.log`): 16→8→4→2→2→1 zoom/DPR-sor, valamint az eredeti13 eset. Cache/hybrid/widget teljes helyi kör nem ismétlődött; a valódi assetes kamerakontroll később külön kötelező. Ez erőforrás-választási javítás, nem új kameraengine vagy telefonos sebességállítás. A controller és regressziós fájl célzott analyze eredménye `runtime-lod-jump-analyze.log` alatt szerepel.
