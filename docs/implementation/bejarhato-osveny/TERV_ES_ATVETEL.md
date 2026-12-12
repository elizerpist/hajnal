# Bejárható Ösvény – végrehajtási terv és átvétel

Forrás: [jóváhagyott implementációs prompt](../HAJNAL_BEJARHATO_OSVENY_PROTOTIPUS_PROMPT.md), `755bfefaed18b8b2d7ac990783133ffe9c02571a`.
Appalap: `0fb3ecf3b54cee319e951c0d222a5c283d927562` (HUMAN v135, 16×16/v19).
Artwork: `82dbdfe5239dbf79309af78184664704f7ae8641`, SVG blob `fe3fd4443d720c975ae60051c86075f5ef184dac`.
Feature ág: `feat/hajnal-bejarhato-osveny`.

## Architektúrakártya

A jóváhagyott prompt rögzíti a viselkedést és a látványt; új termékdöntés nincs. A hálózat egyetlen forrása a 36-os SVG offline exportja. A logikai gráf és a korrigált látható geometria ugyanabban a generált JSON-ban él. A tiszta Dart domain tulajdonolja az útválasztást és a csak memóriában élő lépésállapotot; egy alkalmazási vezérlő kezeli az erőforrás-betöltést és a megfigyelhető állapotot. A képernyő kizárólag megjelenít és szándékokat továbbít. A pozíció tickje külön repaint-jel; a HUD és statikus réteg nem épül újra miatta.

Új UI → WalkController → WalkSession/WalkNetwork; assetadapter → bundle. Nincs adatbázis, repository-írás, hálózat vagy régi játék-controller. A route az egyetlen session-tulajdonos; pop felszabadítja, háttérbe kerülés csak szünetelteti az órát. A kamera a Flutter InteractiveViewer/TransformationController mechanizmusát használja; a régi projektív BoardCamera nem általános síkbeli kamera és változatlan marad. A meglévő közös FrameTiming adapter és tématokenek újrahasznosulnak. A cache/gesztus tulajdonosok keresését az implementáció előtt lezárjuk; párhuzamos mechanizmust nem másolunk.

## Munkasorrend és tulajdon

1. Offline exporter + statikus tile/panda erőforrások + export-önellenőrzés (`scripts/export_walkable_path.py`, `assets/walkable_path/`, exporter teszt). Önálló artwork/adatmunka.
2. Tiszta domain + modelltesztek (`lib/features/walkable_path/domain/`, `test/walkable_path_model_test.dart`). Önálló gráfmunka a lent rögzített JSON-szerződésre.
3. Alkalmazási asset/cache/session adapter, fullscreen UI, régi/új menü, boundary és widget/gesztus tesztek. Integráció a fő ágon, az 1–2 eredményének felülvizsgálata után.
4. Appból készített reprezentatív vizuális állapotsor, számlálós meleg kontrollok, célzott tesztek és analyze. Nem fizikai teljesítményelfogadás.
5. Journal, commit/push; az új exact SHA egyszeri kötelező teljes CI-ellenőrzése és jóváhagyott HUMAN build; a ténylegesen letöltött APK azonossága/aláírása/verziója/hash-e.

Az 1–2 feladat független fájlhatárokkal párhuzamosítható. A megosztott JSON: `width`, `height`, `nodes` (id → vetített [x,y]), `segments` (`id`, `route`, `index` 1-based, `from`, `to`, `polygon` vetített pontpárok, `samples` vetített ívminták; belső csúcs: route + ':' + index), `routes` (id/from/to/steps), `panda` (asset, width, height, foot [x,y] a sprite-ban), `tiles` (asset, dest [x,y,w,h], source [x,y,w,h]), forrásrevíziók. A tile source pixel, dest vetített világegység; átfedő mintakép, kizáró dest. Domain a tiles/panda mezőt nem értelmezi.

## Követelményjegyzék

Minden sor forrása a fenti jóváhagyott prompt megnevezett szakasza.

| ID | Forrás / kódterület | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| W01 | Rögzített forrás / exporter | Exact 36 SVG; 12/17/170, 98 főút; determinisztikus, hibára zárt export | blob, generátor és negatív tesztek | DONE |
| W02 | Geometria / generált hálózat | Logikai/vetített tér, 12-es híd járófelülete, kastélykorrekció, móló nem él | export/model, appkivágás | DONE |
| W03 | Belépés / dashboard-route | Bal Régi változatlan belépés, jobb Új · Ösvény; külön szemantika; szűk/nagybetűs | widgetteszt | DONE |
| W04 | Alapállapot / session-HUD | Fullscreen, SafeArea, Kilátó+panda, 0, +1, zoom; új belépés friss, háttér megőrzi | widget/lifecycle teszt | DONE |
| W05 | Lépésmodell / domain | 0/1/5/6, visszaút/elágazás, 10/16 külön, minden csomópont elérhető | modellteszt | DONE |
| W06 | Választás / domain-hit | Minimális végigjárásár, stabil holtverseny, teljes egyszeri levonás, érvénytelen tap semmi | modell/widgetteszt | DONE |
| W07 | Mozgás / controller-painter | Ívhossz szerinti 200 ms/lépés, pontos vég, köztes pont, csökkentett mozgás; +1/kamera él, második tap tiltva | modell/widgetteszt | DONE |
| W08 | Érintés / kamera | Platformslop vagy második ujj után nincs tap; aktív mezőről drag; pinch; transzformált poligon-hit + korlátos tolerancia | gesztus/widgetteszt | DONE |
| W09 | Render / assetadapter-painter | Offline tile, átfedő source/exkluzív dest, culling, bájtkorlátos cache és korlátos decode; külön panda egyszer | export/cache/widget + 2 zoom appkép | DONE |
| W10 | Render / controller | Tick alatt nincs build/layout, statikus előkészítés/dekód/gráfmunka; idle nincs ticker | számlálós kontroll | DONE |
| W11 | Diagnosztika / közös FrameTiming | Első használható, meleg drag/pinch/séta/kombinált + cache-miss külön; telefonon futtatható kontroll | teszt és dokumentált mérőút | DONE |
| W12 | Vizualitás / app evidence | +5→aktív→köztes→cél, Kertmozi, híd12, kastély, 2 zoom, panda egyszer | szoftveres app-render kivágások | DONE |
| W13 | Határ / régi feature | Régi renderer/map/save/schema változatlan; rétegirány és egyetlen session-write path | boundary, git diff, CI | DONE |
| W14 | Kiadhatóság / branch-journal | Célzott helyi ellenőrzés, pusholt journal, exact SHA teljes CI és signed HUMAN; letöltött bájtok hash/aláírás/package/version | Actions + artifactjegyzék | PARTIAL |
| W15 | Fizikai mérés / átadás | Fizikai Android profile mérés csak tulajdonosi adatból; hiányában függőben, telefonos mérőút átadva | journal/átadás | DONE |

## Lezárási bizonyíték

W01–W13 és W15: [konszolidált technikai/visuális jegyzék](../../../evidence/walkable-path/README.md). A fizikai teszt a prompt által engedett módon **PENDING, USER ONLY**; W15 a korrekt jelölés és a telefonos kontroll átadása, nem fizikai mérési siker.

W14 a build előtti snapshotban PARTIAL: kizárólag a kiadás és a letöltött APK azonossága van hátra, implementációs részfeladat nincs. Ezt az exact SHA sikeres HUMAN Actions futása és a telefon Download/fluvi könyvtárába letöltött APK mellé kerülő végső artifactellenőrzési jegyzék zárja DONE-ra; a build után forráscommit/új ellenőrzési kör nem indul.

Reuse audit: nincs korábbi síkbeli kamera, pointer-sequence gate vagy bájtkorlátos rasztertile-cache. InteractiveViewer a kameratulajdonos; a közös soros scheduler `core/async/serial_preparation.dart`, a dekóder `core/raster_image.dart`, a medián/p95 `core/diagnostics/timing_distribution.dart`. A régi API-k compatibility exporton/delegáláson keresztül ugyanazt a közös magot használják. A platform FrameTiming és vágólap adapter változatlanul közös. A későbbi widgetteszt-írás és a read-only review külön fájltulajdonként párhuzamosult; az alkalmazási állapot és integráció végig egy tulajdonosnál maradt.
