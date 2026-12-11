# Task A – kártyaelhelyezés

Alap: `89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8`. Követelmény és jóváhagyott architektúra: [feladatszerződés](task-a-brief.md), [teljes elfogadási jegyzék](../osveny-hotpaths-holdsteg-acceptance.md), Flutter-specifikáció §§5,14,16, részletes specifikáció §§2,9, közvetlenül megnyitott `docs/references/source-of-truth/haladas_naptar_stat.png`. Nem készült új grafikai terv vagy HTML-komponens.

## Tulajdonos és jelenlegi megvalósítás

A `StationCardLayoutCache` / `_placeStationCards` marad az egyetlen elhelyezési tulajdonos. A cache a geometria szerinti megőrzést végzi, a kártyarenderer csak kapott téglalapot rajzol. A véglegesítésre váró allocation-only változat a régi lineáris `Rect.overlaps` mechanizmust használja, index és indexwrapper nélkül. A jelöltpróba kizárólag hit-téglalapokat készít. A visual és `StationCardPlacement` csak sikeres választásnál jön létre; a cache megtartási próbája is előbb csak az eltolt hit-geometriát validálja. A `Rect.fromCenter` eredeti center/width/height képlete maradt, nem helyettesíti `deflate` vagy kerekítés.

A mért munkaszámláló egyetlen hívásra él, csak méréskor kerül a már meglévő `card_layout` eseménybe. A lineáris ütközéshelper mérés nélkül az eredeti `rectangles.any(hit.overlaps)` hívást használja. Nincs új logger, menü, háttérmunka vagy tartós állapot. Az összes hívó ellenőrizve: a `WaterBoardView` cache-útja és a meglévő r02/r03/v4/v5/v6 tesztek. Minden hívó opcionális paraméterrel marad kompatibilis. Rajz, asset, aktív/zárolt szemantika, gesture, mentési adat és függőség nem változik.

A candidate heap/row fallback-rész és a `StationCardArt` teljes rajzolója közvetlenül byte-azonos a bázishoz. A fájl most körülbelül 510 sor: a már meglévő kártyageometria és az azt rajzoló egyetlen komponens összefüggő egysége; nincs benne domain-, persistence-, életciklus- vagy I/O-koordináció. Nem készült általános renderrefaktor.

## Helyességi és mérési alap

A `card_layout_cases.dart` 40 determinisztikus közvetlen esetének független oracle-ja előre felépíti és távolság/sor/oszlop szerint rendezi a teljes fallback-rácsot. Nem hívja a produkciós heap-iterátort vagy cache-t. Az alap lefuttatásakor egyszer fagyasztott JSON emellett 20 egymást követő régi cache-kimenetet tárol: aktív/asset/label változás, geometriában cache-hit, kameraeltolás, új akadály, kártya ki/be, új média, viewport és radius változás. A rögzítő nem ír felül meglévő fixture-t. A teszt mind a 60 kimenet pontos sorrendjét és visual/hit koordinátáit ellenőrzi. A nem véges, invertált, nested és pontosan érintkező akadályokra is van eager-paritás; a korábban útra engedett csoport kameraeltolás utáni megtartására külön cache-regresszió készült.

A trial-placement számláló a cache megtartási próbáit is méri; a visual/hit számláló a fallback-placer próbáit méri. A cache kimeneti spec-frissítő burkolatai nem próba-placementek. A `fallbackCandidates` ténylegesen bejárt fallback középpontok száma, és a régi globális `BoardMetrics.enabled` állapotától függetlenül rendelkezésre áll méréskor.

A változtatás előtti 60 esetben: 138 761 layoutpróba, 65 344 fallback középpont, 373 374 próba-placement, 618 512 akadály- és 1 301 171 út-`Rect.overlaps`, 139 458 inside-próba, 10 cache-hit. A több mint 1,9 millió lineáris vizsgálat indokolta az indexpróbát. A regresszió a változatlan kódon igazoltan piros: az elvárt 5 nyertes helyett 12 366 próba-placement ([piros napló](card-red.log)).

Az alkalmazáskontroll: 8/50 út × Régi/Alkony × kártyák ki/be × n=10 azonos pan/zoom út, összesen 160 minta/fázis. Minden kombinációban 20 művelethez 30 `card_layout` esemény tartozik, mert a zoomhoz egy további cache-hit build is érkezik; az eseményeket műveletenként összegezzük, nem 30 független időmintának nevezzük. A `scripted_pump_us` egy szoftveres teszt léptetésének ideje, nem telefonos input→kijelző vagy párosított UI/raster.

## Elvetett indexpróba

A meglévő `forest_terrain.dart::_VisiblePieceCache` rendezett rajzelemek többcellás világcellákhoz tartozását, tartós hozzáadást/törlést és lefedettséget cache-el. Ez nem vetített képernyőtéglalapok pontos ütközéskeresése. Ezért a próba egy külön művelethez kötött balél/prefix-max-jobbél téglalapindex volt a kártyaownerben, végső `Rect.overlaps` döntéssel; nem másolta a világindex állapotgépét.

Az index ugyanazt a 138 761 próbálkozást, 65 344 fallback középpontot, 139 458 inside-próbát és 10 cache-hitet adta. A trial-placement 373 374→248, a fallback visual téglalap 373 341→218, a végső pontos ütközésvizsgálat 1 919 683→124 777 lett, további 392 198 broadphase intervallumjelölttel. Az összes koordináta egyezett; az indexjelölt célzott unit/boundary futása 11/11 sikeres volt ([napló](card-index-rejected.log)).

A külön processzű debug JIT kontroll, esetenként 3 warmup + n=10, regressziót mutatott. Medián / p95, ms:

| Eset | Előtte | Indexes jelölt |
| --- | --- | --- |
| case-5 | 2,592 / 12,464 | 4,187 / 7,671 |
| case-17 | 6,668 / 17,225 | 16,462 / 40,048 |
| case-29 | 5,935 / 20,443 | 8,642 / 21,643 |

Ezért korrekt ugyanazon processzű kontroll is készült: `card_layout_interleaved_test.dart`, a `89bb545` git-forrásból fagyasztott régi lazy heap és placer test-only snapshotjával (csak a függvénynév exportált; renderer/cache nélkül). Mindkét változatnak 20 warmup, majd felváltva 10/10 azonos inputú minta; páronként az első változat szerepe vált. A full-grid eager oracle kizárólag helyességi referencia, nem régi teljesítménybaseline. Az interleaved indexkontroll medián / p95, ms:

| Eset | Eredeti lazy | Indexes jelölt |
| --- | --- | --- |
| case-5 | 5,310 / 18,238 | 2,314 / 8,574 |
| case-17 | 13,010 / 17,745 | 6,488 / 11,384 |
| case-29 | 12,258 / 16,846 | 8,764 / 22,864 |

Az interleaved kontroll a nehéz közvetlen esetekben nyereséget mutatott, az appkontroll többnyire regresszált. Kártyás app `card_layout` medián / p95, µs; n=10/sor/fázis:

| Utak / téma / művelet | Előtte | Indexes jelölt |
| --- | --- | --- |
| 8 / Régi / pan | 406,5 / 27690 | 671,5 / 7711 |
| 8 / Régi / zoom | 2826,5 / 28886 | 5875 / 15123 |
| 8 / Alkony / pan | 270 / 52911 | 411,5 / 46717 |
| 8 / Alkony / zoom | 861 / 7366 | 1466,5 / 4641 |
| 50 / Régi / pan | 568,5 / 4209 | 516,5 / 2850 |
| 50 / Régi / zoom | 1025 / 2354 | 1457,5 / 6933 |
| 50 / Alkony / pan | 344,5 / 1238 | 475,5 / 2779 |
| 50 / Alkony / zoom | 974,5 / 2467 | 1123 / 9297 |

Az appkimenet pontos: mindkét témában azonos kártyaszám, cache/fallback/próbaszám és inside; minden kártyás kombinációban 10 108→90 trial-placement. A két reprezentatív 50 utas PNG byte-azonos, és mindkét fázis képe közvetlenül meg lett nyitva. Régi SHA-256: `1d77dae043d4a4e32c4ec4da9fe96620c57c95d46c63f23753090101240a77bf`; Alkony: `72a2101d6b648b001db3b5758f80655f41abc5de3c2ef0eddaeb303352374344`.

A kevesebb végső `Rect.overlaps` nem bizonyít domináns CPU-költséget: az index bináris/prefix- és mezőolvasási munkája a kisebb, megtartott csoportos apphelyzetekben többlet lehet. Az appbizonyíték alapján az index **ELVETVE és teljesen eltávolítva**, wrapperként sem maradt. Az indexspecifikus költségassert az elvetett kísérlethez tartozott, ezért el lett távolítva; az allocation-assert és minden exact paritás megmaradt. Nyers adatok és PNG-k külön `index-rejected` címkén maradtak, nem lettek felülírva: `card-layout-index-rejected.json`, `card-camera-index-rejected.json`, `card-interleaved-index-rejected.json`, `card-index-rejected-*.png`. A külön processzes regresszió nincs elhallgatva a kedvezőbb interleaved eredmény mögé.

## Allocation-only utána kontroll

Friss proot futás: `ab-after-focused.log` **11/11 sikeres**, benne a 60 független/fagyasztott kimenet pontos paritása, valamint az interleaved kontroll. A 160 mintás `card-camera-allocation.log` apphám sikeres. A két reprezentatív 50 utas PNG bájtra egyezik az alappal, az új Alkony-kép közvetlenül megnyitva. A 20 kártyás pan/zoom művelet próba-placementje kombinációnként **10108→90**; a jelölt-, fallback- és cache-szemantika változatlan.

Kártyás app `card_layout` medián / p95, µs; **n=10/sor/fázis**:

| Utak / téma / művelet | Előtte | Allocation-only |
| --- | --- | --- |
| 8 / Régi / pan | 406,5 / 27690 | 466 / 15843 |
| 8 / Régi / zoom | 2826,5 / 28886 | 1851 / 20716 |
| 8 / Alkony / pan | 270 / 52911 | 263,5 / 2574 |
| 8 / Alkony / zoom | 861 / 7366 | 1192,5 / 3690 |
| 50 / Régi / pan | 568,5 / 4209 | 548 / 2300 |
| 50 / Régi / zoom | 1025 / 2354 | 1405,5 / 17235 |
| 50 / Alkony / pan | 344,5 / 1238 | 409 / 888 |
| 50 / Alkony / zoom | 974,5 / 2467 | 1154 / 5822 |

Az egyprocesszű nehéz közvetlen kontroll medián/p95 µs: case-5 régi 7255,5/19831 → új 3114/5842; case-17 23804,5/32206 → 21901,5/35370; case-29 14420,5/23903 → 15535,5/20660. 20 warmup/változat/eset és 10 váltott pár/eset. A 160 appminta kártyák ki/be, Régi/Alkony, 8/50 út kontrollját és minden n/medián/p95 értékét a `summary.json` tárolja.

**Döntés:** az előírt hit-only próbák és a bizonyított allokációcsökkentés megmarad; az időmérés vegyes. Általános kamera- vagy telefonos gyorsulást ebből nem állítunk. A spatial index elvetve marad. A számlálók mért csökkenése nem helyettesíti a telefonos input→kijelző próbát, és az app-frame várakozás oka továbbra sem igazolt.

## Képkockavárás és külön szintetikus timeline

A `card_layout_timeline_test.dart` standard könyvtáras VM-service WebSocket JSON-RPC wrapper az apphámot újrahasználja. A `CARD_LAYOUT_PHASE=timeline` külön futás nem az előtte/utána teljesítményminta része. `getVMTimelineFlags`, `setVMTimelineFlags`, `getVMTimelineMicros` és az utolsó legfeljebb 20 mp `getVMTimeline` nyers exportja; nincs új pub függőség vagy production logger. Test-only input, következő transient scheduler callback, draw utáni render-view layout/paint státusz és post-frame callback jelölők készülnek. Minden szintetikus scheduler-sorszám explicit módon nem engine-frame ID. Az engine UI/raster callback mintái külön, párosítatlan listában maradnak; eltérő app/engine órákból nincs kivont vagy okozatilag párosított idő.

Ha a VM API ezen az eszközön nem érhető el, a wrapper pontos szakaszt és hibaüzenetet ír a `card-timeline.json` artifactba, nem fabrikál frame-mintát. Az első, VM-szolgáltatás nélküli futás a `Service.controlWebServer` szakaszon nem adott endpointot (protocol4.20); ez a `card-timeline-service-disabled.json` fájlban maradt. A telepített Flutter SDK test.dart útmutatása szerinti **--enable-vmservice** kapcsolóval a külön futás sikeres: **20 mp-os nyers VM timeline, 12675 esemény**, 585 szintetikus scheduler callback a teljes futásban; a megtartott ablakban 57 input/következő-callback pár és 212 render/post-frame státuszjelölő. Külön **7 UI/raster minta**, engine frame-azonosító és műveleti párosítás nélkül. Nyers trace: `card-timeline.json`; aggregátum: `timeline-summary.json`. A szintetikus input→következő callback és az engine UI/raster idői külön rétegek; nincs telefonos vsync-/GPU-/frame-várás-ok állítás. A kártyaelemzés önmagában nem magyarázza meg az app-frame várakozását. Telefonos megjelenítés és késés: **PENDING, USER ONLY**.
