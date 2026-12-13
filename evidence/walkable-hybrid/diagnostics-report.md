# H09 – hibrid mérés: részfeladat-jegyzék

Forrás: `docs/implementation/HAJNAL_OSVENY_HIBRID_36_37_PROMPT.md` §6 és H09; a jóváhagyott `HIBRID_TERV_ES_ATVETEL.md` 3. integrációs feladata. A feladat a meglévő `WalkDiagnostics` és diagnosztikai dialog bővítése; külön logger, számláló- vagy időeloszlásmotor nem készül.

## Architektúrakártya

Egyetlen mérési tulajdonos: a route controlleréhez tartozó `WalkDiagnostics`. A controller a már meglévő számláló-callbacken és az opcionális `contextData` callbacken szolgáltat változtathatatlan pillanatképet; az adapter nem kap widgetfüggést. A dialog csak címkét/Hz-et kér és start/stop/copy intentet ad. A modal route lezárása a UI tulajdona: a mérés csak a kilépési animáció befejezése után indul. A panel újranyitása lezárja a futó ablakot a nyitóanimáció előtt.

Közös újrahasználat: `DiagnosticFrameTimings` és `TimingDistribution`; a meglévő 4096-frame limit, p50/nearest-rank p95, budget, leghosszabb sorozat és veszteségszámláló megmarad. Nincs per-frame stringformázás, fájlírás vagy `notifyListeners`; a jelentés lekérésre készül. A switch/cold előkészítés lezárását a controller rögzíti, bounded32-32 történettel. A többi műveletazonosság a controller valós eseményszámlálóinak deltája, nem a kézi címke.

Tulajdonolt fájlok: `application/walk_diagnostics.dart`, `presentation/walk_diagnostics_dialog.dart`, új `test/walkable_path_hybrid_diagnostics_test.dart`. A feature meglévő architecture suite-ja tiltja az alkalmazási widget/data-importot és a presentation I/O-/domain-workflow-t; a szűk ellenőrzés ezt is futtatja.

| ID | Forrás / kód | Elfogadási feltétel | Bizonyíték | Státusz |
|---|---|---|---|---|
| D09-01 | §6 / diagnostics | Hibrid mód, build SHA; map, viewport, DPR, zoom, kívánt/használt LOD kezdő és záró snapshot | Új unit | DONE |
| D09-02 | §6 / diagnostics | Valódi pan/pinch/movement/camera delta igazolja vagy elutasítja a címkét; nulla és kevert külön jelölve | Új unit | DONE |
| D09-03 | §6 / diagnostics | Megnyitás/váltás/hideg terület külön, pályaazonos bounded történetek | Új unit + végső62állapot nyitás/switch/cold történetei | DONE |
| D09-04 | §6 / diagnostics | UI/raster n/p50/p95/kerettúllépés/sorozat/veszteség megőrzése; nulla minta explicit | Új timings próba sikeres; régi API/kimeneti részletek változatlanok | DONE |
| D09-05 | §6 / dialog | Panel nyitó/záróanimáció a capture-ön kívül, cancel nem indít mérést | Új widget | DONE |
| D09-06 | H09 / határ | Korábbi API kompatibilis, nincs új logger/statisztikai mechanizmus vagy per-frame formázás | Célzott analyze,27végsőwidget/feature-boundary,21legacy/timing és valódi bundle/warm kontroll | DONE |
| D09-07 | Fő végrehajtó pontosítása / eseményazonosság | Húzás+séta csak pozitív `camera_during_movement` és valós kamera/pan/movement delta esetén megfelelő; egymás utáni húzás és séta nem elég | `diagnostics-overlap-red.log` érdemi RED; `diagnostics-widget-green.log` első hét próbája PASS | DONE |
| D09-08 | Utolsó H09 specaudit / tényleges pan-átfedés | Gombzoom séta alatt és húzás csak érkezés után nem elegendő; pozitív `pan_during_movement` kell, negatív reset hibás | `diagnostics-pan-overlap-red.log` RED; `root-domain-resource-diagnostics.log` utolsó8 próbája PASS | DONE |
| D09-09 | SDK batchelt timing-szerződés / közös `DiagnosticFrameTimings` | Opt-in wall-clock kezdőhatár kizárja a későn kézbesített, kezdés előtt buildelő frame-eket; hibás anchor külön bounded számláló; legacy start, raw mezők és 4096/p50/p95 megmarad | `timing-window-red.log` érdemi RED; `timing-window-green.log`21/21 PASS; `timing-window-analyze.log`5 fájl tiszta | DONE |

A D09-09 szűk architektúrakapuja: a timing-batch szűrésének egyetlen tulajdonosa a meglévő közös `DiagnosticFrameTimings`; a Walk csak `DateTime.now().microsecondsSinceEpoch` kezdőhatárt ad. Az opcionális `start({int? notBeforeWallMicroseconds})` nélkül minden legacy hívó változatlan. Az egy frame-hez tartozó raster-wall anchorból és monotonic build→raster időből képzett build-kezdőhatár alapján szűrünk; a két kizárási számláló konstans méretű és telítődő, nincs új logger, drain-engine vagy per-frame formázás. A jelentés megtartja az `engine_unaligned` / `operation: unknown` korlátot, és külön jelzi a stop után még kézbesítetlen tail ismeretlenségét. Ez a kártya és sor a kód módosítása előtt készült; a root konkrétan jóváhagyta az opt-in API-t és a fájlhatárt.

Fizikai p95 és a számlálókat ténylegesen előállító controller/painter integráció e részfeladaton kívül, a fő checklistben követett követelmény. Tesztelési státusz az implementáció utáni záradékban szerepel.

## Megvalósítás és ellenőrzés

API: `WalkDiagnostics(counters, {contextData})`; a meglévő `firstUsableMs`, `openingCounters`, `start`, `stop`, `report`, `delta` megmaradt. Új `recordSwitch(String map, int milliseconds)` / `recordCold(String map, int milliseconds)` és csak olvasható `switches` / `coldAreas` listák, elemenként `.map` és `.milliseconds`. `startContext`/`endContext` a callback másolt snapshotja; a számláló-start is másolat, így a hívó módosítható mapje nem írja át a mérés alapját. A műveletcímkék egyetlen `WalkDiagnostics.operations` forrásból kerülnek a dialogba.

Az első [RED](diagnostics-red.log) az új kontextus-/minősítési API hiányát igazolta. Az első [GREEN](diagnostics-green.log) 5/5 próbával zárult. Ezt követően külön [érdemi RED](diagnostics-freeze-red.log) reprodukálta, hogy lezárt tiszta sétát egy későbbi váltás utólag kevertnek minősített; az ablak végi switch-számláló pillanatképe javítja. A végső [6/6 teszt és célzott analyze](diagnostics-final.log) sikeres, a három tulajdonolt Dart-fájlon nincs elemzési jelzés. Mindez Ubuntu/proot alatt történt, `--no-pub` kapcsolóval; más Flutter-futtatással nem párhuzamosan.

A hat próba: kezdő/záró map- és LOD-kontextus + cache-gauge; eseményalapú tiszta/kevert/rossz/üres művelet; térképváltás és 32-es load-history korlát, hibás idő elutasítása; lezárt ablak változatlansága és többszörös váltás; 4096 engine-frame + egy eldobott, eredeti p50/p95/budget/sorozat; a dialog reverse transition alatti nem futó capture, utána indulás és nyitás előtti stop/cancel.

A minősítés az ablakban jelen lévő eseményfajtákat igazolja. A húzás+séta egyidejűségét a tényleges controller/page interakciós kontroll igazolja, nem a számlálók időrend nélküli összege. Az engine minták a jelentésben kifejezetten művelethez nem párosítottak. N=0 esetén külön „nincs frame-minta; teljesítmény nem igazolt” szerepel. Sem a nulla új UI-build, sem a szoftveres teszt nem telefonos teljesítményeredmény.

A további controller-telemetria `camera_during_movement` számlálót ad: csak tényleges kameratranszformáció és ténylegesen haladható séta együtt növeli. Az új regresszió külön megköveteli ennek pozitív deltáját, és visszaállítását is hibásnak minősíti. A korábbi 6/6 eredmény ezt a későbbi pontosítást még nem igazolja; a külön RED/GREEN ciklus eredménye lent következik.

A [későbbi RED](diagnostics-overlap-red.log) bizonyította, hogy az egymás után végzett húzás és séta tévesen „megfelelő” lett. A minimális javítás után a [közös célzott futás](diagnostics-widget-green.log) mind a hét diagnosztikai próbája PASS: pozitív overlap és valós camera/pan/movement kell az egyidejű kontrollhoz, a negatív overlap-delta visszaállításnak számít. A controller által adott minden új minőség-idő, cache-reservation/budget és frame-confirmation mező változtatás nélkül megjelenik a teljes counter- és context-snapshotban.

A teljes feature boundary/resource és a valódi controller/painter-számlálók integrációs ellenőrzését a fő feladat zárja le. Nem futott teljes suite, build, fizikai mérés vagy commit ebben a részfeladatban; az online HUMAN átadás a fő végrehajtóé.

A végső [közös célzott kör](diagnostics-widget-verified.log) **28/28 PASS** (7 diagnosztikai +21 widget), a [végső célzott analyze](diagnostics-widget-analyze-final.log) pedig mind az öt tulajdonolt Dart-fájlon tiszta. A két, első analyze által jelzett tesztstílus-probléma javítása egy fölösleges import eltávolítása és egy if-blokk kapcsos zárójele volt; viselkedési módosítás nélkül. A későbbi `decoration_paint`/`overlay_paint` mezőket és a három rasztersík `static_paint` összegét a jelentés teljes counter-snapshotja automatikusan átveszi; a producer és a hozzájuk tartozó kis warm-regresszió a runtime tulajdonosának további kapuja.

A fő végrehajtó utolsó H09 specauditja konkrét további false positive-ot azonosított: gombzoom a séta alatt és külön húzás érkezés után pozitív camera-overlapot és összes pan-deltát is adhat. A [nyolcadik próba RED-je](diagnostics-pan-overlap-red.log) ezt reprodukálta („megfelelő” az elvárt hibás helyett). A classifier azóta a `pan_during_movement` pozitív deltáját is megköveteli a kamera/pan/movement és camera-overlap mellett, és a pan-overlap negatív resetjét is elutasítja. A runtime producer csak `moved && !pinch && pan && canAdvance` esetén növeli ezt; a camera-overlap külön megmaradt. A nyolcadik próba a hamis kombinációt, a tényleges pan-átfedés pozitív esetét és a resetet is ellenőrzi; a korábbi pozitív fixture-ek új mezője is elkészült. A fő végrehajtó kifejezett utasítására e RED és a minimális classifier-javítás után átadtuk az SDK slotot, és a végső8-as GREEN az ő következő célzott köréhez tartozik, új widget/fullkör nélkül. A D09-08 sor addig PARTIAL; nincs erre még GREEN-állítás.

A hat festőszámlálóval a runtime tulajdonos [`runtime-static-counters-green.log`](runtime-static-counters-green.log)1/1 PASS-t igazolt: a három rasztersík, a base-road és az interaktív overlay sétánál0, actor1; a háromsíkos staticösszeg helyes. Ezek új mezőit a diagnosztikai jelentés változtatás nélkül tartalmazza. A három érintett boundary recheck24/24 és a runtime-owned11 fájl analyze tiszta; a feature teljes képi/telefonos és CI-kapuja a fő checklistben marad követett.


A fő végrehajtó lezáró célzott köre: [`root-domain-resource-diagnostics.log`](root-domain-resource-diagnostics.log) **48/48 PASS**, ebből mind a8 végleges diagnosztikai próba PASS. Ez zárja a D09-08 korábban nyitott GREEN-jét; ugyanaz a teljes widgetkör nem ismétlődött. A valódi assetes pan-overlap producer kontrollja a bundle-tesztben külön kötelező.

A később igazolt timing-batch rést a D09-09 zárja: [részletes szűk jelentés](timing-window-report.md), [érdemi RED](timing-window-red.log), majd [21/21 PASS](timing-window-green.log) (új4 + legacy1 + diagnosztikai8 + resource8). Az [öt érintett fájl analyze-ja](timing-window-analyze.log) tiszta, 30.5 s; `git diff --check` tiszta. Az opt-in közös kezdőszűrés mellett a legacy hívók, raw engine-mezők, 4096-frame limit és összes p50/p95 assert megmaradt. A jelentés a wall-clock korlátot és a stop utáni kézbesítetlen tail ismeretlenségét is közli. Nem volt új widget/fullkör, build vagy commit.


Végső integráció: `final-app-capture.log`1/1PASS,62valósállapot; a nyers capture-report megőrzi az első usable,15switch és27cold-area adatot, a counters/context minden mezőjével. `final-actual-integration.log`12bundle/warm próbája mindkétmap valódi pan/pinch/walk/overlap producerét igazolja. A végső27widget/featureboundary és a korábbi21timing/legacy kapu sikeres. D09-03 és D09-06 így DONE; a teljes kötelező alkalmazáskapu a H10 exact-SHA online kiadásé, a fizikai p95 továbbra is tulajdonosi feladat.
