# V131 terhelés → V132 célzott átadás

Szerződés: [prompt](../../docs/implementation/merfoldkovek/HAJNAL_OSVENY_V131_TERHELES_JAVITAS_PROMPT.md), pontos tervezési commit `1cd4e45f9394204ec3e37945267a2092c7f25c2d`; tesztelt appalap `1076fca33cfb0264ff49a69f9ba6a3f706bc5873`. [Követelménylista](acceptance.md), [gazdák/terv](../../docs/superpowers/plans/2026-12-11-osveny-v132.md).

## Egyetlen geometriai javítás

A ForestBlockCache már felajánlotta és elfogadta ugyanazt a preview jelenetet coastként. A `_LocalScene` overlayének iterátora a változatlan elemeket, majd a módosítottakat járja be. `_OverlayMap.applyToBase` viszont az eredeti base-map pozícióján hagyta a lecserélt kulcsot. A fragmentumhalmaz/objektumok megmaradtak, a sorrend elveszett. Az exact komponensellenőrzés helyesen elutasította ezt a más sorrendű bemenetet, és ismét fallbacket számolt.

A négysoros javítás a módosított kulcsokat a base-ből is eltávolítja a meglévő `addAll(changed)` előtt. Így a commit bejárása az előnézet **már használt** addPath-sorrendjét tartja meg. Nincs sorrendfüggetlen kulcs, közelítő Path-egyezés, új TerrainArtifactKey, megemelt budget vagy fallback-algoritmuscsere. A 256-os chunk/128-as halo, fill/UV/normál, anyag és artwork megmarad. A komponens-találat ugyanazokat a maszkokat és partrekordokat őrzi.

A bounded `retained_counts` döntésében terrain-/korábbi preview-ticket, a külső frame world/camera/edit revíziója, cél/forgatás/variant/seed, promotion offered/accepted/rejected és ok, fragmentum/anyag/Basic/Kertmozi/preview-port inputváltozás szerepel. A komponens a meglévő összehasonlításból közli a kulcs/sorrend, Path-identitás, bounds és forrástípus eltérését, exact hit/építés, első trial-hiba vagy későbbi skip okát. Legfeljebb 16 döntés, explicit elhagyott döntésszám. Nincs diagnosztikai globális hash vagy új Path-mérés; a terrain-idők egymásba ágyazottak.

## Reprodukció és A/B

A `test/milestones/support/v131_dense_fixture.dart` nyilvános, szintetikus pályája 22 út + nyolc állomás, seed466, revision42, serial8, készlet10/típus. Két T köt össze egy nagy, folytonos száraz komponenst; a két szabályos útvég megakadályozza, hogy a típusgomb a capture előtt automatikusan kijelöljön. Kártyák be, Alkony/Extended/3D/fullscreen/1×. Ugyanazon (11,7) célra Egyenes vagy Kanyar, valódi célkoppintás → Lerakás → WaterController → WaterBoardRepository/SQLite tranzakció. A visszaállítás kizárólag `NativeDatabase.memory` adatbázist érint; személyes mentéshez nincs hozzáférés vagy reset.

A [végső RED](final-red.log), [RED raw](final-red.json) az azonos jelenet/fragmentumhalmaz mellett elveszett sorrenden és második fallbacken bukik. A [baseline](ab-before.json) és [javított](ab-after.json) áganként két művelet × n10. Az [összesítés](ab-summary.json) nearest-rank p95, páros (típus, ismétlés) különbségek és minden minta. A [provenance](ab-provenance.json) fájlonkénti SHA-256-tal igazolja: a két végső forrás csak [ebben a patchben](terrain-order.patch) tér el. Renderer, diagnosztika, fixture, hám és assetpayload azonos.

A reprodukálható parancs, külön tesztmunkafában, a végleges forrásból:

```sh
# Baseline: kizárólag a négysoros fix fordítottja; APK-t ebből nem készítünk.
git apply -R evidence/osveny-v132/terrain-order.patch
proot-distro login ubuntu -- bash -lc 'cd /data/data/com.termux/files/home/ubuntu/flutteruser/flutterapps/hajnal/.worktrees/osveny-render-refactor && V131_OBSERVE=1 V131_N=10 V131_OUTPUT=evidence/osveny-v132/repro-before.json /home/flutteruser/flutter/bin/flutter test test/milestones/v131_preview_commit_test.dart --reporter expanded'
git apply evidence/osveny-v132/terrain-order.patch
proot-distro login ubuntu -- bash -lc 'cd /data/data/com.termux/files/home/ubuntu/flutteruser/flutterapps/hajnal/.worktrees/osveny-render-refactor && V131_N=10 V131_OUTPUT=evidence/osveny-v132/repro-after.json /home/flutteruser/flutter/bin/flutter test test/milestones/v131_preview_commit_test.dart --reporter expanded'
python scripts/summarize_v131_handoff.py evidence/osveny-v132/repro-before.json evidence/osveny-v132/repro-after.json
```

A baseline-only `V131_OBSERVE=1` a várható optimalizációs assertiont engedi meg; a tényleges lerakás/készlet/revízió/állomások és azonos jelenet assertionjei akkor is élnek. Normál CI-ben nincs ez a változó, az exact hit kötelező. A baseline futás után a fixet kötelező visszatenni; a végső mérés után fájl-hash ellenőrizte a helyreállított forrást.

Idők: Ubuntu/proot ARM64, Flutter3.41.4/Dart3.11.1 debug/JIT software Skia; nem Android profile és nem telefonos raster. Az input→draw a tényleges pointer-up és matching raw draw timestamp különbsége, nem a post-frame callback ideje. Az aktív select+commit összeg kizárja a köztük eltelt hámvárást; a teljes input-lánc span ezt is tartalmazza. A `*_harness_us` mezők vizsgálatot/exportot is tartalmaznak, **nem teljesítmény-mérőszámok**, az összesítő nem használja őket. Surface/terrain/fallback nested, nem összeadandó. Az előnézet költsége külön marad: gyorsabb commitból önmagában nem következik teljes interakciós nyereség.

A korai `before-attempt` kör mind20 nyers műveletet megőrizte, de a teszt kétszer dispose-olta a route által már felszabadított recordert; nem teljes green kör. A `before` a javítás előtti sikeres korai n10-kör. A két végső `ab-*` a canonical összehasonlítás. A korai entry-status/focus naplók a marker hiányát és egy kinyeréskor hiányzó widget.controller hivatkozás fordítási hibáját őrzik; nem sikeres forráskapuk.

[A végső teljes táblázat és a regressziók](ab-results.md). A commit-részmunka csökkent; az egyenes aktív összeg és mindkét teljes span nőtt. Ez nem általános telefonos gyorsulási eredmény.

## Külön kamera- és belépési kontroll

[Rövid, végrehajtható két telefonos próba](phone-controls.md): kártya ABBA, szükség esetén rögzített kártyával dekoratív víz ABBA; külön actual Főmenü előtt élesített cold/warm entry. Üres telefonos kontroll csak külön tesztprofil/fixture, személyes reset nélkül.

A meglévő kártyakapcsoló kikapcsolt állapotában a kártyaképek/specifikációk mellett a fölösleges layout-input/listaépítés is kimarad. A közös világ és állomásfelirat megmarad. A vízkapcsoló csak route-életű presentation kontroll; a background SVG/dekoratív hullám beadását kapcsolja, alapból be van kapcsolva. Nem terrain-, hit-test-, tárolási vagy víztopológiai bemenet, és mérés alatt nem állítható.

Az export nyers engine build/raster mellett `total_span_us` értéket ad. Frissítés/budget, cardsEnabled, decorativeWaterEnabled, revíziók és veszteségek megmaradnak. A [script](../../scripts/summarize_v131_handoff.py) `--phone` módja külön capture-enként n/medián/p95, budget feletti arány és egymást követő hosszú minták hosszát adja; hiányzó totalSpan nem lesz nulla. A jelentett engine-minták sorozata nem fizikai vsync-drop, az órák nincsenek inputhoz/SurfaceFlingerhez illesztve.

A belépés `entry_map_reactive` végpontja a tényleges draw-proof, aktuális world/camera/edit/theme/capture, matching publication, board-ready és hit-test együttes ellenőrzése. A korábbi empty_board/első draw már lezárhatta az op-ot a matching publikáció előtt; a meglévő recorder kizárólag az opening op későbbi, bounded capture-ön belüli mérőpontját engedi. Egyetlen render/readiness tulajdonos marad; a diagnosztikai proof nem irányít UI-t vagy játékot. A visszatérő képnézet és az entry ugyanazt a meglévő hit-test próbát használja.

A telefonos E2-ben a kamera terrain hitje 4–10µs volt. Ez cáfolja a drága kameraterrain-miss feltételezését az ott mért 11 műveletre; nem bizonyítja önmagában a kártyát/vizet/GPU-t. Az E3 nem tartalmazott belépési capture-t. Nincs spekulatív kamera- vagy route-gyorsítás; a telefonos okozati A/B továbbra is tulajdonosi feladat.

## Regresszió és kiadás

A source/schema/test gate és a közös journal a build előtt. Vizuális kontroll: [friss hatnézetes kivágások](seams/), [tesztnapló](seams.log); ugyanazon száraz maszk, valódi víz, ismert rés/feltöltött víz negatív kontroll, Kertmozi–Vámpírkastély/Holdstég, tört kamera, több zoom, 2D/Basic/Régi és part/UV. Software pixelteszt nem a pontos telefonos hosszú csík cáfolata.

A [31 archívum/2480 entry paritása](template-parity.json) a v131 payloadját és minden fingerprinten kívüli fejlécadatát megőrzi. Domain/adatbázis/repository/signer/package és a két ref-kapu változatlan. Az egyetlen végső HUMAN main.dart/profile, v132, normál pinned signer; exact SHA teljes CI a build előtt. Draft és egy dispatch, nincs force push/régi SHA rerun/publikálás.

PHYSICAL VALIDATION: PENDING, USER ONLY. Nem állítjuk, hogy a teli pálya sima. Build után kizárólag artifact/package/signer/version/hash és tulajdonosi letöltés ellenőrzése, átadás és STOP.

## Közvetlenül ellenőrzött, azonos kivágások

A képi old/new kontroll a végső app két rendererágát jelenti; az időmérés két ága egyaránt prepared, csak a négysoros fixben tér el.

| Nézet | Régi renderer kontroll | Prepared renderer |
| --- | --- | --- |
| 3D 1,17× Kertmozi–Vámpírkastély | [régi kivágás](seams/3d-z117-old-crop.png) | [új kivágás](seams/3d-z117-new-crop.png) |
| 3D Holdstég, valódi víz | [régi kivágás](seams/3d-dock-old-crop.png) | [új kivágás](seams/3d-dock-new-crop.png) |

![Prepared 1,17×](seams/3d-z117-new-crop.png) ![Prepared Holdstég](seams/3d-dock-new-crop.png)

[Mind90 friss PNG és forráshash-jegyzék](verification.json). A komponens `comparison` listája az azonos cache-passz elutasított jelöltjeinek halmaza; a `source_order_changed` és `same_source_keys` az egyetlen kapcsolódó előd meglévő kulcsátfedéséből származik. A source_count listaelem önmagában nem jelenti, hogy az egyező preview bemenetének darabszáma megváltozott.
