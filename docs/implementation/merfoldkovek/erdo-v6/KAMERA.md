# Erdő V6 · kamera és válaszidő

A kiindulási kód a `23f7636b0619669f0a97cc3c696066531deafe58` commit. A felhasználó kevés lerakott lapkánál is látja a nyíl színváltásának és a kamera elmozdulásának késését. A forrásból az alábbi munkamennyiség igazolható. A telefonon elveszett képkockák pontos eloszlásához az első lépés a mérés.

## Az input útja a jelenlegi alkalmazásban

| Hely a `lib/features/milestones/` könyvtáron belül | Mi fut egy léptetés körül? | V6 változtatás |
|---|---|---|
| `presentation/water_page.dart`, `_FullCamera`, `_CameraRow` és `application/water_controller.dart`, `move` | Az `IconButton.onPressed` szinkron módosítja az origót és `notifyListeners()`-t hív. A mozgás maga nem ír SQLite-ba. A lap szintű figyelő a kamera miatt a felület nagy részét újraépíti. | A gomb saját lenyomott állapota és a kamera frissítése külön értesítést kapjon. Az archiváló, készlet- és állomásgombok a saját adataikat figyeljék. |
| `presentation/board_frame.dart`, `BoardFrame.capture`, `_captureVisibleWorldPath` | Minden frame-ben 14×14 cellára történik poligonvágás és Path-létrehozás. A minimap első használatkor ismét kivágja a látható cellákat és egymás után uniót képez. Ez az üres pályát is terheli. | A teljes konvex 14×14-es világtéglalapot egyszer vágd a kamera homogén látógúlájára a meglévő `clippedWorldPolygon(worldBounds)` segítségével. Ebből készülhet a minimap körvonala és a bejárandó cellák felső korlátja. Csak az élcelláknál vagy tényleges hitnél kell részletes vágás. |
| `presentation/station_card.dart`, `placeStationCards` | 412×892-nél a 24 dp-es perem és 12 dp-es rács 31×71 = 2201 pontot ad. Egy kártyához mindet létrehozza és rendezi akkor is, ha az első közeli pozíció elég. | Minden prioritási fokozatban először a nyolc közeli pontot értékeld. Csak ha szükség van rá, járd a távolabbi pontokat távolság szerinti sorrendben. Őrizd a korábbi elsőbbséget az útkerülés, a 48/32 dp-es érintési terület és a többi kártya közt. Azonos távolságnál dokumentált rácssorrendet használj. |
| `presentation/water_board_view.dart`, `artworkIntersects`, cella-szemantika, `_ShorePainter` és `presentation/forest_geometry.dart` | A láthatósági segédfüggvény állandó igazat ad a mozira, a szemantikai réteg cellánként újra keresi az elemeket, a partfestő minden új delegate-nél újrafest. A meglévő geometriai gyorsítótár kulcsképzése rendezett listákat is épít. | Térképadat-változáskor készülő foglaltsági index és világgeometria. A magas sprite-ok valódi kiterjedésével számolj a szűrésnél. Festési azonosság a tényleges bemenet alapján. A visszatérő gombjelzés ne érvénytelenítse az egész tájat. |

### Mit birtokoljon a kamera?

Egy játékszabály-réteg számolja a világot, az utakat, a stabil variánsokat és az elérhető kapukat. A már meglévő állapotot és a `ForestGeometryCache`-t használd tovább. A kamera hordozza a világfókuszt, a nézetet, a tényleges viewportot, a nagyítási fokot és a HUD takarásait. A lokális kameraállapot váltása nem módosítja a játék revisionjét, készletét vagy mentését. A pályanyitáskor dekódolt SVG-k és ikonok kameraérintéskor újrafelhasználhatók. A csatolt négyzetes kártyáknak külön thumbnailjük van. A három 1080×2412-es fotót a galéria kérje be.

A painter, a plusz/deploy mező, a kártyák, a szemantikai téglalapok, a minimap és a pointer-hit ugyanannak az aktuális kamerapillanatnak az értékeit olvassa. A renderelők kaphatnak kisebb, szelektíven megfigyelt részállapotokat. Két külön kamera vagy látható üres köztes frame veszélyeztetné az első 3D képkocka és a hit-test egyezését. Helyezz el fejlesztői számlálókat a snapshot újraépítése, poligonvágás, kártya-fallback, világ-újraépítés és képfelkészítés köré. Tiszta kameramozgáskor a világ-újraépítések és a friss fotódekódolások száma nulla.

A lenyomás első képkockáján látszódjon a gomb saját állapotrétege. Egy szabályos tap, egérkattintás, Enter vagy akadálymentes aktiválás egyetlen cellányi mozgást eredményezzen. Ujj elhúzása vagy rendszer általi megszakítás után az elszínezés eltűnik és a kamera helyben marad. Sorozattapnál valamennyi érvényes lépés számít. Világszélen a letiltott nyíl őrizze meg a fókuszt. A hosszan nyomásnak maradjon a megszokott tooltipje.

### A három lépték

A V5 kamera a renderelt világot már a kompakt tábla méretéhez kalibrálja. Legyen `P₁(w)` a jelenlegi projektált pont és `F` a képernyőfókusz. Ekkor `Pz(w) = F + z · (P₁(w) − F)`. A 3D perspektíva és a dőlés a V5-ös transzformáció része. A nagyítás a már kalibrált vetítés eredményét skálázza a fókusz körül. Ekvivalens homogén mátrix használható. Az inverzt ugyanebből számold, az előjeles horizont- és végesérték-ellenőrzéssel együtt. A világfókusz a nagyítás előtt és utána ugyanarra a képernyőpontra vetül.

| Nagyítás | Egy mező 2D-ben, 412×892 és 380 dp kalibráció mellett | Kicsinyítés | Nagyítás |
|---|---:|---|---|
| 1× | 54,286 dp | inaktív | 1,5× |
| 1,5× | 81,429 dp | 1× | 2× |
| 2× | 108,571 dp | 1,5× | inaktív |

3D-ben ugyanazt a két szomszédos világpontot mérd ugyanazon a fókuszon. A projektált távolság aránya rendre 1, 1,5 és 2. A 14×14-es világ, a 48 dp érintési célú HUD és a 32 dp-es jutalom-thumbnail mérete így egyértelműen elkülöníthető. A térképre vetített plusz helye a mezőt követi, érinthető része összhangban marad a rendelkezésre álló cellával és a takarásokkal. A kamera nyilai minden zoomon egy világcellát lépnek. A képnagyítás csak a térképet érinti, a fullscreen ajándékfotó saját `cover` illesztést használ.

A mínusz és a plusz ebben a sorrendben helyezkedjen el közvetlenül a bal alsó minimap fölött. A két, egyenként legalább 48×48 dp cél 104×48 dp-es közös sávban is elfér. A kompakt változatban a zoomsáv a minimap fölötti sorban, ugyanahhoz a bal élhez közel legyen. Tartsd meg a helyüket a végállásokban is. A két gomb akadálymentes címkéje mondja meg az elérhető műveletet és az aktuális fokot. A lap megnyitásakor 1× az alapérték. A megnyitott térképen belül fullscreen/kompakt, 2D/3D, motorváltás, megnyitott fotó és visszalépés őrizze a fokot és a fölöslegesen el nem mozdítandó fókuszt. A zoom nem igényel új adatbázismezőt.

A `visible`, `showCell` és `showFootprint` a V5-ben hétmezős feltételeket tartalmaz. Az új változat az adott kamerából és a szabad érinthető területből számoljon. Állomásra ugráskor törekedjen a teljes helyszín mutatására. Ha 2×-en vagy keskeny telefonon nem fér el, hozza a bejáratot és az épület közepét a használható területre, amennyire a kettő együtt lehetséges. Az elsődleges cél az elérhető bejárat. A felhasználó zoomfoka megmarad. Az öt elem magas jobb oldali sín, a méretválasztó, a zoom, a minimap és az útműveletek pontosan a tényleges elrendezésükkel kerüljenek a HUD takaráslistájába.

[A három nagyítás ugyanazon a pályán](zoom-terv.webp) · [Kompakt kezelés, méretválasztó és képnéző](vezerlok-es-galeria.webp)

## Reprodukálható teljesítménymérés

1. Építsd és mérd meg a jelenlegi V5 viselkedést, majd az implementált verziót ugyanazon eszközön, felbontáson, frissítési frekvencián és összevethető profile módban. Rögzítsd az APK/commitot, eszközt, frekvenciát, tényleges renderer-backendet és hőállapotot. Ha elérhető, ismételd meg a Nothing A142-n is. Az emulátoros mérés eredményét az eszköz nevével jelöld.
2. Mérj egy tisztán üres táblát, csak Kilátót, Kilátó + 1 és +3 utat. Külön próbáld az 50 útlapkás terhelést több állomással. Kapcsold a kártyákat, és próbáld ki a kompakt/fullscreen, 2D/3D, Basic/Extended módokat. A ritka pálya legyen külön sor az eredményben. A warm-up és az első, még hideg tap külön mintacsoport.
3. Azonos monóton időalapon rendeld a lenyomás eseményét a nyílon valóban megjelenő első színmintához, az elfogadott felengedést pedig az első ténylegesen új kameraorigóval megjelent frame-hez. Jelöld az input azonosítóját, az origót és az adott frame számát. A Flutter Timeline és FrameTiming a build/raster költséget adja. Androidon a frame megjelenéséhez Perfetto FrameTimeline, illetve vele egyenértékű, egyeztetett időalapú natív bizonyíték kell. Az üres vagy egyszínű térképhez a minimap és az adott képkockához kötött origin rajzolási azonosító használható. A Dart-callback ideje önmagában nem a megjelenési idő.
4. Ismételj konfigurációnként legalább 60 érvényes, váltott irányú tapot két szomszédos, belső origó között, valamint egy rövid gyors sorozatot. Kerüld a tesztben a tap és a mérés közé iktatott kényelmi várakozást. Rögzíts p50/p95/p99 értékeket, az eldobott/dupla lépéseket, a build és raster időt, a hideg első tapot és a fallbackek számát. Szinkron korreláció nélkül a `dumpsys gfxinfo` összesítése csak kiegészítő adat.
5. Cél aktív képernyőn, meleg normál játék közben, ahol `T = 1000 / tényleges Hz` ms. A lenyomás→első látható visszajelzés és az elfogadott felengedés→első látható lépés p95-je legfeljebb 2T. A build és a raster külön-külön p95 ≤ T, az érintett képkockák mindkét szakaszán p99 ≤ 2T. Elvesztett/duplázott érvényes tap 0. Például 60 Hz-en 2T ≈ 33,3 ms, 120 Hz-en 2T ≈ 16,7 ms. Ha egy adott eszköz nem éri el, őrizd meg a nyers nyomot, jelöld a szűk keresztmetszetet és az érintett átvételi sort. A kész grafika és a már elvégezhető natív próbák ettől függetlenül átadhatók.
