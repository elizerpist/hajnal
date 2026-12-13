# Ösvény hibrid 36/37 – végrehajtási terv és átvétel

Forrás: `HAJNAL_OSVENY_HIBRID_36_37_PROMPT.md`, design commit `1ad5935524adff5b594bb306c12d1bb00065d8c4`. Appalap és mindkét távoli appref: `b4a103e3b7dfd30413f4c417ad0b758736d2bf0c` (HUMAN v137). Feature: `feat/hajnal-osveny-hibrid-36-37`. A 37-es blob ellenőrizve: `f838721950722aa7b0bc9d5983ec4ff6245e8c79`. Csak a prompt, 37-es SVG és 38-as PNG került át a designágról. Meglévő nem követett munkát megőrizzük.

## Architektúrakártya

A jóváhagyott, részletes prompt a végrehajtandó terv és látvány. A közös logikai gráf, útiterv és aktív idő egyetlen tulajdonosa WalkNetwork/WalkSession; az egyetlen írási út WalkController. A vetület külön, változtathatatlan WalkProjection: azonos szegmensazonosítóból és irányított ívhosszhányadból ad képi talppontot. A váltás nem keres új utat és nem hoz létre sessiont. A kiválasztott térkép és aszinkron jelenetrevizió a controller tulajdona; a kamera egyetlen InteractiveViewer/TransformationController a page-en, térképenként eltárolt értékkel. A háttér és váltás külön óra-szünetok.

UI → WalkController → WalkSession/közös gráf; controller → WalkAssets → BundleWalkAssets. Minden előkészítés a controller/adapter feladata, a festő csak kész, változtathatatlan rajzadatot kap. A közös RasterAssetCache, RasterImage és prepareSerially bővül prioritásos/coalesced, bájtban korlátos előkészítésre és védett aktív képekre; nem készül második cache. Egy közös, verziózott katalógus: gráf, panda, két térképleíró, vetület, vektorút, réteg/LOD/csempe manifest. Egy közös többfelbontású csempeíró, két forrásadapter. Statikus képrétegek és előkészített/térben szűrt vektorút, elérhetőség, panda és HUD külön frissül.

Megmarad: WalkTapSequence; InteractiveViewer; közös FrameTiming/timing_distribution; HajnalStyle/WaterVisual. Régi építős játék/16×16/v19/mentés változatlan. Nincs új tartós állapot vagy hálózat. A normál képkocka nem dolgoz fel SVG-t és nem rajzol monolitikus térképet; a kis vektorút-chunkok a térkép első előkészítésekor egyszer fordulnak rajzparancsokká. Panda közös 512×512 veszteségmentes sprite, világméret 24,64, talppont (12,32;21,56).

A hibrid render-előkészítés négy pontos alkalmazási szerződése (`walk_view_data`, `walk_catalog`, `walk_camera_view`, `walk_tiles`) kizárólag `dart:ui` Rect, illetve a view-data tulajdonos Path/Offset értékeit használhatja. Ez képi előkészítés és változatlan renderadat, nem domain- vagy UI-workflow. A domain platformfüggetlen marad, storage/widget/adapter függőség továbbra is tiltott. A globális dependency-manifest pontos fájlokra enged, a feature boundary az egyetlen import teljes `show` listáját ellenőrzi, további UI-szimbólum sem fér át. E kivétel megszűnik, ha a képi geometria platformsemleges értékszerződést kap. A Page csak a kamera értékszerződését és a külön stateless HUD-ot használja; nem kap új állapottulajdonost.

## Végrehajtás és tulajdon

0. Teljes napló/spec/referenciák és valós kód áttekintése, forráskockázatok; boundary tesztek az implementáció előtt.
1. Offline export (külön tulajdon: `scripts/walk_hybrid*`, exporttesztek és generált assetek): 36 változatlan numerikus vetülete, 37 nyitott Bézier-szakaszai, közös topológia, rétegsorrend, 1/2/4/8/16 LOD, thumbnail/panda, negatív és determinisztikus tesztek. Először adat/geometria, aztán teljes csempegenerálás.
2. Domain szétválasztás (külön tulajdon: `domain/`, modell/vetületi tesztek): közös gráf és időbeli fázis, külön geometria; meglévő BFS/ár/holtverseny regressziók. Ez az exporttól független a rögzített JSON-szerződés mentén.
3. Fő végrehajtó: közös cache/boundary, catalog/assetport/controller, atomic switch, kamera/painter, HUD/menu és diagnosztika. A domain/export szerződést integrálja, nem párhuzamosan írja ugyanazokat a fájlokat.
4. Összevont célzott ellenőrzés, valós assetes appképek és minőségi kontrollok; független review és journal/checklist lezárás. Hibánál gyökérok alapján javítás, nem vak ismétlés.
5. Commit/push; az engedélyezett exact-SHA HUMAN workflow egyszeri teljes ellenőrzése és aláírása. Egy APK, előzőnél magasabb verziókód; tényleges letöltött bájtok SHA-256/aláíró/csomag/build ellenőrzése. Fizikai teszt a tulajdonosé.

1 és 2 független fájltulajdonnal delegálható; a cache/controller/UI integráció soros. A napló/spec read-only audit külön vizsgálat, nem ír appkódot. A közös JSON adapterek azonos gráfazonosítókat, a 36-os regressziós adatokat és a prompt koordinátarendszereit használják. A végleges interfészneveket a forrásfeltárás után rögzítjük, kódolás előtt.

## Elfogadási checklist

Minden sor forrása a rögzített prompt azonos H-sora és szakaszai; teljes feltétel ott olvasható. A státusz a jelenlegi bizonyítéké, nem ígéret.

| ID | Forrás / kódterület | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| H01 | §1,4 / exporter, adatok | Exact források, 12/17/170/165, 98/100/78; 36 numerikus regresszió; teljes explicit route mapping, irány; hibás adatok elutasítva | Python export+negatív; Dart projection/model | DONE |
| H02 | §3 / domain | 0/1/5/6, elágazás, visszaút, ár/holtverseny, 10/16, minden csúcs azonos | teljes modell és összes csúcs kontroll | DONE |
| H03 | §2 / page, menu | Két név és előnézet, két sor 412-en; 320/150%, a11y/fókusz/back/outside/active tap; régi belépés változatlan | widget/semantics, valódi képek | DONE |
| H04 | §3 / controller, óra | 6→5. határ→váltás→1 marad; híd12 fél lépés; 16 visszafelé; egyszeri ár, pontos fázis | modell/controller/widget | DONE |
| H05 | §3,5 / életciklus | A→B→A, same/error/retry, háttér és switch külön, pop/late, atomic kép és egyszeri dispose | késleltetett asset/cache lifecycle tesztek | DONE |
| H06 | §4 / kamera, hit, rétegek | Zoom/pan hit, slop/pinch, +1; egy panda; Kilátó előtte/utána, híd12, viadukt15, kastély, obszervatórium | gesztus+appképek mindkét pályán | DONE |
| H07 | §5 / export, cache, bundle | Determinisztikus 5 LOD, alpha/seams; offline bundle teljesség; per-map/LOD méret; bájtkorlát/peak/dispose; az APK méretzáradéka H10 része | export/audit/cache/valós bundle | DONE |
| H08 | §4,5 / minőség | Direkt forrás vs app azonos kamera; overview/törtzoom/LOD közben+határ/4× DPR3,4; út/erdő/ablak/gyűrű/csempe | tényleges render összevetés és képsor | DONE |
| H09 | §5,6 / diagnosztika | Nyitás/váltás/hideg/meleg külön, tényleges művelet/kamera/mozgás, decode/miss/queue/stale/memory/quality; v137 összevetés korrekt | célzott számláló/frame kontroll és telefonos mérőút | DONE |
| H10 | §1–7 / határok, átadás | Boundary+regresszió/analyze, forrásjegyzék/journal/képek/push, egyszeri exact CI és verified HUMAN | konszolidált jegyzék+Actions+APK receipt | PARTIAL |
| PHYSICAL | Tulajdonosi átadás | Fizikai profile eredmény külön, nincs szoftveres eredményből telefonos sikerállítás | tulajdonosi mérés átadás után | NOT DONE |

H10 kiadási része a build előtti snapshotban PARTIAL lehet; a végső APK melletti ellenőrzési jegyzék zárja le. PHYSICAL a tulajdonos által vállalt későbbi mérés, nem az implementáció helyettesítése.

## Konszolidált célzott kapu – export előtti állapot

- `root-domain-resource-diagnostics.log`: **48/48 PASS**: modell22, valós kétvetületes regresszió9, erőforrás8, régi/új belépő1, diagnosztika8. A 98/100/78 költségek, mind a165 csúcs összes elérhetősége, híd12 félfázis és visszafelé16 szerepel.
- `runtime-architecture-verified.log`: cache8+runtime13+hybrid10 = **31/31 PASS**; architektúra69PASS/2 pontos manifest-eltérés, a deklarációjuk és a szűk show-list védelem után `runtime-boundary-recheck.log` **24/24 PASS**. A változatlan architecture fájloknak nincs ismételt helyi köre.
- `diagnostics-widget-verified.log`: korábbi7 diagnosztika+21widget **28/28 PASS**; a későbbi nyolcadik pan-overlap diagnosztika a fenti48-as körben zöld. `runtime-static-counters-green.log`: külön meleg séta **1/1 PASS**, actor1/öt nem-actor sík0 és drága munka0.
- Ez az export előtti checkpoint. A későbbi teljes offline kapu és a valódi assetes integráció eredménye az alábbi záradékban szerepel. A teljes alkalmazásteszt kizárólag a végső exact-SHA online HUMAN kapuban fut.


H09 további, forrással igazolt kapu: az engine késve/batchben kézbesített timingjait a közös `DiagnosticFrameTimings` opcionális wall-time kezdőhatára szűri. A Walk opt-in, a legacy hívók és a nyers engine mezők változatlanok. A becsült buildkezdés az adott frame raster-wall horgonyából és monotonic intervallumából származik; kizárt és hibás anchor külön korlátos számláló. Az óraugrás és a stop utáni, még kézbesítetlen tail ismeretlensége a jelentésben marad, nem állítunk pontos fizikai input–frame illesztést. A `timing-window-report.md` szűk kártyája kód előtt készült; `timing-window-green.log` **21/21 PASS** (új4, legacy1, diag8, resource8), `timing-window-analyze.log` öt fájlon tiszta. Teljes/widgetkör emiatt nem ismétlődött.

A több szintet ugró zoom/DPR-váltás helyi hiszterézisét a `runtime-lod-jump-red.log` várt8/kapott16 hibája igazolta; javítás után `runtime-lod-jump-green.log` **14/14 PASS**, célzott analyze tiszta. Az eredeti13 runtime-regresszió is e kör része.

## Teljes offline csomag – 2026-12-13 helyi integráció

A korábbi metaadat-javítás authored exactmérettel helyreállította az utolsó sor külső fedési határát. A [metaadat-receipt](../../../evidence/walkable-hybrid/metadata-repair-receipt.json) mind a 9072 pixelrecord, 474 natív bandhívás és 5692 nemkatalógus fájl változatlanságát igazolja; 351 utolsósor-record pontosult. Az eredeti producer és a normalizált `86bd7b7f6d9f396a` revision immutable snapshot maradt.

A későbbi forrásképi kontroll valódi lámpafény-rétegsorrendhibát fogott meg. A [sikeres célzott online javítóexport](https://github.com/elizerpist/hajnal/actions/runs/49045599707) az eredetivel azonos natív renderverzióval dolgozott; a szigorú verify-only és pixel-scope ellenőrzés után került a delta a runtime-készletbe. A teljes származtatási lánc, az eredeti csempék és az összehasonlítások az [exportjelentésben](../../../evidence/walkable-hybrid/export-report.md) szerepelnek. Nincs tolerancialazítás vagy provenance-kivétel.

**Végső offline kapu:** `final-python-tests.log`, **26/26 PASS**, 85,175 s. Mind az 5692 runtime-fájl, 30 réteg/LOD, 8598 vízszintes és 8721 függőleges RGBA-varrat vizsgált; mind a 7 aktuális inputhash és mindkét immutable származtatási lépés ellenőrzött. Revision `2a1c66925abd2bfe`, teljes runtime 172 524 948 bájt. A 18 eredeti forráskép és 9 offline összevetés a javított korlát–lámpa–állomás kontrollt is lefedi; a három javított nézetben alfaeltérés 0, 16-nál nagyobb RGB-eltérésű pixel 0.

A korábbi `actual-bundle-tests.log` **10/10 PASS** normál Flutter assetbuilddel, majd `actual-warm-tests.log` **2/2 PASS** a változatlan akkori bundle-cache hitelesített újrafelhasználásával. Minden runtimebájt, mind a 48 ténylegesen fordított és rajzolt vektorút-chunk, a natív 160/512 előnézet/panda és a tiltott függőségek vizsgáltak. A végleges pixeljavítás után a teljes valódi assetes integráció és appképsor friss, normál assetbuilddel készül; eredménye az alábbi végső záradékban következik.

## Végső appkapu és átadásra kész forrás

`final-actual-integration.log`:12/12 valós bundle/warm próba PASS normál assetbuilddel. Minden runtimebájt,48valóban fordított/rajzolt út, preview/panda és tiltott függőség ellenőrzött; négy meleg művelet mindkét mapen nulla új előkészítés/dekód/miss/page-build/overlay, fix sétában öt nem-actor sík0, actor+1, tényleges egyidejű pan+séta+2.

A képi source-kapu az első strukturálisan zöld capture után tényleges subunit viewport-hibát fogott meg. A két Page-mátrixépítés XYZ-skálája azonos lett, az InteractiveViewer standard szerződése szerint. `camera-scale-red.log` érdemi Z=1/várt0,769230... RED, majd `camera-scale-green.log` **27/27 PASS**, benne mind22végleges widget+5feature-boundary; háromfájlos analyze tiszta. Az aktuális kamera és a controller inverz látható téglalapja a min-fitig és 1× alatti pinch/váltás után is egyezik. Nincs új állapottulajdonos vagy függőség.

`final-app-capture.log`:**1/1 PASS**,62valódi állapot,2:34, változatlan és korábban bájtteljesen igazolt asset-cache, frissen fordított Dart. `app-source-comparison.log` és `app-captures/source-comparison.json`:**16kész natív+6külön hideg+18camera+4UI**; pontos matrix/DPR/HUD/crop egyezés, nincs fit/resize/pixelmask. A [vizuális jegyzék](../../../evidence/walkable-hybrid/visual-review.md) minden állapotot és a megnyitott eredeti/reference képeket rögzíti. A részletes, nem pixelazonosságot állító metrikák a [fő jegyzékben](../../../evidence/walkable-hybrid/README.md).

A12hideg alulmintavételezett frame,3-as leghosszabb sorozat,87 725 333µs összes és7 614 566µs leghosszabb harness wall-time nyílt minőségi kockázat;0hiányos frame/0µs. A PNG/I/O-s idő nem telefonos teljesítménymérés. A meleg műveletek deltája0. A tényleges cache-csúcs156 376 320B, a legnagyobb keret157 178 176B; négy switch/pressure végpontja pályánként pontosan visszatér, sor/foglalás0. Nem teljes process/GPU/PSS mérés.

H01–H09 az implementáció és a célzott szoftveres ellenőrzés állapota. A H07 APK-méret/növekmény mérése, a teljes exact-SHA CI és a tényleges letöltött signed APK azonossága **H10 kiadási záradék**, amely a build előtt még PARTIAL, majd az APK melletti verified receiptben zárul. Nem helyettesítünk befejezetlen implementációt builddel. A fizikai átvétel a tulajdonos kifejezett utólagos feladata. A teljes alkalmazástesztet nem dupláztuk helyben.
