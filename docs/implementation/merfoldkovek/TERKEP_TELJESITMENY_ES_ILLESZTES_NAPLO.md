# A mérföldkőtérkép teljesítmény- és illesztési naplója

**2026. december 7. · R03 telefonos átvétel sikertelen.** A tulajdonos a `3b499eb` buildben a pályán már nem érzett akadást, de az állomások és az útlapkák hiányoztak. A Kezdőlapról a Mérföldkövek megnyitása továbbra is akadozott. A debugpanel több fülével és másolási lehetőségével nehéz volt kiválasztani a megfelelő exportot. A rövid mérés is túl nagy szöveget eredményezett. A tartalmas pálya teljesítménye és útillesztése vizsgálatra vár. [R04 javítási terv](HAJNAL_MAP_R04_JAVITASI_TERV.md)

**2026. december 6. · R03 · Megkezdett implementáció, kiadás előtt.** A tulajdonos által bemásolt helyi agentbeszámoló szerint az `erdo-v6` munkafában a [8d4bfa7](https://github.com/elizerpist/hajnal/commit/8d4bfa71e0d5eaa716899a0b1a3e05c85dd206d8) tervcommitra épülő, commitolatlan kísérleti módosítások és egy helyi naplóbejegyzés vannak. Az agent az útvégek forrás- és világkoordinátáját egyezőnek találta. Új szomszédság első előnézeténél a helyi `forest_geometry.dart:163` környezetében továbbra is blokknyi kontúr készül. A beszámoló időpontjáig nem volt összevont ellenőrzés, implementációs commit, push, HUMAN-futás, APK vagy R03-as telefonos próba. A részváltoztatások pontos tartalma a távoli ágból nem ellenőrizhető.

A közzétett alapban a 163. sor csak az érintettségi feltétel része. A drága hívás útja az előnézet gyorsítótárából vezet a blokképítőn és a `ForestGeometry` konstruktoron át a `_wavy` és a `_boundary` számításáig. A folytatás feladata ennek az ágnak a kiváltása már az új szomszédság első előnézeténél. A jelölt tényleges útpixeleinek ellenőrzése és a korábbi telefonos képkocka belső okának utólagos bizonyítása külön kérdés. Az utóbbi nyitott maradhat az APK átadásakor. A telefonos megfigyeléseket a tulajdonos az átadás után adja hozzá a vizsgálathoz. [Kiinduló előnézeti elágazás](https://github.com/elizerpist/hajnal/blob/8d4bfa71e0d5eaa716899a0b1a3e05c85dd206d8/lib/features/milestones/presentation/forest_geometry.dart#L137-L149) · [Blokképítő](https://github.com/elizerpist/hajnal/blob/8d4bfa71e0d5eaa716899a0b1a3e05c85dd206d8/lib/features/milestones/presentation/forest_geometry.dart#L205-L228) · [Kontúrszámítás](https://github.com/elizerpist/hajnal/blob/8d4bfa71e0d5eaa716899a0b1a3e05c85dd206d8/lib/features/milestones/presentation/forest_geometry.dart#L407-L410) · [R03 folytatóprompt](HAJNAL_MAP_R03_STARTER.md)

**2026. december 6. · R02 · A telefonos átvétel sikertelen.** A tulajdonos az R02 builddel továbbra is erős akadást tapasztalt. Léptetéskor az egész pályán elcsúsznak a lapkák, az egymáshoz kapcsolt utak végei láthatóan különválnak. A debugpanel megnyitása is rendkívül lassú. A telefonos mérés két forgatásnál 111 és 122 ms szinkron terepépítést igazol. Az illesztési hiba pontos helye és a panelnyitás saját időtartama nyitott.

Ezt a naplót olvasd végig a térkép, a lapkák, a jutalomnézegető vagy a térképi diagnosztika lassulásának és illesztési hibáinak vizsgálata előtt. Az egyes kiadásokhoz a ténylegesen telefonon futott commit tartozik.

## A telefonon észlelt tünetek

| Művelet | A tulajdonos tapasztalata |
|---|---|
| Léptetés és nézetmód | Már a refaktor előtt 2D-ben és 3D-ben is erős volt a lag. R02 alatt léptetéskor a lapkák egymáshoz képest el is csúsznak. A jelenség az egész térképet érinti, az útlapkák közötti csatlakozásokat is. |
| Szerkesztés | A lapkatípus és célmező kiválasztása, a forgatás és a lerakás érezhetően késik. Ugyanez kis pályán, néhány útlapkával is előjött. |
| Képek | A jutalomkép megnyitása és a térképre való visszalépés egyaránt lassú. |
| Debugpanel | Már a panel előhívásakor is erős az akadás. A napló másolása külön művelet. |

## Miből származnak a számok?

A tulajdonos három befagyasztott, „Hajnal” című telefonos exportot adott. Mindhárom Android `profile` buildből származik. A mérés kezdetén a nézet teljes képernyős, 3D és Extended volt, a kártyák engedélyezve voltak. A telefon típusa, a kijelző frissítése és a fizikai megjelenés ideje az exportokban `unknown`.

| Felvétel | Alkalmazáscommit | Felvétel és lefedettség |
|---|---|---|
| V8, kiindulás | [813442c](https://github.com/elizerpist/hajnal/commit/813442c5b4c32be9b02f8f5134d06691c5a972a7) | `captureId=1`, 26 műveleti összefoglaló. A megőrzött 1000 részletes sor mellett 2400 korábbi sor kiesett. |
| R01, külső festési határ | [5f9587f](https://github.com/elizerpist/hajnal/commit/5f9587f94176b7d432c6fc115a4486701a0834c7) | `captureId=1`, a megőrzött műveletek a 4–6. lerakások. 1000 részletes sor maradt meg, 1401 kiesett. A dokumentumba kétszer bemásolt azonos JSON ugyanaz az egy felvétel. |
| R02, refaktor után | [7c55d5f](https://github.com/elizerpist/hajnal/commit/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d) | `captureId=2`, 30,77 s, 19 művelet (45–63). Induláskor 5 út és 4 állomás. Mind a 642 fő esemény és mind a 19 összefoglaló megmaradt. A külön HUD-puffer 1000 festési eseményt őrzött meg, 482 régebbit elengedett. |

Az alábbi műveleti idők az alkalmazás monoton óráján, ms-ban értendők. A „kezelő → festés” a `handler/begin` és az egyező revízióhoz társított első `paint/world_boundary` különbsége. A `world_paint_us` abszolút időbélyeg. A kamera és a világ revíziója, R02-ben a szerkesztési revízió, lerakásnál a látható cél is része a párosításnak. A mérőpont a rajzolási határ festését igazolja. Az egyes útpixelek helyességéhez képi bizonyíték kell. Az engine képkockái külön időalapon szerepelnek. A p95 az idő szerint rendezett minták 95. percentilise a felfelé kerekített rangon. A három felvétel pályája és műveletsora eltér, így közvetlen gyorsulási százalék nem számítható belőlük.

## V8 és R01 – a külső újrafestések leválasztása

**Hipotézis.** A kamera állapota gyorsan változik, de a környező kezelőszervek festése az álló térképet is újrafesti. A V8-ban a 15 festéshez párosítható léptetésnél a kameraállapot módosításának mediánja 0,055 ms volt, a kezelőtől az első párosított térképfestésig viszont 161,10 ms telt el mediánban (45,76–269,88 ms). Ez indokolta a rajzolási út vizsgálatát.

**Változtatás.** R01-ben a kompakt és a teljes képernyős térkép stabil Flutter `RepaintBoundary` alá került. Az elkülönített widgetpróbában a külső újrafestés az álló térképet előtte egyszer, utána egyszer sem festette újra, miközben a HUD tovább rajzolódott. A határ ezt az egy feladatát teljesítette. [R01 próbák és eredmények](https://github.com/elizerpist/hajnal/blob/5f9587f94176b7d432c6fc115a4486701a0834c7/evidence/r01-acceptance.md#L7-L11)

**Telefonos eredmény.** A tulajdonos továbbra is akadást tapasztalt. A fennmaradt három lerakás idején három állomás volt a pályán.

| Művelet | Utak száma előtte | Kezelő → festés | DB-tranzakció | Teljes visszaolvasás | Visszaolvasás vége → festés |
|---|---:|---:|---:|---:|---:|
| 4 | 3 | 324,44 | 148,38 | 6,07 | 169,72 |
| 5 | 4 | 187,50 | 22,06 | 5,18 | 159,89 |
| 6 | 5 | 170,01 | 25,11 | 4,54 | 140,07 |

A 4. lerakásnál az előnézet levétele után még a régi pályarevízión 48,77 ms-os teljes terepépítés futott. Az új pályával egy második, 68,51 ms-os építés következett. Az első a tranzakcióval időben átfedett. A 12 geometriakeresésből 11 teljes építés volt (48,76–77,04 ms, medián 59,17 ms). A kártyaelrendezés mind a 19 hívásnál használta a tartalék helykeresést (medián 7,40 ms, maximum 17,63 ms). A 264 művelethez nem párosított képkocka raszteridejének mediánja 2,90 ms, p95-e 148,40 ms volt.

**Tanulság.** A külső újrafestés izolálása működik. Kijelöléskor, forgatáskor és mentéskor viszont a térkép a saját állapotváltozása miatt is rajzol. Ezek költségére a külső határ külön javítást igényelt.

## R02 – az implementált refaktor

**Hipotézis.** Az előnézet az állandó terep geometriai kulcsába került. Egy forgatás így a teljes pálya partvonalát újraépíthette. A lerakás a mentés előtt elvette az előnézetet, majd a teljes adatbázis-visszaolvasás után újra értesítette a felületet. A kamera, a kártyaelrendezés és a jutalom megtekintésének általános értesítései további munkát indíthattak. A feltételezés az volt, hogy a felelősségek szétválasztása és a helyi terepcsere a telefonos késést is megszünteti. [Elfogadott R02 terv](https://github.com/elizerpist/hajnal/blob/41be2d1e786cdb8c1fee5870bd0f5b9820474bad/docs/implementation/merfoldkovek/HAJNAL_MAP_R02_TELJES_REFAKTOR.md)

| Terület | Mi került ténylegesen a buildbe? | Mit igazol a telefon? |
|---|---|---|
| Tartós pálya | Revízióval ellenőrzött tranzakció és típusos műveleteredmény. A vezérlő a mentett lapkával együtt cseréli le az előnézetet és közli a változást. | Négy sikeres lerakás. A felvételben `fullBoardReads=0`. A publikálás után még 147–260 ms telt el a festésig. |
| Terep és előnézet | 4×4 cellás terepblokkok, a szomszédokkal közös szélekhez peremsáv, megtartott rajz, külön előnézeti blokkcsere. | A két forgatásnál két-két blokk épült újra. Ezek geometriája foglalta el a kezelő és a festés közötti idő nagy részét. |
| Kamera és kártyák | Értékalapú kamera-összehasonlítás, a látható cellák és a kártyaelrendezés tárolása. | 26 kártyahívásból 17 új elrendezés nélkül tért vissza. A többi 9 tartalékkeresést használt, a legdrágább 29,07 ms volt. |
| Jutalomkép | Képmérethez illő dekódolás, korlátos gyorsítótár, idempotens megtekintési írás, valamint nyitási és bezárási mérőpont. | Mindkét nyitás és visszatérés lassú maradt. Mindkét képnél ismeretlen volt a gyorsítótár állapota. |
| Naplózás | Külön puffer a műveleti összefoglalóknak és a HUD-festéseknek. | A 19 művelet azonosítható. A debugpanel saját megnyitása továbbra is külön időmérés nélkül maradt. |

A refaktor a `c26de59` commitban készült el. A `7c55d5f` az ezt követő ellenőrzési regressziókat javította. Az R01 és az utolsó R02 CI-ben az ellenőrzés és az aláírt build elkészült, a natív smoke mindkétszer a `+1 lapka` gombnál állt meg, a hivatalos publikálási lépés kimaradt. A táblázatban szereplő telefonos tapasztalatot a futtatott alkalmazás saját SHA-ja köti az R02-höz. [Implementáció](https://github.com/elizerpist/hajnal/commit/c26de594effa9ec25fc4871f5665bf6de511dde3) · [R02 szerkezeti próbák](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/evidence/r02-acceptance.md) · [R01 futás](https://github.com/elizerpist/hajnal/actions/runs/47668612160) · [R02 futás](https://github.com/elizerpist/hajnal/actions/runs/47683857397)

### Az R02 szerkesztési műveletei a telefonon

Az utolsó oszlop a kezelő és a festés közé eső `forest/geometry_cache` esemény idejét és az újraépített blokkok számát mutatja. Az esemény időablak alapján kapcsolható a művelethez. Az oszlopok részben fedik egymást. A gondolatjel az adott mérőpont hiányát jelöli.

| Művelet | Kezelő | Kezelő → festés (ms) | Tranzakció (ms) | Publikálás → festés (ms) | Geometria az időablakban (ms) |
|---:|---|---:|---:|---:|---|
| 45 | Célmező kijelölése | 80,5 | — | — | 2 blokk / 53,9 |
| 46 | Lerakás | 183,7 | 36,4 | 146,8 | 2 blokk / 78,4 |
| 51 | Célmező kijelölése | 126,8 | — | — | 1 blokk / 72,4 |
| 52 | Célmező kijelölése | 148,4 | — | — | 2 blokk / 117,7 |
| 53 | Lapkatípus kiválasztása | 30,1 | — | — | — |
| 54 | Lapkatípus kiválasztása | 133,1 | — | — | 2 blokk / 110,1 |
| 55 | Forgatás | 132,3 | — | — | 2 blokk / 110,6 |
| 56 | Forgatás | 143,4 | — | — | 2 blokk / 122,2 |
| 57 | Lerakás | 245,0 | 60,5 | 184,2 | 2 blokk / 141,5 |
| 58 | Célmező kijelölése | 194,5 | — | — | 4 blokk / 141,0 |
| 59 | Lapkatípus kiválasztása | 168,8 | — | — | 4 blokk / 141,9 |
| 60 | Lerakás | 293,0 | 65,3 | 227,3 | 4 blokk / 166,4 |
| 61 | Célmező kijelölése | 54,4 | — | — | találat / 0,07 |
| 62 | Lapkatípus kiválasztása | 190,2 | — | — | 4 blokk / 165,5 |
| 63 | Lerakás | 324,4 | 64,5 | 259,6 | 4 blokk / 195,4 |

Az 55. és 56. műveletben a vezérlő 0,082 és 0,100 ms alatt módosította a forgatást. A végleges pálya változatlan volt, miközben az előnézet miatt a blokkokon szinkron unió, vízkivágás és partvonal-számítás futott. Az egész felvétel 15 geometriakereséséből 14 helyi építést indított, összesen 39 blokkot. A 14 hívás ideje 53,95–195,37 ms, mediánja 130,68 ms volt. Egy keresés gyorsítótárból tért vissza. A `worldBuilds` számláló itt katalóguscserénél nő. A nulla érték mellett ennyi helyi munka továbbra is lehetséges. Ez volt az előző átvételi feltétel vakfoltja. [Blokkcsere és számlálók](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/presentation/forest_geometry.dart#L109-L157) · [A blokkonként futó geometria](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/presentation/forest_geometry.dart#L216-L265)

A 388, művelethez nem párosított képkocka raszteridejének mediánja 4,05 ms, p95-e 195,27 ms, maximuma 354,50 ms volt. 66 képkockán a raszteridő meghaladta a 100 ms-ot. A Flutter build fázisában a legnagyobb érték 1128,36 ms volt. A képkocka és a konkrét gombnyomás egymáshoz rendelése nyitott. R02-ben a 2D-s műveletekhez és a léptetéshez sincs külön azonosított időminta. A telefonos észlelés mindkettőre kiterjed.

### Jutalomképek és debugpanel

| Kép és műveletek | Útvonal indulása → első képtartalom | Bezárás kezdete → térkép visszatérési jelzése |
|---|---:|---:|
| Léghajókikötő, `leghajo_kikotes.png`, 47–48 | 386,72 ms | 765,20 ms |
| Kockavölgy, `kocka_geoda.png`, 49–50 | 237,52 ms | 732,93 ms |

Mindkét képpárnál változatlan maradt a naplózott kamera- és világrevízió. A bezárási mérőpont megvárja a route átmenetének végét és egy utána futó képkocka-visszahívást. Ez a teljes alkalmazásszintű visszatérési idő. A dekódolás, a route animációja és a raszterezés külön részesedése nyitott. Az összefoglaló a négy műveletre `unknown_or_unfinished` eredményt írt, miközben az azonosítóhoz kötött `image_presented` és `map_usable` események mindkét párnál megérkeztek. [Route és mérőpontok](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/presentation/water_page.dart#L347-L405)

A panel már a LOGS fül megnyitásakor lekéri a teljes `report` szövegét a másik fülhöz. A getter a műveleteket és a két puffert szinkron, behúzott JSON-ná alakítja. A befagyasztott export közel 481 ezer karakter. Nyitott panel és folyamatos események mellett a 150 ms-os értesítési időzítő ezt ismét kiválthatja. A szinkron munka kódból igazolható. A pontos panelnyitási idő és a panel részesedése az egyes hosszú képkockákból továbbra is ismeretlen. [Panel felépítése](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/presentation/board_diagnostic_console.dart#L253-L276) · [JSON-előállítás](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/application/board_diagnostics.dart#L450-L465) · [Panelértesítés](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/application/board_diagnostics.dart#L73-L79)

## Az illesztési hiba képi bizonyítéka

![R02 a telefonon. A vízszintes út két darabja között rés van, felül az állomási kijárat és a hozzá csatlakozó kanyar oldalirányban eltolódik.](bizonyitekok/r02-lapkaillesztes.png)

Az ábra a tulajdonos eredeti, 690×1536 pixeles `1000126152.png` képernyőképéből kivágott 530×470 pixeles részlet, eredeti méretben. A kivágás bal felső sarka az eredetin (0, 675). A Kilátótól jobbra futó vízszintes úton, az eredeti kép 980–983. sorában körülbelül 6–7 pixel széles rés látszik. A Léghajókikötő déli kijáratán az út két vége oldalirányban ugrik. A szakadás az álló képkockán is kivehető. A léptetéskor fellépő elmozdulást a tulajdonos az egész pályán észlelte.

Mind a kilenc erdei útlapka-SVG 128×128 egységű rajzteret használ. A három egyenes, három ív és három T-elágazás útvégei az érintett cellaél közepéig érnek. Az R02 a talajt `CustomPainter`-rel, az útfelületet transzformált, blokkonként megtartott SVG-widgetekből rajzolja. A kamera közös, a kirajzolás útvonala eltér. A blokkhatárpróba a szárazföld alakját ellenőrzi. A meglévő léptetési pixelpróba a célmező körvonalát és a pluszjelet vizsgálja. Ezek a feltételek szétcsúszó útpixelek mellett is teljesülhetnek. [Útlapka-SVG-k](https://github.com/elizerpist/hajnal/tree/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/assets/artwork/milestones/forest/tiles) · [Talaj és út kirajzolása](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/presentation/forest_terrain.dart#L182-L259) · [Blokkhatárpróba](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/test/milestones/forest_geometry_test.dart#L347-L360) · [Léptetési pixelpróba](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/test/milestones/v5_board_pixels_test.dart#L285-L340)

**Nyitott hipotézis.** A megjelenítés során válhat szét két szomszéd közös élpontja, például a blokkok transzformációjának, kivágásának vagy újrafelhasználásának határán. A konkrét művelet egy képkockából nem azonosítható. A döntő ellenőrzés ugyanazon út–út és út–állomás kapcsolat mindkét végének világkoordinátáját, vetített helyét és tényleges útpixeleit hasonlítja össze léptetés előtt és után, 2D-ben és 3D-ben, blokkhatáron is. Ebből kiderülhet, hogy az eltérés az adatokban, a vetítésben vagy a kirajzolásban kezdődik.

## Mi indokol más megközelítést?

| Már kipróbált megoldás | Mit őrzünk meg belőle? | Mi adna új információt vagy eltérő megoldást? |
|---|---|---|
| Külső festési határ és adatbázis-visszaolvasás kiváltása | Az álló térkép izolációja és az R02 célzott adatútja működött a megfigyelt esetekben. | A fennmaradó 147–260 ms helye a publikálás utáni megjelenítési út. |
| Teljes világ helyett 4×4-es blokkcsere | A mentett világ és az átmeneti szerkesztés külön tulajdonost kaphat. | Az előnézethez előkészített cella-, él- és sarokgeometria használható, hogy egy forgatáskor a szomszédos blokkok drága partvonalszámítása elmaradjon. |
| Helyes SVG-végpontok és egyező szárazföldhatár | A kilenc lapka rajza és a világban ismert közös él jó kiindulópont. | A talaj és az útfelület közös világkoordinátás kirajzolása vizsgálható. Az elfogadás alapja az út tényleges folytonossága kameramozgáskor. |
| Képcache és élő debugjelentés | A jutalom jogosultsága és az idempotens írás külön marad. A befagyasztható napló hasznos. | A kép visszatérési idejét az animáció és a térkép képkockája szerint kell értelmezni. A panel a látható sorokat kérheti le, a teljes export egyszer, másoláskor készülhet el. |

Ezek vizsgálati irányok. Az új megoldás eredményét az adott build és a hozzá tartozó tulajdonosi visszajelzés alapján lehet ide beírni.

## 2026. december 6. – R03 javítási terv az R02 bizonyítékai alapján

**Képi ellenőrzés.** Az eredeti képernyőképen a 3×3-as Léghajókikötő északi, keleti és nyugati célmezőjének pluszjele körülbelül a (191, 652), (424, 707) és (83, 831) pixelre esik. Ezeket a jelölőket a felület közvetlenül a kamera által vetített cellaközépre helyezi. A sziget bal felső sarkát véve origónak a három cellaközép rendre `(0.5, -0.5)`, `(3.5, 0.5)` és `(-0.5, 2.5)`. A vízszintes sorokat megőrző perspektívát a három pontra illesztve a `(2.5, 3)` helyű déli kapu várt képhelye ≈ (344, 866). A 865. pixelsorban az állomás világos útsávja x=338–350, a 869. sorban a szomszédos kanyaré x≈363–376. A középvonal közel 25–26 képpontot ugrik az illesztésnél. A másik vizsgált, két közönséges útlapka közötti él várt helye ≈ (296, 980), itt a fent dokumentált 6–7 pixeles hézag látszik. A számok a kapott kép képpontjai. Az északi jelölő a naplóban közölt kivágás fölött van. [Kapuk és peremcellák](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/domain/milestone_definition.dart#L61-L69) · [Jelölő elhelyezése](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/presentation/water_board_view.dart#L1096-L1116)

**Kódban követhető eltérések.** A kamera mátrixa közös. A talajfestő cellánként 128 rajzi egységgel dolgozik, a külön SVG-widgetfa a képernyőhöz kalibrált cellaméretben. A két útvonal névleg ugyanarra a helyre vetít. A blokk festési határa a szülő méretét kapja, miközben a lapkák abszolút világpozícióra kerülnek a blokk gyerekében. Ez megmagyarázza, hol érdemes összevetni a valódi útpixeleket a vetített éllel. A telefonos képkocka a konkrét hibás transzformációt vagy kivágást önmagában nem azonosítja. Külön igazolható, hogy a jutalomnéző a PNG fejlécéhez lekéri a teljes tömörített assetet, majd a méretre váró felület külön képbetöltést indít. A két érintett fájl 3 748 766 és 3 433 548 bájt. A logból az operációs rendszer tényleges lemezolvasásainak száma és a bezárás részidői nem állapíthatók meg. [Terep és blokkhatár](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/presentation/forest_terrain.dart#L154-L259) · [Méret lekérése](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/presentation/reward_page.dart#L57-L82) · [A megjelenítő külön képbetöltése](https://github.com/elizerpist/hajnal/blob/7c55d5fe404e876cbab9b6af5196e6b1bf748a8d/lib/features/milestones/presentation/reward_page.dart#L228-L291)

**Döntés és státusz.** Az [R03 implementációs prompt](HAJNAL_MAP_R03_JAVITASI_PROMPT.md) közös talajrajzolást, cella- és élalapú előkészítést, a kész előnézet átadását, egyszeri képbetöltést és igény szerinti jelentéskészítést ír elő. Az útillesztés ellenőrzése a valós útsáv mindkét oldalára kiterjed léptetés előtt és után. Az R02 telefonos eredménye továbbra is **sikertelen**. Az R03 jelen bejegyzése terv. Az implementáció, az alkalmazás-SHA, az APK és a telefonos eredmény a következő jelölthöz tartozik. [R03 starter prompt](HAJNAL_MAP_R03_STARTER.md)

## 2026. december 6. – R03 forráskövetés, munka közben

A 3×3-as Léghajókikötő `384×384`-es SVG-jében a déli kapu középvonala a `(320, 384)` pontban metszi a rajztér határát; a katalógus szerinti kiterjedés három cella. A szomszédos `128×128`-as kanyar `(0, 64)` útvége egy negyedfordulat után `(64, 0)`. Az állomás `(a, b)` horgonyával mindkettő világpontja `(128a + 320, 128b + 384)`, kamera szerinti elméleti képhelye `camera.project(a + 2.5, b + 3)`. A telefonos képből a tényleges kanyarváltozat és mentett forgatás nem olvasható ki. A viewBox és a deklarált méretek alapján nem azonosítottunk forrásbeli eltérést; az első hibás tényleges rajz- vagy raszterlépés továbbra is nyitott. A blokk festési határán kívüli rajz továbbra is kockázat, nem bizonyított gyökérok.

A kidolgozás alatt álló változat az egyező lerakási előnézet blokkazonosságát megőrzi, és az Extended blokk világorigóját és valódi lokális befoglalóját megadja. A 3D partfal szakaszainak rajzát kötegeli; a képnéző csomagolt variánsméreteket, a panel igény szerinti jelentéskészítést kapott. Ezek egyelőre nem ellenőrzött jelölt eredményei. Új szomszédságú előnézetnél a blokk geometriája továbbra is kontúrműveleteket végez; a helyes cella-, él- és sarokkompozíció és a közös Canvas-alapú Basic/Extended rajz bekötése még kísérleti és ellenőrizetlen. A régi, lapkánkénti widgetkulcsokra támaszkodó V4-próbákat a közös Canvas miatt az új tényleges festési szerződéshez kell igazítani. A próbakód elkészült, az összevont futás és a telefonos eredmény még nem történt meg. APK-jelölt és alkalmazás-SHA ehhez a munkához még nincs.

## 2026. december 6. – R03 jelölt és összevont helyi ellenőrzés

Az R02 telefonos képkockájának első hibás belső rajzlépése továbbra sem bizonyított. A kilátott állomáskapu és a szomszédos út SVG- és világkoordinátája egyezik; az eltérő blokkos rajzút azonosított kockázat, de a telefonon látott elmozdulás bizonyított oka nem állapítható meg a rendelkezésre álló képből. Az R03 a Basic és Extended talajt, utat, állomásalapot és talajdíszeket ugyanabban a 128 egység/cellás világvászonban, közös kamerával rajzolja; a régi Kertmozi alapját is ide emeli. Basic módban a homokalapok az utak előtt készülnek. A függőleges objektumok külön talppontos rétegben maradnak.

A kész renderelő tényleges útpixeleit ellenőrző pályán az út–út, az állomás–út és a 4×4-es blokkhatári kapcsolat 2D-ben és 3D-ben, Basic és Extended módban, a kamera előre- és visszaléptetésekor átment. A minta az útfelület és az SVG saját útszegélyének színét is felismeri; egy, az élsimításban eltérő raszterpixel megengedett. A sáv középvonalai legfeljebb egy pixellel térhetnek el a vetített élponttól és egymástól. A szándékosan megszakított útsáv ugyanebben az ellenőrzésben mind a négy kombinációban hibát adott. A jelölt egy képpontos sötétebb keveréke nem bizonyítja az R02 telefonos, 6–7 pixeles hézagának okát.

Az új szomszédság első, 4×4-es blokkhatári előnézete előkészített cella-, él- és sarokrészekből áll össze. A vezérlőn és tényleges festésen átmenő próbában a kijelölés és a forgatás az első látható megfelelő képkockáig nulla blokképítést és nulla drága kontúrbejárást végzett; az egyező lerakás az előnézeti részleteket átvette, teljes adatbázis-visszaolvasás nélkül. A jutalomnéző a tényleges assetváltozat méretét használja, a nézetírást az első látható képhez köti; a bezárás naplója csak egyező térképfestéssel és találati útvonallal állít használhatóságot. A panel LOGS nézete nem állít elő teljes JSON-t, a befagyasztott jelentés kifejezett kérésre egyszer készül el. A katalógus betöltője nem tart meg egy előző hívó aszinkron zónájához kötött szöveg-Future-t.

Az első összevont helyi futás 207 sikeres és nyolc sikertelen próbát jelzett; a nagy pufferes panelpróbát elakadás miatt külön megszakítottuk. A konkrét találatok javítása után a teljes statikus elemzés tiszta, az érintett függőségi és stílushatártesztek, a V4 első képkockás próba, a V6 2D/3D visszaellenőrzés, valamint a panel és a négy útpixeles eset célzott próbái átmentek. A régi mentés- és migrációs próbák az első összevont csomagban szerepeltek. A teljes normál CI és az aláírt jelölt kiadási kapui a push után következnek. A katalógus első szinkron előkészítésének telefonos indulási és memóriaigénye, az R03 telefonos sebessége és a fizikai átvétel **tulajdonosi visszajelzésre vár**; az eredeti hibás rajzlépést ezekből a helyi eredményekből nem állítjuk megoldott bizonyítéknak.

A `dcbe2994bfd8a8688487fdc7ef8abe0064463936` jelölt teljes Flutter CI-je 940 sikeres teszttel és tiszta elemzéssel lefutott, az aláírt HUMAN APK elkészült. A [natív futás](https://github.com/elizerpist/hajnal/actions/runs/47713629229) az első, v14-es rátelepítési próba `+1 lapka` lépésénél megállt; a korábbi R01/R02 futásokban is ez a hiba szerepelt. A timeout képernyőjén az állomásgombok aljáig görgetett nézet látszik, a gomb a nézet felett van; a visszaállított képernyőfában a gomb látható és engedélyezett. A natív kereső eddig az éppen nem látható elemet csak lefelé kereste, így a már feljebb lévő gombhoz nem jutott vissza. A keresés most mindkét irányban próbálkozik; tényleges gombnyomást nem ismétel. A javított teljes rátelepítési és publikálási eredmény az új futásig nyitott.

A `3b499eb99a1167488c50d0c87f94180ebe25bb4a` [futása](https://github.com/elizerpist/hajnal/actions/runs/47717397507) a v14/v15/v16 régi pályák helyreállítási és újraindítási próbáján túljutott, de az érvényes v16 pálya Extended képi betöltésénél hibázott. A mentett adatállapot összevetése sikeres volt; a mozi képi vezérlője azért hiányzott, mert az `SvgAssetLoader` a `PlatformAssetBundle`-t a nem küldhető `SynchronousFuture` gyorsítótárral együtt küldte az SVG-feldolgozó izolátumnak. A közös `ForestPictureCatalog` most a bundle-ből előbb szöveget olvas, és csak ezt adja az `SvgStringLoader`-nek. A módosítás után 13 katalógus-, képpontos és betöltési próba átment, a teljes statikus elemzés tiszta. A natív, aláírt rátelepítéssel megismételt ellenőrzés és a publikálás eredménye nyitott.

A `3d0bacbd9520f09e18c72332ba512abe603a6dd2` commit [első CI-futása](https://github.com/elizerpist/hajnal/actions/runs/47712170349) 937 sikeres és három sikertelen próbával megállt, ezért nem épült APK. Az új renderer üres Basic pályán is fölöslegesen kért katalógust, és a grafika betöltése alatt letiltotta a cellakoppintást és a célmezők szemantikáját. A javítás üres Basicen nem indít betöltést, de meglévő útra, előnézetre és állomásra továbbra is előkészíti a közös rajzot. Betöltés alatt a célmezők és a kamera használhatók, betöltetlen mozikép nem nyitható találgatott területen. Az érintett kilenc readiness-, az első hideg előnézeti és a négy útpixeles próbán összesen 14 sikeres eredmény született. A módosított jelölt teljes kiadási ellenőrzése külön futáson szükséges.

## 2026. december 7. – R03 telefonos felvétel és az R04 döntései

### Mit igazolt a telefon?

Az új, „Hajnal” című dokumentumban egy `FROZEN` JSON szerepel. A felvétel azonosítója 2, az APK alkalmazás-SHA-ja [`3b499eb99a1167488c50d0c87f94180ebe25bb4a`](https://github.com/elizerpist/hajnal/commit/3b499eb99a1167488c50d0c87f94180ebe25bb4a). Android profile, teljes képernyős, perspektivikus Basic nézet. A felvétel 8,345 másodpercig tartott. Induláskor 0 állomás és 0 út szerepelt az adatállapotban. Ez az állapot a 394. világrevízión 1 állomásra, a 396. revízión 1 állomásra és 2 útra változott. A felvétel öt azonosított művelete két célmező-kijelölés, két lerakás és a debugpanel megnyitása. Az állomás megjelenéséhez, a Kezdőlapról történő belépéshez és a léptetéshez nincs azonosított műveleti sor.

| Művelet | Kezelő → egyező festési határ | A DB-tranzakció | Publikálás → festési határ | Mit igazol a mérőpont? |
|---|---:|---:|---:|---|
| 18. Célmező | 23,20 ms | — | — | A szerkesztési revízió eljutott a határ festéséig. |
| 19. Egyenes a (4, 7) cellára | 40,09 ms | 26,99 ms | 12,85 ms | A lapka mentése sikeres és a vetített cella a nézetben volt. |
| 20. Célmező | 17,31 ms | — | — | Új szerkesztési revízió jutott a határ festéséig. |
| 21. Egyenes az (5, 7) cellára | 35,99 ms | 22,65 ms | 13,21 ms | A második lapka mentése is sikeres. A nézetben két út szerepelt az adatok szerint. |
| 22. Debugpanel | 23,17 ms az első használható jelzésig | — | — | A panel útvonalát méri. |

A felengedéstől a festési határig a két lerakásnál 40,61 és 36,27 ms telt el. A teljes adatbázis-visszaolvasások száma nulla. Az egyező `world_boundary`, a `targetVisible: true` és a `visibleRoads: 2` a pályaállapotot és a kamera szerinti elhelyezkedést támasztja alá. A `WaterPage._worldPaintDetails` a látható cellák listáját és a modellben szereplő lapkát nézi. A színes útpixelekre és a fizikai megjelenésre ebből nincs eredmény. A számlálók az exportban nulla terepépítést mutatnak, és hiányzik a sikeres `assets/ready` esemény. Ez illeszkedik a helyzethez, amikor a rajz előkészítése hibára fut és a vezérlők tovább működnek. A telefonos export az asset hibakódját még nem rögzíti. [A jelenlegi láthatósági mérőpont](https://github.com/elizerpist/hajnal/blob/3b499eb99a1167488c50d0c87f94180ebe25bb4a/lib/features/milestones/presentation/water_page.dart#L61-L86)

### Miért hiányzik a rajz, és meddig jutott a javítás?

A [`3b499eb` natív futása](https://github.com/elizerpist/hajnal/actions/runs/47717397507) a v16-ról rátelepített pályán a mozi képi vezérlőjénél állt meg. A korábbi R03 vizsgálat a `PlatformAssetBundle` izolátumba küldött, nem küldhető `SynchronousFuture` cache-ét azonosította. A telefonon futott kód valóban `SvgAssetLoader(asset, assetBundle: _bundle)` objektumot ad a dekódernek. A `_loadForest` egyetlen sikeres előkészítési lépéshez köti a pálya egészét. Ha bármelyik megvárt erőforrás hibázik, az ág hibastátuszt kap, kezdeti betöltéskor a `ForestGround` el sem készül. A vezérlő és a pálya háttérrétege ettől még működhet. A csomagolt Android builden ismert eltérés és a telefonos adatok együtt a képbetöltési határhoz szűkítik a vizsgálatot. Az új exportból a konkrét kivétel nem olvasható ki. [SVG betöltése a tesztelt SHA-n](https://github.com/elizerpist/hajnal/blob/3b499eb99a1167488c50d0c87f94180ebe25bb4a/lib/features/milestones/presentation/forest_picture_catalog.dart#L45-L63) · [Előkészítés és hibastátusz](https://github.com/elizerpist/hajnal/blob/3b499eb99a1167488c50d0c87f94180ebe25bb4a/lib/features/milestones/presentation/water_board_view.dart#L208-L287) · [A renderer létrehozása](https://github.com/elizerpist/hajnal/blob/3b499eb99a1167488c50d0c87f94180ebe25bb4a/lib/features/milestones/presentation/water_board_view.dart#L982-L1004)

A [`20eae24` kódjavítás](https://github.com/elizerpist/hajnal/commit/20eae243df0abcc065048f9e3bcee59396f339bb) a bundle-ből a hívó oldalon olvas, a dekódernek SVG-szöveget ad. Ez a telefonos mintában futott APK-nál újabb. Az ezt tartalmazó [`d111c1f` futás](https://github.com/elizerpist/hajnal/actions/runs/47723105231) Flutter-ellenőrzése és aláírt jelöltje elkészült. A natív ellenőrzés az egyszeri `+1 lapka` művelet után a készletnél állt meg, a várt 2 helyett 1 volt. A hivatalos publikálási lépés kimaradt. A folytatás alapja az újabb betöltőkód. A `3b499eb` telefonos eredménye nem vonatkozik erre a jelöltre.

### Mit tudunk a Kezdőlapról való belépésről?

A késés a tulajdonos közvetlen megfigyelése. Ebben a felvételben nincs a Kezdőlap gombjától induló jelút. A 379 párosítatlan képkocka közül egy build-szakasz 842,13 ms volt. A raszterizálás p95-e 6,46 ms, maximuma 7,42 ms volt. A nyers keretidők a konkrét akció és a rajztartalom ismerete nélkül nem alkalmasak a belépési késés vagy az R02-höz mért gyorsulás meghatározására.

A kód új vizsgálati pontot ad. Hideg katalógusnál a `_loadForest` egy képkocka végét megvárva a UI-szálon hívja a `ForestBlockCache.prepare` metódust. A jelenlegi 9 lapka és 22 állomásrajz kiterjedését, forgatásait, szomszédság- és vízmaszkjait a kód szerint behelyettesítve 2480 sablonkulcs készül. Az építő poligonműveletet és kontúrmintavételt végez. Utána a közös kép-előkészítés akár 40 talaj- és part-SVG-t kér az egész katalógusból, a jelenet többi assetje mellett. Ez konkrét költség a hideg útvonalon. A telefonos részidejét a következő napló a Kezdőlap koppintásától méri. A cél a katalógusgeometria csomagoláskori előállítása és az első látható pályához szükséges assetek előresorolása. [Szinkron előkészítés és képigény](https://github.com/elizerpist/hajnal/blob/3b499eb99a1167488c50d0c87f94180ebe25bb4a/lib/features/milestones/presentation/water_board_view.dart#L187-L245) · [A sablonok előállítása](https://github.com/elizerpist/hajnal/blob/3b499eb99a1167488c50d0c87f94180ebe25bb4a/lib/features/milestones/presentation/forest_geometry.dart#L1053-L1155)

### Miért nő a log tétlenség közben?

A 8,345 másodperces export 414 015 karakter. Az öt műveleti összefoglaló mellett 1000 HUD-festés maradt meg és további 268 kiesett. Emellett 379 képkockasorhoz nincs művelet rendelve. A két eseménycsoport a formázott export több mint 85%-át adja. A globális képkocka-callback és a HUD festési eseményei rögzítés közben akkor is érkezhetnek, amikor a felhasználó nem ad új parancsot. Az R03 a teljes JSON előállítását igény szerinti exportba vitte át, a felvett események köre és a több másolási felület ettől megmaradt. [Képkocka-callback](https://github.com/elizerpist/hajnal/blob/3b499eb99a1167488c50d0c87f94180ebe25bb4a/lib/core/diagnostics/frame_timings.dart#L10-L43) · [HUD-puffer és határfestés](https://github.com/elizerpist/hajnal/blob/3b499eb99a1167488c50d0c87f94180ebe25bb4a/lib/features/milestones/application/board_diagnostics.dart#L93-L168) · [Fülek és export](https://github.com/elizerpist/hajnal/blob/3b499eb99a1167488c50d0c87f94180ebe25bb4a/lib/features/milestones/presentation/board_diagnostic_console.dart#L205-L252)

**Döntés.** Egy elfogadott gombnyomás egy összefoglalót kap. A sor a bemenetet, a ténylegesen végrehajtott állapotváltozást, az esetleges erőforrás-várást és az érintett lapka vagy állomás sikeresen beadott rajzát köti össze. Üresjáratban nincs új sor. Egy naplóterület jelenik meg egy vágólapgombbal. A címke vagy a vízháttér önmagában soha nem jelenti azt, hogy az állomás megjelent. A jelölt technikai és telefonos eredményét az [R04 javítási terv](HAJNAL_MAP_R04_JAVITASI_TERV.md) alapján kell felvenni. A jelen bejegyzés a diagnózist és a tervet rögzíti.

## 2026. december 7. – Az R04 előkészítése

A helyi agent beszámolója szerint a `.worktrees/erdo-v6` munkafában a `feat/map-r04` ág a [`5da4ed8` tervcommiton](https://github.com/elizerpist/hajnal/commit/5da4ed855aecaf802977c4d2f6dccd7e875b07e0) állt. Elkészült az `evidence/r04-acceptance.md` jegyzék és a korábbi Android-próba vizsgálata. Az agent a csomag becsült mérete miatt az alkalmazáskód módosítása előtt megállt. Ehhez a kísérlethez teszt, R04 alkalmazáscommit és aláírt APK nem készült. A folytatás ugyanebből a munkafából, a meglevő jegyzék alapján kezdődik, az alkalmazáskód megvalósításával. [Pontosított R04 terv](HAJNAL_MAP_R04_JAVITASI_TERV.md)

A [korábbi Android-futás](https://github.com/elizerpist/hajnal/actions/runs/47723105231) lementett bizonyítékában a készlet 1 maradt a várt 2 helyett. A koppintás előtti fában a megtalált elem a beszámoló szerint `enabled=true`, `clickable=false`. A próbában a kereső előbb a feliratra talál, és a kattintási akciót nem ellenőrzi. Ezért a jelzés akár egy gyermekfelirat állapota is lehet. A következő ellenőrzés az egyszeri koppintást a tényleges gombhoz, majd a vezérlőhöz és a kiválasztott típus készletváltozásához köti. [Kereső](https://github.com/elizerpist/hajnal/blob/5da4ed855aecaf802977c4d2f6dccd7e875b07e0/android/app/src/androidTest/kotlin/hu/elizerpist/hajnal/StarterSmokeTest.kt#L562-L587) · [Készletparancs](https://github.com/elizerpist/hajnal/blob/5da4ed855aecaf802977c4d2f6dccd7e875b07e0/lib/features/milestones/application/water_controller.dart#L545-L562)

## 2026. december 7. – R04 jelölt

A R03 telefonos hibájához kapcsolódó feltevés az volt, hogy a teljes jelenetet egyetlen sikertelen asset-előkészítés megakasztja. Az R04 a `20eae24` SVG-szöveges dekódolási javítására épít: a látható pálya útjai és állomásai külön előkészülhetnek, a hibás kiegészítő erőforrás azonosítható és újrapróbálható. A megosztott kamera és a mentett világ írási útja megmaradt. A festő csak akkor jelenti az adott út vagy állomás rajzát, ha a megfelelő kép tényleges `draw` hívása sikerült, a jelzés pedig az aktuális célhoz és revízióhoz tartozik.

A katalógus korábban futásidőben létrehozott 2480 cellasablonját a csomag készítése előtt állítjuk elő. Az artworkönként indexelt adatok közül a látható pálya és közvetlen szomszédsága igényel betöltést; a csomag ellenőrzése a katalógus és a generátor ujjlenyomatát is vizsgálja. A belépés naplósora a kezdőlapi érintéstől külön mutatja az első használható felületet és az első beadott tartalmas rajzot. A Térképnapló egy lista és egy másoló gomb; legfeljebb 32 lezárt műveletet, legfeljebb 8 KiB UTF-8 szöveget ad át, és tétlenségben nem gyárt új sorokat.

A helyi technikai ellenőrzésben a 31 generált adatfájl kétszeri előállításának SHA-256-a fájlonként egyezett. A tényleges útpixelek és a festő által beadott állomás- és útrajz Basic/Extended, 2D/3D nézetben is megfeleltek; a 2D és 3D állomásképet, valamint az egy másolós naplóablakot képen is ellenőriztem. Függő kártyakép mellett az újonnan látható állomás tényleges rajzjelzése megérkezett. A hibás asset újrapróbálása, a megszakított betöltés utáni újranyitás, a hideg/meleg betöltés és a kameránál megtartott geometria célzott tesztjei átmentek. Az architektúra- és mérföldkőfuttatás 595 sikeres próbát adott; egy régi Kertmozi-teszt az első képkockára elvárt kártyadekódolás miatt elbukott. A független képkészültséghez igazított teszt ezt követően mindkét mérettel sikerült. A teljes `flutter analyze` tiszta; a generált adatbáziskód és a 18-as séma változatlan. A teljes végleges CI és a csomagolt Android assetút próbája a GitHub-futásban következik.

Az első R04 alkalmazáscommit SHA-ja `7e8125f6589609ac424763f9f7f404c45afb618e`. Az [ehhez tartozó Actions-futás](https://github.com/elizerpist/hajnal/actions/runs/47803923702) teljes `verify` feladata sikeres: a Flutter-elemzés tiszta, 949 teszt átment, a generált adatbáziskód és a séma ellenőrzése is sikerült. Az aláírt jelölt elkészült, a natív ellenőrzés azonban később elbukott, így ez a jelölt nem átadott.

Az emulátorban a tényleges `+1 lapka` vezérlő egyszeri koppintása az Egyenes készletét tartósan 1-ről 2-re növelte; a tranzakció és az állomás sikeresen beadott rajza is szerepelt az egygombos naplóban. Az adott futásban a belépés használható felülete 12,226 ms, első tartalmas rajza 192,463 ms, a Kilátó lerakásától a rajz beadásáig 68,802 ms volt. Ezek emulátoros mérési pontok, nem telefonos vagy fizikai kijelzőidők. A teszt ezt követően olyan „választható útvég” szemantikai címkét keresett, amely a kiválasztás miatt már „előnézet” volt; a mentett lapka próbájáig emiatt nem jutott el. A következő jelölt tesztje elfogadja az ugyanazon célon már megnyitott előnézetet, és csak akkor koppint a célmezőre, ha az még választható. A `d111c1f` korábbi készlethibájának konkrét oka ettől még nem bizonyított. Bizonyíték: [készlet és Térképnapló](../../../evidence/r04-candidate-7e8125f/water-increment.txt), [a cél előnézeti szemantikája](../../../evidence/r04-candidate-7e8125f/failure-ui.xml), [képernyőkép](../../../evidence/r04-candidate-7e8125f/failure.png), [natív hibanapló](../../../evidence/r04-candidate-7e8125f/upgrade-after.log).

A natív `+1 lapka` átvételi út a tényleges kattintható vezérlőt, a választott típust és az adatbázis-változást együtt vizsgálja; a korábbi hiba okát enélkül nem tekintjük bizonyítottnak. A fizikai teszt a tulajdonos visszajelzésére vár.

## 2026. december 10. – Alkony: klasszikus alapmérés és jelölt

A kiinduló telefonos R04-minta a `92c634181057ee912954422b25dac54be18e9b48` alkalmazásból származott: hat út beadásáig 125,739–358,195 ms, három állomásnál 560,823 / 647,380 / 843,627 ms telt el. A hat út adatbázis-tranzakciója 19,882–43,265 ms volt. A sorokhoz nem tartozott terhelés- vagy láthatóelemszám; ebből a növekedés oka nem dönthető el. A beadás nem képernyőn történő fizikai megjelenés.

A régi grafikával, a szűrés beépítése **előtt** futtatott determinisztikus Flutter-widgetes próba 0/20/50 utat, nulla vagy két állomást és azonos méretű 2D/3D kamerát használt. Az öt meleg festés mediánja és tartománya ezredmásodpercben:

| Vetítés | Utak | Állomás nélkül | Két állomással |
| --- | ---: | ---: | ---: |
| 2D | 0 | 0,121 (0,085–1,187) | 0,785 (0,591–3,493) |
| 2D | 20 | 0,636 (0,558–1,013) | 1,873 (0,667–7,017) |
| 2D | 50 | 3,487 (2,347–7,472) | 0,865 (0,665–1,275) |
| 3D | 0 | 0,080 (0,072–0,110) | 2,720 (1,664–11,848) |
| 3D | 20 | 16,570 (9,444–57,658) | 7,284 (2,554–10,976) |
| 3D | 50 | 19,609 (12,276–41,994) | 16,621 (7,430–27,968) |

A külön párok kamerája és látható útjainak száma azonos volt: 2D-ben 24, 3D-ben 31 út, plusz két állomás. A 2D pár 26/42 elemet járt be és 0/16 képernyőn kívülit is beadott; festésének mediánja 0,850/0,706 ms. A 3D pár 33/48 elemet járt be és 0/13 képernyőn kívülit is beadott; mediánja 5,638/12,681 ms, tartománya 5,487–11,272/7,501–32,088 ms. A távoli utak a terep szomszédságát is módosították, ezért a látható képpontok teljes azonossága nem állítható. A szóró 2D eredmény ellenbizonyíték arra, hogy e mintából önmagában általános CPU-szűk keresztmetszetet vagy telefonos gyorsulást lehessen levezetni.

A H1 annyiban igazolódott, hogy a festő ténylegesen adott be képernyőn kívüli elemeket. Ezért a meglevő világgeometrián és kamera-lefedettségen alapuló, rajz/szűrőréteg előtti, ráhagyásos indexelt szűrés került be, a sorrend és a többcellás állomás metszése megmarad. A 2D 50 utas párban az elemek bejárása 42-ről 26-ra, a kívül beadottaké 16-ról 0-ra csökkent; 3D-ben 48-ról 42-re és 13-ról 9-re, a konzervatív ráhagyás miatt. Ez nem igazolja a teljes telefonos késés okát. A pontos minták: [előtte](../../../evidence/alkony-classic-baseline.log), [utána](../../../evidence/alkony-classic-filtered.log).

A H2 vizsgálatára a tényleges csomagolt klasszikus út- és állomás-SVG helyi kép-cache-ét külön öt hideg és öt meleg előkészítésben mértük. Az első hideg dekódolások jelentősen hosszabbak voltak, a meleg cache-találatnál nem volt újraolvasás vagy dekódolás. Az izolált cache-mérés nem egy azonos viewporton végzett teljes hideg/meleg koppintássor, ezért az alkalmazásszintű H2 nem eldöntött. A H3 UI/raszter képkockái nincsenek bizonyíthatóan a művelethez párosítva, így H3 **ismeretlen**. [Cache-mérés](../../../evidence/alkony-cache-measurement.log)

Az eseményvezérelt Térképnapló csak valódi állomás- és útlerakást követ; a műveletet, revíziót, típust, témát, kamerát, tranzakciót, geometria- és cache-állapotot, képfelkészítést és a ténylegesen beadott célassetet kapcsolja össze. Sikertelen vagy be nem fejezett művelet nem kap sikeres rajzjelzést; tétlenségben nincs új műveleti sor. A Régi/Alkony kapcsoló alapértelmezése Régi, a választás megjelenítési állapot; a régi assetek, mentési séma és geometriaforrás változatlan. Az Alkony a saját SVG-ket és bélyegképeket, statikus vizet és a meglevő partélekből számolt vastagabb partfalat használja. A lassú vagy sikertelen váltás alatt a korábbi pálya látható marad.

A teljes képernyős, azonos állapotú és kamerájú [2D Régi](../../../evidence/alkony-ab/2d-regi.png) / [2D Alkony](../../../evidence/alkony-ab/2d-alkony.png) és [3D Régi](../../../evidence/alkony-ab/3d-regi.png) / [3D Alkony](../../../evidence/alkony-ab/3d-alkony.png) widgetteszt-képek a tényleges renderből készültek; a 3D-s képen összekötött Kilátó és Léghajókikötő, valamint célmezők szerepelnek. A képek nem telefonos átvételi eredmények.

Az összevont helyi Flutter-futtatás 109 próbája és a teljes statikus elemzés sikeres; a végső A/B képeket készítő öt külön widgetpróba is sikerült. A releváns architektúra-, régi útillesztési, reward-kép-, állomás- és kamera/shell-próbák az összevont futásban szerepelnek. [Összevont napló](../../../evidence/alkony-consolidated.log) · [Példa a tényleges felületi nyomra](../../../evidence/alkony-ui-trace.log).

Az első fejlesztői [Actions-ellenőrzés](https://github.com/elizerpist/hajnal/actions/runs/48502932374) commitjához tartozó helyi CI-formátumellenőrzés egy új cache-teszt formázását kifogásolta. A következő, csak tesztformázást érintő commit után mind a 423 ellenőrzött Dart-fájl megfelel, és az érintett cache-próba ismét sikeres. A produkciós kód az előző commithoz képest nem változott.

A `7d14af339209ef741d6a8e4545acb4e36cb533a2` [teljes GitHub-ellenőrzése](https://github.com/elizerpist/hajnal/actions/runs/48503363344) 974 sikeres és négy sikertelen Flutter-próbát adott. A kompakt mód új vezérlősora egy lapkaválasztót, a teljes képernyős sor a kompakt mód gombját tolta a látható területen kívül; két régi diagnosztikai próba pedig a tervvel már ellentétes belépés-, pásztázás- és zoomsorokat várta. A négy hiba helyben reprodukálható. A javítás a kompakt sort vízszintesen görgethetővé, a teljes képernyős kapcsolót keskenyebbé teszi, a két érintett próbában pedig a tényleges lerakást továbbra is ellenőrzi és az oda nem tartozó naplósorok hiányát várja.

A négy GitHubon hibás esetet is tartalmazó javítás utáni célzott futás 15 próbája sikeres, a kamera-, állomás- és nagyított szöveges korábbi helyi mátrix is átment. A végleges elrendezésen külön 91 architektúra-, katalógus-, napló-, culling- és tényleges útpixeles regresszió sikeres; a teljes Dart-formátumellenőrzés és az érintett fájlok elemzése tiszta. Az A/B képek a módosított vezérlősorral, betöltött bélyegképekkel készültek. [CI utáni célzott próba](../../../evidence/alkony-post-ci-verification.log) · [Összevont regresszió](../../../evidence/alkony-postfix-regression.log).

A javított alkalmazáscommit `7ee5a6922b511ad9118c827a47bfa2dcb419cf1a` [végső GitHub-ellenőrzése](https://github.com/elizerpist/hajnal/actions/runs/48507386899) sikeres: 978 Flutter-próba, tiszta statikus elemzés, 423 formázott Dart-fájl, a 2480 csomagolt terepsablon és a v18-as adatbázisséma ellenőrzése átment. A `workflow_dispatch` eseményen a `build-human`, `human-apk` és `publish-reviewed` kimaradt: a workflow feltétele `github.event_name == 'push' && github.ref == 'refs/heads/build/starter'`. Ehhez a SHA-hoz nem jött létre aláírt HUMAN-jelölt, ezért APK-hash, rátelepítési és fizikai átvételi eredmény nincs. A terv tiltja a kiadási feltétel megkerülését.

A jelölt Git-commitja a jelen naplóbejegyzést tartalmazó commit; a részletes ellenőrzési státusz az [átvételi jegyzékben](../../../evidence/alkony-acceptance.md) szerepel. Aláírt, rátelepíthető HUMAN és fizikai átvétel csak az engedélyezett kiadási kapu teljesülése után állítható.

## 2026. december 10. – Alkony II grafika és illesztés

Az átadott artwork és dokumentáció alapja az érintetlen `5dc4621350af26c92429ff2550c28b9c488dd755`; az alkalmazásváltozás a jelen bejegyzést tartalmazó helyi commitban van. A tulajdonos korábbi képén látott Holdstég-rács azonosításához ugyanaz a 3×3-as állomás, két csatlakozó út és kamera szolgált kontrollként. Az állomás egyetlen teljes SVG-jének produkciós dekódolásán és belső élmintáin nem mutatkozott izolált átlátszó pixelsor. A beágyazott kép ténylegesen hozzáadott képpontokat a vektorokhoz. A 3×3-as állomás alatt az SVG-t külön elhagyva, azonos geometriával és kamerával a megtartott terep fragmentumainak korábbi antialiasolt kitöltése viszont újra előállította a belső cellavarratokat; az Alkony alapkitöltésének közös élén a vízszín ezek után nem keveredik be. [Nyers előtte](../../../evidence/alkony-ii/holdsteg-land-aa-before.png) · [nyers utána](../../../evidence/alkony-ii/holdsteg-land-after.png) · [nagyítás](../../../evidence/alkony-ii/holdsteg-cellavarrat-nagyitva.png) · [a teljes SVG](../../../evidence/alkony-ii/holdsteg-svg.png).

A két SVG egymás melletti izolált rajzában, terep nélkül is megjelent az út–út és út–állomás közös élének sötét csíkja: az egyik út–út mintában a tiszta `(255, 215, 141)` útszín az élen `(223, 184, 127)` lett. A hiba tehát külön SVG-k antialiasolt összerajzolásából is ered. A javítás a katalógusban meglévő portokat olvassa ki; kizárólag két egyező, betöltött földút-port kap közös, kivágott alátöltést. A Basic és Extended útszín külön megmarad. A hiányzó út, az előnézet és a Holdstég keleti, víz feletti fa kapuja nem kap földút-alátöltést. [Nyers izolált kontroll](../../../evidence/alkony-ii/svg-only-joined.png) · [jelölt cellahatárok és portok](../../../evidence/alkony-ii/2d-illesztes-jelolve.png) · [előtte/utána portkivágás](../../../evidence/alkony-ii/portok-nagyitva.png).

A 3D partfalon külön rés oka az volt, hogy egy oldalirányú nyitott partél vetített kifelé mutató normáljának függőleges része pontosan nulla volt, ezért a festő nem rajzolta a két szomszédos szakasz között. Alkonyban a valódi oldalélek is bekerülnek, a Basic és Extended partfal ugyanazt a lilás átmenetet, sötétebb alsó sávot és szabálytalan repedéseket használja. A felszín és a meglévő partél-geometria nem változott. [Partfalrészlet](../../../evidence/alkony-ii/3d-wall-wide.png) · [korábbi rés nagyítva](../../../evidence/alkony-ii/3d-wall-crop.png) · [javított részlet](../../../evidence/alkony-ii/3d-partfal-javitott-nagyitva.png).

Az összevont Ubuntu/proot ellenőrzésben a teljes `flutter analyze` tiszta és 141 teszt sikeres, a belsővarrat-kontrollal együtt. A 96 kombináció a három állomás 2×2 és 3×3 méretét, Basic/Extended utat, 2D/3D-t, 1×/2× DPR-t és 1×/1,17× zoomot fogja át. A kilenc Extended és három Basic út négy-négy forgatásának kapupixelei, 84 SVG dekódolása, a 77 beágyazott képet használó SVG tényleges képi hozzájárulása és 33 preview is ellenőrzött. Az alfa és a belső élek vizsgálata mintapontokra épül. A Régi mód két korábbi alkalmazásképe a mostani képekkel bájtról bájtra egyezik. [Ellenőrzési napló](../../../evidence/alkony-ii-consolidated.log) · [átvételi jegyzék](../../../evidence/alkony-ii-acceptance.md) · [2D Régi](../../../evidence/alkony-ii/app-ab/2d-regi.png) / [Alkony II](../../../evidence/alkony-ii/app-ab/2d-alkony.png) · [3D Régi](../../../evidence/alkony-ii/app-ab/3d-regi.png) / [Alkony II](../../../evidence/alkony-ii/app-ab/3d-alkony.png).

A Régi artwork, mentési út, pályageometria, naplózás, culling és betöltési policy nem módosult. A helyi képek és widgetpróbák nem jelentik a fizikai telefonos átvételt.

Utólagos HUMAN-build: a `7c6fb30c923d239dba249768be1b46abd223fbdc` jelölt verify kapuja elavult ujjlenyomatú generált erdősablonokon megállt (Actions 48540164919). A hivatalos generátor frissítette a 31 archívum forrás-ujjlenyomatát; a fejlécek többi része és a teljes geometriai adattartalom bájtról bájtra változatlan, a 2480 bejegyzést vizsgáló frissességellenőrzés átment. A módosítás nem rajzolja át az asseteket, és nem változtat pályageometriát.

## 2026. december 10. – Ösvény: célzott lagkör, mérős HUMAN-jelölt

Alap: `63ee2f9610516f5ac19112e2e62a657bb784eaa6`, a telefonon tesztelt verzió. A `build/starter` távoli HEAD-je a kezdéskor is ez volt. A `.worktrees/alkony-map` munkafa `ca09fa30c3ac847b94b348044a1bc325ca3fede6` alapján félkész grafikai változásokat tartalmazott; érintetlen maradt. Nem találtam külön kész, ellenőrzött új grafikai commitot. Új, kezdetben tiszta munkafa: `.worktrees/osveny-lag`, ág: `feat/osveny-lag-20261210`. A korábbi körből csak a `ca09fa3` releváns lagterve és telefonos journalrésze szolgált bemenetként. A teljes alkalmazásjelölt SHA-ja és a HUMAN-átadás adatai az átadási kiegészítésben szerepelnek.

A H1 kérdése az ismétlődő, változatlan lefedettségű scene-előkészítés volt; H2 a frame-várás/egyéb UI-munka/asset/raster szakasz. Az ismert telefonos leglassabb lerakás 273,339 ms, DB 30,748 ms, festés 6,715 ms; a korábbi 22,5 ms-os festőpróba ezt nem magyarázza meg. Ezeket nem kevertem a mostani helyi mintákba. A mérésben nincs személyes telefonadat.

A meglévő `BoardDiagnostics` kapott kézzel indított, automatikusan legfeljebb 20 másodperces ablakot. Alapállapotban nincs automatikus felvétel, tétlen állapotban nem keletkezik műveletsor. A Térképnapló egy start/stop vezérlőt, a meglévő görgethető listát és az egyetlen „Másolás a vágólapra” gombot használja; a szöveg továbbra is legfeljebb 32 lezárt művelet és 8 KiB. Műveletazonosító és world/camera revízió mellett külön látszik a pointer/handler, publikálás→első megfelelő frame, visibility-találat/hiány, scene, persistent, geometria-cache, asset- és template-kérés, retained-képek, DB, publish→notify, festés és a tényleges draw-submit. A frame-felvétel és a board-előkészítés közötti rés is külön adat. A hiányzó szakasz kérdőjel vagy „hiányzik” jelzés, nem feltételezett siker. A háttérben futó katalóguskérés külön jelzés: attól még lehet sikeres, kész képekből történő rajz. A draw és az utána érkező callback ideje különbözik.

Az egyetlen recorder gazdája az application rétegben maradt. A UI csak intentet ad; a route indítja/leállítja a meglévő frame-adaptert. A renderer csak mérési pontokat kapott. A mentési út, kamera, geometria, cache-kulcs, culling, assetek, függőségek, workflow és aláírási kapuk változatlanok. A pointert elfogadó recorder önmagát felülíró hibáját a kamerakontroll reprodukálta és regressziós teszt védi. A korábbi készlet- és állomásnapló tanúi kézi ablakban megmaradtak; a natív smoke-hám a valódi új startgombot nyomja meg a meglévő DB-, készlet- és rajzassertjei előtt. Nem lett törölt vagy fellazított elfogadási assert.

Környezet: Ubuntu proot, Android ARM64, Flutter 3.41.4 / Dart 3.11.1 debug szoftveres widget-engine; 412×892 dp, DPR1. ADB-eszköz nincs; nem vártam rá. Fixture: `osveny-v1`, seed 466, azonos négy 1×1-es állomás, 8 vagy 50 straight_meadow út, Régi/Extended/3D/fullscreen, 1× vagy 2× induló zoom. A tényleges léptetés-, zoom- és Lerakás-gombot nyomó körökben konfigurációnként és műveletenként 10 meleg ismétlés történt. A (11,7) lerakás és készlet memóriabeli SQLite-ban, mérésen kívül áll vissza. Külön kontroll a dx=0,000001 kameramozgás változatlan cellalistával és a dx=1 mozgatás eltérővel; a változatlan világ és cellalista a kétcellás szomszédságot is megtartja. A kontroll közvetlen kamera-beállítás, nem valódi pointer-késésmérés.

Körönként **120 gombművelet + 80 kamerakontroll**, majd ugyanazzal a renderelővel ugyanennyi megerősítő ismétlés: összesen **400 sikeres draw-submit**. A két végleges futás külön-külön 8/8 tesztje zöld. Lerakási mediánok ms-ban (előtte/ismétlés; ez nem optimalizálás utáni mérés):

| Út | Zoom | n | Koppintás→draw | DB | Scene |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 8 | 1 | 10/10 | 111.847/140.064 | 6.646/10.307 | 0.098/0.090 |
| 8 | 2 | 10/10 | 76.492/84.853 | 6.359/5.873 | 0.089/0.078 |
| 50 | 1 | 10/10 | 79.820/76.155 | 5.606/7.678 | 0.189/0.173 |
| 50 | 2 | 10/10 | 66.448/73.424 | 5.147/4.925 | 0.175/0.140 |

A többi művelet mediánja, p95-je, az összes szakasz és cache-találat a [teljes mérési jegyzékben](../../../evidence/osveny-lag/README.md) és [gépi összesítésben](../../../evidence/osveny-lag/summary.json) van. A változatlan lefedettségű scene-mediánok mindkét körben jóval 1 ms alatt maradtak. A scene ismétlődése látszik, de fő okként nem erősödött meg. A nagyobb helyi rés a frame_capture és board_prepare között van; a debug widgethám/proot/JIT mellett ennek telefonos oka nem dönthető el. A szakaszok egymásba ágyazódnak, időiket tilos összeadni. A meleg gombkontrollok mind a 240 mintájánál minden megkísérelt kép beadásra került. UI/raster mintaszám helyben **0**, telefonos engine-idő nincs. Az APK az ablak engine-mintáit külön, „unpaired” medián/p95 és tényleges mintaszám mellett közli; a 240 elemű pufferből kihullott mintákat külön számolja. Ez nem frame-drop mérés és nem bizonyít művelethez párosítást.

**Döntés: nincs optimalizálási próbálkozás vagy bent hagyott cache-javítás.** Nem volt bizonyított, körülhatárolt telefonos ok és reprodukálható nyereség. A scene/retained irány ebben a körben lezárt; a frame→board rés, a tényleges telefonos ütemezés és UI/raster továbbra is nyitott. A diagnózis és a javítási döntés a 13:19:42 UTC-kor indított, legkésőbb 14:19:42 UTC-ig tartó kereten belül lezárult; új mérési irány vagy renderrefaktor nem indul.

Megosztható nyers adat: [gombok előtte](../../../evidence/osveny-lag/baseline.json), [gombok ismétlés](../../../evidence/osveny-lag/confirmation.json), [lefedettség előtte](../../../evidence/osveny-lag/baseline-coverage.json), [lefedettség ismétlés](../../../evidence/osveny-lag/confirmation-coverage.json). Az [összesítő script](../../../scripts/summarize_osveny_lag.py) beépített önellenőrzéssel újrafuttatható. A korai sikertelen hámpróbák helyi naplói és az előző grafikai kör bizonyítékai megmaradtak. A nyers helyi adatok nem fizikai telefonos elfogadási bizonyítékok.

Telefonon pontosan ezt kell megnyomni:

1. Mérföldkövek → **Régi**, **Extended**, **3D** → **Teljes képernyős térkép**. Várd meg a pályát. A saját mentésed marad használatban.
2. **Diagnosztikai terminál** → **20 mp mérés indítása** → **Bezárás**.
3. Egy ablakban egy műveletfajtát próbálj néhányszor: **Nézet jobbra/balra**, vagy **Nagyítás/Kicsinyítés**, vagy egy engedélyezett célmező és **Lerakás**. A lerakás rendes játékállapot-változás, a mérés nem állítja vissza a mentést.
4. Legfeljebb 20 mp után újra **Diagnosztikai terminál** → **Másolás a vágólapra**. Ha még fut, a **Mérés leállítása** is lezárja. Következő műveletfajtához új ablakot indíts; az új ablak törli az előző mérési listát, ezért előbb másold ki. Tétlenül nem kell logot gyűjteni.

Fizikai elfogadás: **a tulajdonos tesztjére és logjára vár**. Az aláírt mérős APK átadását nem tartja fel az, hogy a lag oka helyben nyitva maradt. A végleges helyi ellenőrzés: [106/106 célzott regressziós és boundary-teszt](../../../evidence/osveny-regression-final.log), külön 2×8 mérési teszt, [tiszta teljes analyze](../../../evidence/osveny-analyze-final.log), 433 fájl formátumellenőrzése és 2480 sablonbejegyzés frissessége rendben. A 2D/3D pixel-, port-, út-, célpont- és asset-hibakontrollok sikeresek; a [valós betűs konzolkép](../../../evidence/osveny-lag/console-console.png) ellenőrzött. A natív Android-próbák helyben ADB nélkül nem futottak, a rendes HUMAN-kapu feladatai maradtak. A build/telepíthetőség végleges adatai az átadási kiegészítésben következnek.

## A következő bejegyzés

1. Új javítás vagy implementációs prompt előtt olvasd el a teljes előzményt. Nevezd meg, melyik korábbi hipotézishez kapcsolódik a feladat, és milyen új bizonyíték vagy eltérő mechanizmus indokolja a következő próbát. Változatlan hipotézis és azonos eredmény esetén zárd le azt a kísérleti irányt.
2. Új jelöltnél a dátumhoz és alkalmazás-SHA-hoz rögzítsd a hipotézist, a tényleges kódváltozást és az összevont technikai ellenőrzés eredményét. A jelölt átadásakor a telefonos átvétel státusza **visszajelzésre vár**. Egy újabb mérésre várás ne tartsa fel az APK átadását.
3. A fizikai tesztet a tulajdonos végzi, és ő küldi a logot. Amikor megérkezik, ehhez a bejegyzéshez írd hozzá a műveleteket és időket, a telefonon észlelt tüneteket, a képi bizonyítékot, az eredményt és a nyitva maradt kérdést. A korábbi méréseket és sikertelen próbákat őrizd meg. Az egymást követő verziók így később is visszakereshetők.

## 2026. december 10. – Alkony III, visszamérés a telefonról

- Telefonos alap: `afe7caccf9cee652151732fc7fbf370d3afa5ab1`. A screenshoton a Viharkertész–Kilátó közti meglévő száraz földhíd világos; az útlapkákon kivehető az önálló festett fűfolt és az egyszerű lila partfal. A földhíd megtartandó. Az app forrása a száraz fragmentumokat továbbra is `palette['meadow']` színnel rakja le, az eredeti SVG külön festett felszínt, a partfestő színsávokat használ. Az Alkony III anyagcommit elkészíti a periodikus közös füvet és a tényleges sziklafal-textúrát; a 33 kompozíciós overlay a tesztelt SHA változatlan forrásaival kompatibilis. A Basic maszk az eredeti száraz kontúr. Az anyagpróba nem appkép vagy fizikai elfogadás.
- Öt érvényes lerakási jelentés, Alkony Extended 3D fullscreen, 0,5×, 196 látható cella. Állomás: 352/417 ms target-draw jelentésig, ebből 104/137 ms teljes tranzakció, külön 43/46 ms assetvárás. Út: 85–220 ms. A tranzakcióban lehetséges CPU-költség (`cinemaCandidates`, `_refreshReachability`) és adatbázis-munka egybe van mérve. Önállóan a láthatóságszűrés, festés vagy DB-I/O mint egyetlen ok nem igazolt.
- A telefonos export csak lerakási sorokat tartalmaz, a kézi lagmód fejléce és zoom/pan sorok hiányoznak. A kamera okát ez nem dönti el. A következő döntés: állomás tranzakciójának szétbontása és egy ok szerinti javítás; kamera először a már meglévő korrekt exporttal. A részletes integrációs/tesztterv: [Alkony III talaj és lag](HAJNAL_ALKONY_III_TALAJ_ES_LAG_PROMPT.md). Fizikai elfogadás: PENDING, USER ONLY.


## 2026-12-10 – Alkony III A: közös világanyag és tényleges appillesztés

Alap: `65fcda426720dde4bceabeb21dd28f748b9319fe` (`origin/design/hajnal-alkony-iii`), tiszta új `.worktrees/alkony-iii`, `feat/alkony-iii`. A korábbi félkész surface-lag, Ösvény és R04 munkafák, valamint a korábbi evidence változatlanul megmaradtak. Ez a bejegyzés a külön grafikai commit része; az állomástranzakció mérési változása a következő külön commitba kerül. Fizikai elfogadás: **PENDING, USER ONLY**.

A tényleges lerakott talaj a composition map 33 fedő SVG-jét és az egyetlen `terrain_grass_v3.webp` világanyagát használja: retained fragmentum, block/fallback, Basic maszk, állomásközi meglévő földhíd és legacy Kertmozi 1/2. A lokális fragmentum-origin kompenzált, a fű nem fordul a road SVG-vel. A régi festett ovális SVG-alap nem kerül a kész Alkony-rétegbe. A ForestPictureCatalog atomikusan készíti elő a két anyagot és a maszkot; a motor erőforrás-handle-jeit a közös core-adapterek birtokolják és felszabadítják. Hibás anyag esetén nincs részleges publikáció, és a következő kérés újrapróbálható.

A külső 2D perem / teljes 3D fal a megadott `coast_rock_v3.webp` anyagot kapta, egy batch meshben. UV-ja a teljes tartós világkontúr hosszából készül a láthatósági szűrés és kamera előtt. A teljes part a meglévő ForestBlockCache egy külön példányának származtatott eredménye; kamera és preview nem változtatja az UV-origint és nem építi újra ezt a partot. A hideg UI témaváltás a képen kívüli, eltérő állomássablont is előkészíti a publikálás előtt. Nincs képkockánkénti asset-dekód, per-lapka saveLayer vagy CPU pixelmunka.

A Kertmozi 1/2 váll kizárólag két egymással szemben álló, kész földkapunál épül. A két valódi száraz keresztmetszet szélessége külön adja a trapéz két végét. A 2×2 nyugati kapujának beljebb kezdődő földjét a mozimaszkon belüli keresztmetszet éri el; üres cél, pár nélküli kapu és timber-víz nem kap kiterjesztést. A mozi előtér/vászon/film és a portok, mentés, szabályok és kamera nem változtak.

Bizonyíték: [appképek és 36 kivágás jegyzéke](../../../evidence/alkony-iii/README.md), 12 Basic/Extended × 2D/3D × Kertmozi 1/2/3 jelenet. A 12 Régi/Alkony pár azonos kamerájú; 180 díszmentes állomás/földhíd/útváll világpont az ugyanott mintázott független világanyag értékével egyezik (RGBA eltérés ≤2). A 12 Régi→Alkony→Régi kör pixelazonos; a [korábban commitolt Régi 2D/3D baseline összevetése](../../../evidence/alkony-iii/classic-baseline.json) is pixelazonos. Ezek app-renderképek szoftveres Flutter-környezetből, nem telefonos elfogadás vagy asset-előnézetek.

Célzott kontrollok: 32 páros/nem páros moziváll-eset; meglévő állomásföldhíd és belső part hiánya; fű átlátszatlansága és fragmentum-origin invariancia; kamerafeltárás + preview/forgatás ugyanazzal a teljes parttal; hideg tényleges UI témaváltás; korábbi Holdstég/port DPR/zoom/vetítés mátrix. A közös parser publikus neve miatt regenerált 31 csomagolt sablon geometriai payloadja SHA-256 szerint azonos: [nyers jegyzék](../../../evidence/alkony-iii/template-payloads.json), 2480 bejegyzés. A kamera/érintés, revision-store, hibás mellékasset melletti részleges SVG-betöltés és geometria regressziós csomag 48 tesztje zöld. A végső teljes helyi és online ellenőrzés az A+B jelöltre következik.


## 2026-12-10 – Alkony III B: állomástranzakció és érvényes kézi export

Alap: `65fcda426720dde4bceabeb21dd28f748b9319fe`; külön kész grafikai commit: `6f26fc0f54e0a37bbeeefdc9916207cee2d05fe7`. Ez a bejegyzés a külön mérési commit része; a pontos HUMAN build SHA és APK-átadási adatok az alábbi átadási záradékba kerülnek. A diagnózis és az egyetlen gyorsítási próba 18:55 UTC-kor indult; a próbát a paritáshiba után visszavontam, további optimalizálási kísérlet nem történt. Fizikai elfogadás: **PENDING, USER ONLY**.

A meglévő BoardDiagnostics 20 mp-os, kézzel indított rögzítője kapott műveletazonosítós szakaszokat: controller-queue → SQLite-tranzakcióba belépés → command read/snapshot → preview/target validálás → candidate CPU → station write → reachability CPU → reachability/reward writes → revision write → commit tail → state publication → következő frame → célzott állomás rajzbeadás. A read/snapshot tartalmazza a sorokból készített állapot CPU-munkáját is; a teljes tranzakció nem lett adatbázis-I/O-nak átnevezve. A commit tail await/SQLite-befejezés, memóriabeli SQLite-nál nem lemezes fsync-mérés.

Két tényleges mérési/exporthiba javult. (1) Az állomásművelet korábban kimaradt a lagmód részletes sorából. (2) A már futó asset-loader egy korábbi művelethez vagy a mérés előtti állapothoz kötötte a sablonmérést; most előkészítési iterációnként kapja a megfelelő op/capture azonosítót. A végső hideg állomásnál a sablon és dekód szakasz is szerepel. Emellett az utolsó cache-találat elfedhette a művelet korábbi drága surface/retained előkészítését: a sor ezeket műveletenként összesíti, hit/miss számmal és tényleges létrehozásszámmal. Ezt külön piros→zöld regressziós teszt reprodukálja. A szakaszok egymásba ágyazottak; az időket **nem szabad összeadni**. Nincs második logger, háttérmérés vagy tétlen új sor; a 20 mp / 32 lezárt művelet / 8 KiB korlát és az egyetlen másoló gomb megmaradt.

Környezet és fixture: Ubuntu/proot ARM64, Flutter 3.41.4, debug szoftveres WidgetTest; SQLite `NativeDatabase.memory`, nem Android fájlos SQLite és nem telefonos profil. ADB-eszköz nincs. 412×892 DPR1; Extended/3D/fullscreen; seed=466, rev=42, serial=8, mindhárom lapkatípusból 10; 8 illetve 50 út és ugyanaz a 4 kezdőállomás. A Fényszövő helyét a fixture-ben Viharkertész foglalja el, így ugyanaz a 3×3 Fényszövő mérhető; minden kontrollból (8,3)-ra kerül, 0,5× kamera és 196 látható cella mellett. Minden lerakás előtt azonos kezdőállapot áll vissza kizárólag a memóriabeli tesztadatbázisban; az app mentéséhez nem adtunk resetet. A stock és placement serial változatlan, rev 42→43; a tényleges target-draw igazolt.

Mintaszám: előtte és végső állapotban egyaránt 2×10 meleg + 2×1 hideg állomáslerakás; 16 külön valódi UI zoom/pan mérőablak (8/50 út × Régi/Alkony × 1×/2× × zoom/pan, n=1 kombinációnként). Mind a 38 export a tényleges napló → indítás → bezárás → művelet → leállítás → másolás útvonalból készült; 0 elveszett esemény és 0 elveszett részlet. A másolat tartalmazza a `UI/raster unpaired` fejlécet, a világ/kamera revíziót, `tap→draw` és `frame→board` adatot. A WidgetTest n=0/1 szintetikus UI/raster mintái nem telefonos frame-idők és nem okozati párok.

Meleg állomáskontroll, medián / p95, ms (n=10 soronként):

| Állapot / utak | Tranzakció | Candidate CPU | Surface összeg | Tap→draw |
|---|---|---|---|---|
| before/8 | 81.231 / 242.602 | 72.218 / 218.410 | 79.856 / 114.985 | 367.613 / 1221.561 |
| before/50 | 48.648 / 106.995 | 39.129 / 89.236 | 462.712 / 856.400 | 739.895 / 1179.450 |
| final/8 | 78.734 / 160.356 | 70.994 / 120.988 | 78.897 / 142.867 | 457.881 / 971.525 |
| final/50 | 41.023 / 141.187 | 29.770 / 108.021 | 415.668 / 443.222 | 621.484 / 1144.357 |

A before és final között **nincs megtartott lagoptimalizálás**, ezért a táblázat eltérései nem gyorsulási bizonyítékok. A candidate CPU a tranzakció nagy része; ugyanakkor a teljes műveletben a helyi surface-előkészítés ennél nagyobb költség. Az önálló surface-kontrollban az eredeti medián 44,642 / 297,604 ms volt (8/50 út, n=10/10). Az egyetlen próba a zárt kontúr első élének belső/külső előjelét használta újra, 26,058 / 91,703 ms mediánnal; a 33 teljes koordináta/UV/normál oracle-esetből azonban 14-ben 772 él normálja megváltozott. Szűk kanyarnál az első húr kivételes előjele nem helyettesíti a többi él vizsgálatát: a próba 2D perem- és 3D fal-láthatósági regressziót okozhatna. **Elutasítva, visszavonva**; a végső DuskSurface kód a grafikai commit változatlan kódja. A PathRules, candidate-lista/sorrend, RNG és tranzakciós garanciák nem változtak. Nem került be spekulatív scene-cache vagy általános renderrefaktor.

Kamerakontroll: a 16 valódi UI-export a formátum és a teljes útvonal működését igazolja, n=1/kombináció, nem késleltetési következtetés. Külön 160 kameramátrixos előkészítési kontroll, minden 8/50 × 1×/2× × Régi/Alkony kombinációban n=10 változatlan és n=10 megváltozott látható cellakészlettel. Változatlan lefedettségnél a scene-szakasz mediánjai 0,073–0,197 ms, p95-jei <1 ms; nincs új bizonyíték a korábbi általános scene-cache irány újranyitására. Kamera-gyorsulás: **INCONCLUSIVE**. A telefonos 351/417 ms okát a szoftveres környezet nem dönti el; a használható, teljesebb mérési felvétel az APK-ban marad.

Nyers, szintetikus és megosztható adatok: [mérési jegyzék és újraelemző script](../../../evidence/alkony-iii/lag/README.md), [teljes statisztika](../../../evidence/alkony-iii/lag/summary.json), [próba előtti trace](../../../evidence/alkony-iii/lag/before/raw.json), [végső 38 UI-művelet](../../../evidence/alkony-iii/lag/raw.json), [160 coverage kontroll](../../../evidence/alkony-iii/lag/ci-control-coverage.json), [elutasított próba ellenpéldái](../../../evidence/alkony-iii/lag/surface-parity-rejected-trial.json), [visszavont patch](../../../evidence/alkony-iii/lag/rejected-surface.patch). Személyes telefonos adat nincs köztük.

Telefonon: Alkony / Extended / 3D / teljes képernyő. **Térképnapló → „20 mp mérés indítása” → Bezárás → egy 3×3 Fényszövő lerakás → Térképnapló → „Mérés leállítása” → „Másolás a vágólapra”**. Külön új ablakban csak zoomolj, másikban csak léptess; 1×/2× és Régi/Alkony azonos kiindulásról. A mentést ne állítsd vissza a helyi fixture kedvéért. A tényleges kijelzés és kamera érzete a tulajdonos tesztjéig nyitott.

Végső helyi kapu: [95 sikeres összevont boundary/render/domain/repository teszt](../../../evidence/alkony-iii/verification/technical-final.log), [7 sikeres export/tranzakció teszt a végső 38 UI-exporttal](../../../evidence/alkony-iii/verification/export-final.log), a külön [10 tesztes lag/paritás/160-kamerakontroll csomag](../../../evidence/alkony-iii/verification/lag-final.log), [tiszta teljes analyze](../../../evidence/alkony-iii/verification/analysis-final.log) és [437 fájl változatlan formátuma](../../../evidence/alkony-iii/verification/format-final.log). A sablonellenőrzés 31 archívum / 2480 bejegyzés mellett sikeres. A külön csak olvasó kódreview nem talált új helyességi hibát a négy mérési production fájlban. A diagnózis és az egyetlen elutasított próbálkozás 19:44 UTC-kor lezárult, a 18:55-kor indított 60 perces kereten belül; további mérési vagy optimalizálási kör nem indul.

Az ismételt képhámban egyetlen távoli képen a háttérkép aszinkron betöltése még nem zárult le. Ez a teszt fallback vízszíne volt; a korábbi teljes, tényleges appképet tartottam meg. A csatlakozási közeli képek és a 180 világpont-kontroll sikeresek. A natív telefonos megjelenítés és UI/raster teljesítmény továbbra is a tulajdonos tesztjére vár.

### Online kapu és célzott teszthám-korrekció

A `263cbbdf599a5c11a022f2bdcaa79502199923a5` első [HUMAN-futása](https://github.com/elizerpist/hajnal/actions/runs/48632231861) a verify tesztlépésében 1009 sikeres / 5 sikertelen teszttel megállt; nem készült APK. [Hibakivonat](../../../evidence/alkony-iii/verification/ci125-failures.log). Két elavult assetdarabszám a teljes új bundle-t a korábbi 84 SVG/77 beágyazott kép értékéhez mérte: a teszt most a változatlan eredeti 84/77 mellett külön igazolja a 33 kompozíciós SVG-t, az 1 maszkot és a 4 új beágyazott képet, az összes 118 SVG-t ténylegesen dekódolva.

A két további témaváltási hiba helyben is reprodukálható volt: az egymás utáni widgettesztek külön FakeAsync környezete között megosztott képi/sablon Future-ök maradtak. Az öt meglévő A/B és témaváltási forgatókönyv most egyetlen aszinkron tesztkörnyezetben fut, minden korábbi assertion megtartásával, ugyanúgy, mint az Alkony III appmátrix. Az ötödik hiba ARM/x86 Skia kontúrmintavételi kerekítés: az első eltérés 0,000030 világegység, nem megváltozott logika. A teljes kontúr-oracle továbbra is minden él sorrendjét/darabszámát és koordinátáját/UV-jét/normálját vizsgálja; tűrése 0,0002 világegység és 0,0001 normálkomponens. Külön regresszió igazolja, hogy a korábban elutasított próba mind a 14 mentett hibás normálellenpéldája továbbra is hibának számít. Nincs skip, új függőség, workflow- vagy production-kódmódosítás.

A célzott [helyi piros](../../../evidence/alkony-iii/verification/ci-gate-red.log) → [11 zöld teszt](../../../evidence/alkony-iii/verification/ci-gate-green.log) igazolja a korrekciót. Ez a kiadási teszthám lezárása, nem új lagdiagnózis vagy optimalizálási kör; az A/B production-kód a `263cbbd` változatlan kódja marad.

A teszthám-korrekció utáni [teljes statikus elemzés](../../../evidence/alkony-iii/verification/ci-gate-analysis.log) is tiszta. Az új normál HUMAN-futás pontos jelöltje és eredménye az átadási záradékban következik.

A második [verify-futás](https://github.com/elizerpist/hajnal/actions/runs/48635397107), `8c8da641507d89e55cb5c2d13d3569b3848a7a1e`: 1010 sikeres / 1 sikertelen teszt, minden korábbi asset- és témaváltási hiba megszűnt. Az egyetlen maradék a Vámpírkastély 2×2 kontúr 206. (záró-)éle: 0,087 világegység hossz mellett 0,000092 végpont-, 0,000113 normálkomponens- és 0,000122 UV-eltérés az ARM/x86 Skia között. [Pontos CI-pár](../../../evidence/alkony-iii/verification/ci126-short-edge.log). A mentett pár külön piros→zöld regresszió lett; a normál tűrése is 0,0002-re igazodott a már érvényes koordináta/UV tűréshez. A 14 megfordult-normál ellenpélda továbbra is mind elutasított, az összes él sorrendje és darabszáma továbbra is kötelező. Production-kód, asset és kiadási kapu ehhez sem változott.

A pontos záróél-pár [piros](../../../evidence/alkony-iii/verification/short-edge-red.log) → [zöld](../../../evidence/alkony-iii/verification/short-edge-green.log), és a teljes 33-es kontúr-oracle is sikeres; a módosított teszt [statikus elemzése](../../../evidence/alkony-iii/verification/short-edge-analysis.log) tiszta. Ez kizárólag numerikus tesztportabilitási korrekció.

## 2026-12-10 – Ösvény trace-v2: valódi vágólapút és teljes műveleti nyom

Pontos alap: `63515fa00f9e59621ed21be381e4e32d7b2f2b10`, `origin/design/hajnal-osveny-trace-v2`; alkalmazásjelölt: `f2ab0667701df38602af282b5568d8afbf13b145`. Új, kezdetben tiszta `.worktrees/osveny-trace-v2`, `feat/osveny-trace-v2`. A korábbi munkafák, sikertelen helyi próbák és APK-k megmaradtak. A [jóváhagyott terv](HAJNAL_OSVENY_TELJES_ADATFOLYAM_ES_LAG_PROMPT.md) és [teljes követelményjegyzék](../../../evidence/osveny-trace-v2-acceptance.md) alapján ez mérési javítás; az Alkony assetekhez, grafikai képletekhez, kamerához, hit-testhez, mentéshez, RNG-hez, sémához, függőséghez és workflow-hoz nem nyúltam. Fizikai elfogadás: **PENDING, USER ONLY**.

**A legacy másolat oka reprodukálva a valódi belépési ponton.** A Kezdőlap a BoardDiagnostics automatikus placement-trace-ével nyitotta meg az Ösvényt. A panel ennek `recording` állapotát kézi felvételként értelmezte, ezért a kézi start helyett leállítást kínált, a másoló pedig a legacy rövid jelentést használta. A közvetlenül példányosított WaterPage-teszt ezt nem fedte le. Most az egyetlen BoardDiagnostics tulajdonos külön kezeli az automatikus és kézi állapotot, a másoló csak az aktuális vagy legutóbbi lefagyasztott kézi snapshotot adja. Felvétel nélkül kimondja: nincs kézi felvétel. Új, tétlen ablak nem adhatja vissza az előző műveleteit; a későbbi automatikus trace nem módosíthatja a lefagyasztott kézi fejlécet.

A kamera első inputja már nem követel egy előző aktív műveletet. A valódi nyilak, +/- és meglévő kompakt görgetés, továbbá board-tap és képnyitás/-zárás kap capture-/op-/revízióazonosítót. Nincs új drag/pinch vagy görgetőmotor. A scroll végállapotát a tényleges tartalom paintje és a végső offset egyezése igazolja; a térképet ténylegesen kigörgető mozgás `outside_view`, nem hamis rajzbeadás. A külön műveletek késői asset/frame callbackjei nem örökölhetnek egy globális utolsó op-ot. Gyors egymásutánnál explicit superseded/cancelled, a határidő végén timeout vagy megszakítás van. A késői animáció nem írja felül a kép tényleges tartalmas paintjének eredményét.

A másolat schema 2: capture/state/build SHA/mód, induló és aktuális környezet, zoom/revíziók/darabszám, monoton appóra, refresh budget, veszteségszámlálók; rövid magyar műveleti összegzés + teljes rendezett szakaszesemények + külön nyers `UI/raster unpaired` rész. A gyűjtés kézzel indított, legfeljebb 20 mp; tétlenül nincs új sor. Korlát: 4096 esemény, 256 művelet, 256 részlet/művelet, 2048 engine-frame, legfeljebb 256 KiB másolat. Minden csonkulás explicit eseménysorszám/művelet/szakasz/frame vagy korábbi veszteségtartomány. Az export aszinkron, képkockánként nincs szinkron fájlírás vagy panel-frissítés. A rövid magyar összegzés ugyanazt a meglévő formázót használja, amelyre a rendes HUMAN smoke-kapu támaszkodik.

**Elkülönített időhatárok:** input → validálás/sor → tranzakció belépés → read/rules/tile-/stock-/revision-write → publish/notify → következő scheduler-frame → teljes BoardFrame (station access/clearance és listák végéig) → board widget összeállítás → megfigyelt child-layout → asset/retained/surface → tényleges paint submit → későbbi post-frame jelentés. A DuskSurface csak mérési callbacket kapott: teljes miss/hit/ok, union, contour, contains darab/idő, mesh és fragmentumrecord. A korábbi normál/UV/geometria minden művelete változatlan.

A layout-probe mérés alatt kér egy szülőhatár-passzt: a leszármazottak külön relayout-rootokként is futhatnak, ezért ez nem a teljes vagy kizárólagos Flutter-layout idő. A contains időzítése és a kikényszerített megfigyelési határ mérési többlet. A start_us/end_us jelzi a tényleges szakaszt, az esemény us értéke a callback beérkezése. Az átfedő/egymásba ágyazott időket nem szabad összeadni. A scheduler-várás nem azonos a fizikai vsync-késéssel; a draw submit nem a kijelző és nem az engine raster.

Képút: valódi hozzáférés-ellenőrzés → Navigator push → builder/első route-frame → provider/variáns/cache-megfigyelés → első image-frame vagy SVG-ready → **tényleges image-content paint submit** → animáció vége külön → bezárás/back → visszatérő térképframe. Ready callbackot nem neveztem dekódidőnek. Hideg/meleg ugyanazzal a képpel, providerhiba és kép előtti visszalépés tesztelve. A meglévő háromvariáns-cache és reward-mentés változatlan.

### Kontroll, eredmény és döntés

Környezet: Ubuntu proot ARM64, Flutter 3.41.4 / Dart 3.11.1 debug JIT szoftveres widget-engine; SQLite `NativeDatabase.memory`, nem telefonos fájlos I/O. Fixture: `osveny-v1`, seed 466, ugyanaz a négy állomás, 8/50 út, készlet 10/típus, Extended/3D/fullscreen, 412×892 dp, DPR1. A fixture-visszaállítás csak a teszt memóriabeli adatbázisában történik. ADB-re nem vártam, telefonon nem teszteltem.

Izolált kör: **320 valódi UI-kontroll**, 8/50 × Régi/Alkony × 1×/2× × léptetés/zoom/útlerakás × n=10 (240), további 80 művelet 0,5×/196 cellánál. A teljes láthatóságnál tiltott léptetés 40 szándékosan elutasított input, nem kameraelmozdulás. Külön **160 kamera-lefedettségi kontroll**: kombinációnként 10 azonos és 10 megváltozott látható cellakészlet, közvetlen mátrixállítással. Ez utóbbi nem pointerkésés-mérés. Mind a 480 mintában nulla eldobott esemény/részlet/művelet/frame. Ezek a kontrollok az utolsó út-state-publication kezdőhatár pótlása előtt készültek; külön state-publish részidő ezekből nem számítható, a végső production clipboard regresszió már megköveteli ezt a határt. Engine UI/raster mintaszám helyben **0**, így nincs fabrikált telefonos frame-statisztika vagy műveletpárosítás.

Alkony 1×, n=10 soronként; medián / p95, ms:

| Szakasz | 8 út, új út | 50 út, új út | 50 út, léptetés | 50 út, zoom |
|---|---:|---:|---:|---:|
| Felengedés → célrajz submit | 141,550 / 196,501 | 540,908 / 706,555 | 40,948 / 66,269 | 42,928 / 80,251 |
| Teljes tranzakció | 6,556 / 13,320 | 5,756 / 19,009 | nem alkalmazható | nem alkalmazható |
| Következő scheduler-frame várása | 0,196 / 0,818 | 0,147 / 1,280 | 0,332 / 0,710 | 0,529 / 0,783 |
| Teljes BoardFrame | 0,761 / 1,085 | 0,994 / 1,336 | JSON-ban | JSON-ban |
| Megfigyelt world-layout határ | 21,307 / 34,447 | 17,109 / 55,440 | 10,384 / 24,455 | 11,631 / 48,968 |
| Teljes száraz surface | 59,132 / 80,387 | 453,062 / 586,610 | 0,035 / 0,043 | 0,034 / 0,042 |
| Mért paint | 1,461 / 1,719 | 3,131 / 29,231 | 3,796 / 17,802 | 3,680 / 19,204 |

Az 50 utas újút-kontúr union mediánja 71,117 ms, contour 221,109 ms, ezen belül contains 206,465 ms. Valódi topológiaváltásnál kötelező miss történt; azonos tartós száraz bemenettel a kamera már találatot kap, változó láthatóság mellett is. A korábban feltételezett ismétlődő drága kameracache-miss **nem erősödött meg**. Útlerakásnál a teljes kontúr helyi dominanciája erősödött meg, de ez nem telefonos profil és nem indokol kamera-cache-javítást. Frame/asset/layout/raster telefonos hozzájárulás továbbra is nyitott.

**Döntés: nincs optimalizálási próba és nincs bent hagyott lagjavítás; gyorsulás INCONCLUSIVE.** A korábban elutasított elsőhúr-normál rövidítést nem ismételtem meg; nem indult általános renderrefaktor. A sorozat mérési alap, optimalizálás utáni n=0. Az új mérési határok és a korábbi exportok eltérése nem gyorsulási bizonyíték. A használható mérős APK-t ez nem blokkolja.

Nyers adatok: [jegyzék és környezeti korlátok](../../../evidence/osveny-trace-v2/README.md), [320 kontroll](../../../evidence/osveny-trace-v2/controls-final.json), [160 coverage kontroll](../../../evidence/osveny-trace-v2/ci-control-coverage.json), [teljes n/medián/nearest-rank p95](../../../evidence/osveny-trace-v2/summary.json), [valódi production clipboard](../../../evidence/osveny-trace-v2/production-mixed.txt), [azonos strukturált ablak](../../../evidence/osveny-trace-v2/production-mixed.json), [új, lejárt tétlen ablak](../../../evidence/osveny-trace-v2/production-expired-idle.txt). Egyetlen valódi appablakban együtt van lerakás, pan, zoom, valódi scroll, két képnyitás/zárás; az új üres ablak nem exportálja vissza ezeket.

Technikai ellenőrzés: [89 sikeres összevont boundary/render/export/DB/reward teszt](../../../evidence/trace-v2-technical-final.log), [izolált UI-mérés](../../../evidence/trace-v2-measurement-final.log), [coverage-kontroll](../../../evidence/trace-v2-coverage.log), a state-publication határ [piros](../../../evidence/trace-v2-publication-red.log) → [14 zöld exporter/clipboard/atomic-placement/reward tesztje](../../../evidence/trace-v2-publication-green.log), [tiszta teljes elemzés](../../../evidence/trace-v2-analysis-complete.log), [451 fájl változatlan formátuma](../../../evidence/trace-v2-format-complete.log), továbbá 2480 sablonbejegyzés/31 archívum frissessége rendben. A külön csak olvasó review három korai snapshot/limit/terminálisösszegzés hibát talált; javítás és regressziós teszt után nem maradt új Critical/Important észrevétele. A változatlan 33 koordináta/UV/normál oracle és 14 hibásnormál-ellenpélda sikeres; diagnosztika be/ki mellett azonos teljes part. A [72 appkép hash-jegyzékéből](../../../evidence/osveny-trace-v2/parity-comparison.json) a végső futás mind a 72 képe bájtra egyezik az alappal. A korábbi hideg futás 71/72-es jegyzéke helyben megmaradt; a végső összevont futás betöltött háttérrel is egyezik, régi képpel nem helyettesítettem. Minden csatlakozási közeli kép és a 180 világpont-kontroll sikeres.

Telefonon pontosan: **Mérföldkövek → Térképnapló → „20 mp mérés indítása” → Bezárás → egy út lerakása → nyilas léptetés → +/- zoom → elért állomás képe → Vissza → Térképnapló → „Mérés leállítása” vagy 20 mp lejárat → „Másolás a vágólapra”**. Kompakt nézetben egy tényleges görgetés is mérhető. Egy másolatban legyen `schema=2`, capture/build SHA, rövid magyar összegzés és teljes eseménylista, külön `UI/raster unpaired` adatokkal. Következő ablak előtt másold ki az előzőt. A lerakás rendes játékállapot-változás, a mentést a mérés nem állítja vissza. A fizikai elfogadás és a telefonos gyorsulás a tulajdonos tesztjéig függőben marad.

### Trace-v2 online kapu: túlcsordulási tesztek mintaszáma

Az első [128. normál HUMAN-futás](https://github.com/elizerpist/hajnal/actions/runs/48666820109), `f2ab0667701df38602af282b5568d8afbf13b145`: tiszta format/analyze, **1020 sikeres / 2 sikertelen teszt**, APK nem készült. [Pontos CI-hibakivonat](../../../evidence/trace-v2-ci128-failures.log). A két régi `v8_diagnostics_test` fixen 1100, illetve 1500 eseménnyel próbált túlcsordulást előidézni; a trace-v2 4096-os pufferét ezek már nem töltik meg. Helyben ugyanaz a két hiba reprodukálható. A próba most a publikus `BoardDiagnostics.capacity + 100` eseményt küldi; az összes eredeti pufferhossz-, eldobás-, rajzpárosítás- és megőrzött műveleti összegzés assertion megmaradt. Nincs skip, limitcsökkentés, kivétel vagy kapugyengítés, és production-kód/asset/workflow sem változott. Ez a kiadási teszthám lezárása, nem új lagdiagnózis vagy mérési kör. [Helyi piros](../../../evidence/trace-v2-capacity-red.log) → [zöld](../../../evidence/trace-v2-capacity-green.log), [célzott statikus elemzés](../../../evidence/trace-v2-capacity-analysis.log), [formátumellenőrzés](../../../evidence/trace-v2-capacity-format.log). A következő pontos build SHA és a HUMAN-kapu eredménye az átadási záradékba kerül.


## 2026-12-11 – Ösvény hotpaths és Holdstég: aláírt tesztjelölt

Pontos tervezési alap: `89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8`, az `origin/design/hajnal-osveny-hotpaths-holdsteg` frissített promptja. A benne hivatkozott telefonos alkalmazásalap `cbe94db126ad7f4f45ae08dea9181193241b8a63`. Az Android által megszakított session meglévő `.worktrees/osveny-hotpaths-holdsteg` munkafájában folytatva, `feat/osveny-hotpaths-holdsteg` ágon; a régi munkafák, bizonyítékok és APK-k megmaradtak. A [jóváhagyott szerződés](HAJNAL_OSVENY_KAMERA_LERAKAS_HOLDSTEG_PROMPT.md) új 5. szakasza az irányadó: minden forrásellenőrzés és ez a journal a build előtt, egyetlen aláírt tesztjelölt, átadás után stop. Fizikai rátelepítés és telefonos gyorsulás: **PENDING, USER ONLY**.

Alkalmazáscommitok: **A:** `df0a8aecb85ac90831d6fa846965c8432b6936b4`, **B:** `49f4ff2eacd0e315a74b7922bd05bc58f74c1f85`, **C:** `283a400eef0d25b367d4f75257148b25e1157f3e`. A build teljes forrás-SHA-ja a journal commitját is tartalmazó végleges HEAD; az átadási válasz ezt és a journal commitra mutató linkjét közli. Nyers telefonos privát log nem került a változtatásba; az alábbi nyers adatok ismételhető szoftveres tesztkontrollok.

### A – hit-only kártyapróbák, változatlan kimenet

A meglévő StationCardLayoutCache / placer csak a nyertes jelöltnél hoz létre teljes placementet és visual téglalapot; az elutasított jelöltek hit-téglalappal vizsgálhatók. Candidate sorrend, fallback- és road-preferencia, pixel- és hit-téglalap pontosan megmarad. A 40 független eager és 20 fagyasztott régi cache-kimenet paritása sikeres. A térbeli index nehéz közvetlen CPU-eseteken nyert, az apphám több kombinációjában lassított, ezért teljesen elvetve; nincs indexwrapper vagy throttling.

A/B appkontroll: 8/50 út × Régi/Alkony × kártyák ki/be × 10 azonos pan/zoom út, **160 minta/fázis**. Műveletenként aggregált card_layout, nem a zoom plusz cache-hit buildjeinek független mintaként számolása. Kártyás pan+zoom kombinációnként **10108→90 ideiglenes placement**, a két reprezentatív 50 utas PNG bájtra egyezik az alappal. A szintetikus időeredmény **vegyes**, nem általános kamera- vagy telefonos gyorsulási bizonyíték.

Kártyás card_layout medián/p95 µs, n=10/sor/fázis:

| Eset | Előtte | Utána |
| --- | ---: | ---: |
| 8 út, Régi, pan | 406,5 / 27690 | 466 / 15843 |
| 8 út, Régi, zoom | 2826,5 / 28886 | 1851 / 20716 |
| 8 út, Alkony, pan | 270 / 52911 | 263,5 / 2574 |
| 8 út, Alkony, zoom | 861 / 7366 | 1192,5 / 3690 |
| 50 út, Régi, pan | 568,5 / 4209 | 548 / 2300 |
| 50 út, Régi, zoom | 1025 / 2354 | 1405,5 / 17235 |
| 50 út, Alkony, pan | 344,5 / 1238 | 409 / 888 |
| 50 út, Alkony, zoom | 974,5 / 2467 | 1154 / 5822 |

A nehéz, azonos processzű interleaved próbában case-5 medián 7,256→3,114 ms, case-17 23,805→21,902 ms, case-29 14,421→15,536 ms; 20 warmup/változat/eset és 10 váltott pár/eset. Minden n/medián/nearest-rank p95, kártyák ki kontroll és elvetett index-adat: [A riport](../../../evidence/osveny-hotpaths-holdsteg/task-a-report.md), [összesítés](../../../evidence/osveny-hotpaths-holdsteg/summary.json). A külön szintetikus Flutter timeline 20 mp-es ablaka 12675 eseményt tartalmaz: 57 input–következő callback és 212 render/post-frame jelölőpár maradt az ablakban; a teljes futás 585 szintetikus scheduler callbacket adott. Az input→callback medián/p95 2,277/25,268 ms, n=57. A külön 7 engine UI/raster minta nincs frame-azonosítóval párosítva; az alkalmazás és motor órája nem lett összekötve. Ez nem igazolja az eredeti telefonos 121/93 ms várakozás kiváltó okát. [Timeline-összesítés](../../../evidence/osveny-hotpaths-holdsteg/timeline-summary.json).

### B – azonos lokális metszetek újrahasználata, friss teljes part

A mérés különválasztja a geometry.land/clip összeállítást, artwork parse/water cut maszkot, portépítést, extra maszkot, uniont és contour-t. A jelentős ismétlődő geometry.land rész az immutable lokális Path+clip metszete volt. A ForestLandPart meglévő gazdájánál gyenge Path-identitás + érték szerinti Rect cache tárolja ezt a részeredményt; a fragmentum új assemblyt kap. Világorigó, forgatás, előnézet, új/szomszédos fragmentum, katalógus és az új teljes part friss marad. Megosztott Path nem mutálódik. Normál/UV/geometriai/Alkony asset képlet nem változott, nincs régi végső teljes part reuse vagy katalógus-preload.

Azonos 8/50 utas, négyállomásos fixture; új út vagy Fényszövő 3×3, tényleges topológiaváltás; 1 warmup + **10 minta/sor/fázis**. Ubuntu proot ARM64 debug/JIT szoftveres Flutter, CPU-előkészítés, nem telefonos profil. Medián/p95 ms:

| Utak / művelet | geometry.land előtte | geometry.land utána | teljes surface előtte | teljes surface utána |
| --- | ---: | ---: | ---: | ---: |
| 8 / út | 24,062 / 33,460 | 0,699 / 3,887 | 47,072 / 71,695 | 32,920 / 62,384 |
| 8 / állomás | 45,540 / 51,273 | 0,516 / 1,376 | 78,121 / 82,567 | 45,691 / 62,924 |
| 50 / út | 123,598 / 138,175 | 1,201 / 5,630 | 387,378 / 444,690 | 289,028 / 361,353 |
| 50 / állomás | 136,995 / 155,263 | 0,999 / 3,108 | 458,402 / 502,886 | 292,484 / 300,247 |

A union/contains beágyazott részidőket nem adjuk újra a teljes időkhöz. A valós appbeli mentési út előtte/utána kontrollja és a teljes 33 geometriai oracle / 14 negatív példa / 2D–3D pixelmátrix eredménye a végső záradékba kerül. [B riport](../../../evidence/osveny-hotpaths-holdsteg/task-b-report.md), [előtte](../../../evidence/osveny-hotpaths-holdsteg/surface/before.json), [utána](../../../evidence/osveny-hotpaths-holdsteg/surface/after.json).

A publish_to_board csak időben és world/camera/edit revízióban helyes frame-et párosít, különben null. A független review új, reprodukált problémát is talált: egy saját művelethez tartozó köztes paint időbélyege megelőzhette a más előkészítési műveletben végül megjelenő célállomás rajzát. Négy meaningful RED után a saját és az előkészítési művelet legújabb, három revízióban és időben helyes **nyers draw_submit_us** ideje kerül a célrajz mellé; hiányzó párnál nincs kitalált idő. Hat pairing és hat meglévő diagnosztikai próba frissen sikeres; a reviewer lezárta a findingot. A draw submit továbbra sem fizikai kijelzés vagy engine raster.

Valódi WaterPage→repository appkontroll: **320 út/kamera minta/fázis és további 38 állomás/kamera minta/fázis**; 8/50 út, azonos négy állomás, SQLite NativeDatabase.memory, ugyanaz a resetelt fixture és mentési út, hideg/meleg station. Minden célcella egyezik, veszteség nulla. Mindkét fázis 280 elfogadott út/kamera és 38 station/kamera nyers célrajz-időbélyege egyezik a megfelelő három revíziós, alkalmazás utáni painttel; a 40 elutasított 0.5× pan nem lagminta. Alkony, n=10 meleg/sor/fázis; medián/p95 ms:

| Eset | Surface előtte → utána | pointer_up→célrajz előtte → utána |
| --- | --- | --- |
| 8 út, új út | 49,441/152,000 → 26,039/61,852 | 153,803/488,348 → 113,919/648,147 |
| 50 út, új út | 421,192/455,412 → 274,371/397,265 | 495,704/694,071 → 393,779/789,630 |
| 8 út, új állomás | 91,674/317,257 → 31,472/50,075 | 461,133/1192,406 → 343,256/757,948 |
| 50 út, új állomás | 503,224/535,608 → 312,029/393,728 | 800,397/989,863 → 581,584/1078,620 |

A részszámítás nyeresége igazolt, a teljes késés p95-je nem egyöntetű. A kamera vegyes: az 50 utas Alkony 1× zoom mediánja például 50,007→157,757 ms, tehát ebből nem állítunk kamerajavulást. Hideg station n=1/méret/fázis, nem statisztikai gyorsulás. Minden tranzakció/frame-várás n/medián/p95 és nyers helyi kontroll: [B riport](../../../evidence/osveny-hotpaths-holdsteg/task-b-report.md), [teljes aggregátum](../../../evidence/osveny-hotpaths-holdsteg/summary.json). Nincs további renderrefaktor vagy új mérőmenü.

### C – Holdstég 3×3, pontos távolság mint preferencia

Egyetlen teljes táblás PathRules-passz gyűjti a szabad/kompatibilis footprintokat és a régi korlátos távolságkeresés exact találatait. Exact esetben a régi lista/sorrend/RNG-választás marad. Exact hiányában az első korlátosan igazoltan kapcsolható, utána determinisztikus szabad-portos fallback választható a kért méretben. A még le nem rakott preview csak az utolsó szabályos hely sikeres, atomikus lerakásával együtt vethető el, költség nélkül. Mentett tile/station/készlet/seed nem mozdul, jutalom csak tényleges összekötéskor nyílik; nincs korlátlan új keresés.

Full csak minden játszható cella foglaltsága esetén; töredezett terület, kompatibilis port hiánya, gyökér/helyreállítás, méret és stale revízió külön typed ok. A méretválasztó előzetesen mutatja az elférő méreteket, alkalmatlan gomb inaktív, nincs automatikus méretváltás. Mindkét tárolási út ugyanazt az atomikus revízióellenőrzést és egy közös, legfeljebb egyszer frissítő/retry controller-mechanizmust használja. A trace a tényleges számlálókat és typed okot exportálja; korai elutasításnál a le nem futott keresés számlálói null értékűek.

A szélközeli Kilátó+EW út fixture-ben **194 szabad cella / 138 szabad 3×3 / 135 kompatibilis / nulla exact-3** mellett mindkét valódi repository-úton sikeres a Holdstég 3×3 lerakása, készletköltés nélkül. Exact, preview, pan/zoom/offscreen, fragmented/full/port/root/recovery/size, stale és atomikus rollback/reward kontrollok: [C végrehajtási riport](../../../evidence/osveny-hotpaths-holdsteg/task-c-finish-report.md). A normál/teljes képernyős méretválasztó 1.0/1.8 szövegnagyítással **4/4 sikeres**. A valódi font betöltése 1.8-nál 13px paneloverflowt igazolt; a meglévő panelmagasság-képlet most mindkét szövegsorral számol. [Végső panelkép](../../../evidence/osveny-hotpaths-holdsteg/holdsteg-fragmented-picker.png) közvetlenül ellenőrizve. A helyi célzott és teljes boundary-kapu sikeres; az exact-SHA online teljes CI és az APK-átadás még függő.

### Telefonos teszt a jelölt átadása után

1. A megadott HUMAN APK rátelepítése a korábbi változatra; meglévő pálya, készlet, állomások és megszerzett képek megőrzésének ellenőrzése.
2. Mérföldkövek → Térképnapló → **20 mp mérés indítása** → Bezárás. Meleg állapotban útelőnézet, forgatás és lerakás; nyilas léptetés, +/- zoom; elért állomás képének megnyitása és Vissza. Mérés leállítása vagy lejárat → Másolás a vágólapra. Az új kézi ablakban tétlenül ne keletkezzen művelet. A másolatban schema=2, build SHA, műveleti/revíziós út és külön UI/raster unpaired rész legyen.
3. Ha a Holdstég még nincs lerakva: 3×3 kiválasztása. Szabályos szabad területen a pontos távolság hiánya ne eredményezzen „megtelt” elutasítást. Töredezett táblán a méretválasztó mutassa, mi fér el. Nem kapcsolt állomás jutalma maradjon zárva a valódi útösszekötésig.
4. A logot és a telefonos megfigyelést a tulajdonos küldi. A kártyás időadat és az app-frame várakozás oka vegyes/nyitott; csak a szoftveres kontrollban igazolt részszámítási nyereséget nevezzük igazoltnak.

### Végső technikai és átadási záradék

**Helyi alkalmazáskapu lezárva; az online CI és az APK-átadás még függő.** A célzott A/B 11 próba, a C 68 domain/repository/controller és négy méretválasztó esete, valamint a hat új frame-pairing és hat meglévő diagnosztikai próba sikeres. A teljes független architecture/boundary-csomag **60/60 PASS, 20 fájl**. Teljes statikus elemzés: nincs jelzés; formátum rendben. A build_runner sikeres, a generált adatbáziskód diffje üres; a kiírt schema-v18 és a mentett séma pontosan egyezik. A Budapest DST-kontroll sikeres. [Helyi ellenőrzési jegyzék](../../../evidence/osveny-hotpaths-holdsteg/verification-local-final.json), [boundary](../../../evidence/osveny-hotpaths-holdsteg/boundary-final.log), [analyze](../../../evidence/osveny-hotpaths-holdsteg/analyze-final.log), [séma](../../../evidence/osveny-hotpaths-holdsteg/schema-final.log).

A teljes 33 koordináta/UV/normál oracle és 14 hibásnormál-ellenpélda sikeres. A végső **72/72 appkép bájtra egyezik** a változatlan trace-v2 referenciával; négy reprezentatív teljes/közeli kép közvetlenül ellenőrizve. Az első 70/72 futás két SVG-háttere még dekódolódott; a teszt a csomag meglévő pending-decode API-jával várja a valódi hátteret, referenciát nem írt felül. [Végleges hash-jegyzék](../../../evidence/osveny-hotpaths-holdsteg/artwork-parity-final.json). A forrásujjlenyomat miatt ténylegesen újragenerált **31 r04 / 2480 bejegyzés** minden payloadbájtja és fingerprinten kívüli fejlécadata azonos; geometria- vagy assetképlet nem változott. [Sablonparitás](../../../evidence/osveny-hotpaths-holdsteg/templates-parity.json).

Tooling: 25 release, 3 release-candidate, 7 human-candidate, 1 failed-evidence, 3 Android-evidence és 3 SVG próba sikeres; shell/YAML kapuk rendben. A külön candidate ugyanazt a normál signer- és main.dart buildscriptet használja, immutable SHA/run foglalással és előzetes, jogosult private drafttal; a publikus release gate megmarad. [Működtetési runbook és bizonyíték](../../../evidence/osveny-hotpaths-holdsteg/workflow-finish-report.md).

A helyi, minden feature-re kiterjedő széles Flutter-kört **434 sikeres eset után szándékosan megszakítottam**, hogy a teljes regresszió a végleges SHA online pre-build kapujában fusson le. A leállás két sink/shutdown hibája a megszakítás következménye; ez **nem teljes sikeres tesztkör**. [Megőrzött részleges napló](../../../evidence/osveny-hotpaths-holdsteg/local-broad-interrupted.log). A célzott alkalmazás-, paritás-, oracle- és teljes boundary-bizonyíték ettől külön teljesült.

E journal commitja után egyetlen kézi candidate kör következik: a végleges HEAD pontos SHA-ja, versionCode **130**, ugyanazon SHA teljes forrás- és séma-CI-je egyszer, **az egyetlen aláírt build előtt**. Csak sikeres CI enged APK-t. Az online eredményt és a journal commitját az átadási válasz/Actions azonosítja; a build előtti journal nem állít előre sikert. A build után kizárólag signer/package/version/hash és tulajdonosi draftletöltés ellenőrzése, majd átadás. Nincs forrásteszt, emulátor, install, utólagos javítás/journal-commit vagy publikus release. Fizikai rátelepítés és telefonos elfogadás: **PENDING, USER ONLY**.


### Build előtti online forráskapu – UI-teszt koordinátája

Az első pontos jelölt `18ca967eebb76ad5baf504e532fa7da6d77a3edb` [kézi CI-je](https://github.com/elizerpist/hajnal/actions/runs/48694211889) **1092 sikeres / 1 sikertelen** Flutter-teszttel megállt. Az aláírt build, az artifactellenőrzés és az APK-feltöltés kimaradt; **APK nem készült**. [Pontos kivonat](../../../evidence/osveny-hotpaths-holdsteg/ci-prebuild-failure.log).

Az egyetlen hiba a `v5_page_flow_test.dart` régi teljesképernyős forgatókönyvében volt: a Fényszövő új fit-sorral magasabb méretpanelje takarja a korábban eltett preview-középpontot. A HUD alatti koppintás helyesen nem választ útcellát. A próba most a meglévő „Nézet felfelé” vezérlővel szabaddá teszi a cellát, majd a tényleges aktuális `BoardCamera.project` pontjára koppint. A `cellAt` assertion igazolja, hogy a pont a kívánt cellára és HUD-on kívülre esik; a méretpanel bezárása, lerakás és törlés összes eredeti ellenőrzése megmarad. Nincs skip, kapugyengítés, új gesture/camera mechanizmus vagy production-változás.

A pontos hiba [helyben RED](../../../evidence/osveny-hotpaths-holdsteg/ci-viewpoint-red.log); a korrigált forgatókönyv [1/1 GREEN](../../../evidence/osveny-hotpaths-holdsteg/ci-viewpoint-green.log), és a módosított teszt [analyze-ja tiszta](../../../evidence/osveny-hotpaths-holdsteg/ci-viewpoint-analysis.log). Az A/B/C alkalmazáscommitok, a 72/72 pixelparitás, a 60 boundary-próba és a schema-v18 bizonyítéka változatlan kódra továbbra is érvényes.

Ez a korrekció **az első APK előtt** kerül új forrás/journal commitba és pushra. A régi SHA kapuja nem kap ismétlést, a sikertelen foglalás megmarad. A korrigált új SHA teljes forrás/séma CI-je egyszer fusson; az első és egyetlen aláírt HUMAN buildet csak ennek sikere engedje. A végleges SHA és journal-link az átadási válaszban lesz. Az APK elkészülte után továbbra is kizárólag fájl-/letöltésellenőrzés és átadás következik, fizikai próba **PENDING, USER ONLY**.

## 2026-12-11 – Ösvény renderrefaktor: külön belépés, kameraframe és előkészített világ

Pontos induló ág: `origin/design/hajnal-osveny-render-refactor`, commit **`b68be8a3531a86ac4967f2e5fc992f86b9d42e79`**. A [végrehajtási prompt](HAJNAL_OSVENY_RENDER_REFAKTOR_PROMPT.md) §§1–4 a szerződés. Az összeomlott session `.worktrees/osveny-render-refactor` munkafája folytatódott, `feat/osveny-render-refactor` ágon. Alkalmazáscommitok: `2f342a9116aece47ae3baef5e4cc9fbe12c97d08`, `82c1eb0231551e62791e189f62e2074337686605`, `1940b55eb93608d3f959f53f1e50a7cd1022a8ba`, **`84ada91da6692103cd5fcd78fcda0177b4879fea`**. Ez utóbbi a teljes CI előtti harmadik mérés production-forrása; a build teljes SHA-ja a journal/evidence commitját is tartalmazó későbbi HEAD, amelyet az Actions és az átadási válasz azonosít. [Elfogadási jegyzék](../../../evidence/osveny-render-refactor-acceptance.md), [végrehajtási terv](../../superpowers/plans/2026-12-11-osveny-render-refactor.md).

### Megvalósított életciklusok és az igazolt többletmunka

A valódi főmenü belépése az input előtt élesíthető bounded schema=2 capture-t ad át a route-nak. Az új belépési koordinátor a kezelhető shell után ütemezi a DB/controller betöltést. A resource-session a kamera nélküli teljes WorldScene igényét birtokolja, előbb a kezdőnézet és kétcellás halo képeivel, korlátos katalógussal és a valóban hiányzó munkák soros ütemezésével. Route-exit, új revízió, témaváltás és erőforráscsere érvényteleníti a régi ticketet; hibás/részleges állapotból nem lesz hamis complete. Az új világ és a hit-test ugyanahhoz a revízióhoz tartozik, az előző koherens kép megtartható. A részletes tulajdonosi és hibakezelési szerződés az [entry riportban](../../../evidence/osveny-render-refactor/task-entry-report.md) van.

Kamera-only műveletnél a BoardFrame projekciót, konzervatív látható listát, kártyát/HUD-ot és hit-testet frissít. A retained világ és a vízháttér külön repaint-életciklus. Egy közös immutable világindex szolgálja a fragmentumokat, blokkokat, partjeleket és végső partéleket; a kilógó prop/kártya és a tényleges 2D rimDepth is beleszámít. A natív Vertices, shader, portclip és fal/láthatósági részlista paint előtt készül; az új paint nem végez uniont, computeMetrics-et, parse/decode-ot vagy teljes világbejárást.

Az edit a meglévő helyi composert és annak immutable fragmentumait használja. A tartós és preview jelenet ugyanazon ForestBlockCache-ből származik; exact promotionkor a korábbi preview lesz a tartós part bázisa. Külön preview/committed terrain-cache marad. A száraz fű és a part közös, lyukakat megőrző maszktopológiából készül, abszolút shader-fázissal, a rajzolás előtt. A fix 256-as darabok 128-as függőségi halóval dolgoznak. Kétértelmű görbe-illesztésnél a ténylegesen függő komponens konzervatív, mérhető fallbacket kap; a trial felső korlátja 3000 görbeminta, részleges kontúr nem publikálható. Változatlan távoli végső partrekordok és a túlélő kontúrfázis megmaradnak. Nem ismétlődött meg az elvetett elsőhúr-normál rövidítés. [Terrain-riport, fallback-korlát és bizonyíték](../../../evidence/osveny-render-refactor/task-terrain-report.md).

Az első teljes n=10 A/B valódi regressziót mutatott: 50 utas útlerakás mediánja 331→1669 ms, 3×3 állomásé 477→3231 ms volt. Ezt nem írtuk felül: [változatlan nyers első kör](../../../evidence/osveny-render-refactor/initial-ab/README.md). A javítás három konkrét okot kezelt: minden cache-hit kép/template fölösleges eseményfordulót kapott; változatlan teljes erőforrásigény új világrevízióval újraindította a készültségi életciklust; a külön coast-cache miatt a valós route-ban nem működhetett az exact preview→part promotion. A csatlakozó cache-e is csak a már ismét kiszámolt keresztmetszet után lépett be: a RED 228→456 ismétlődő contains hívást igazolt. Most a pozitív és null eredmény ugyanazon cache-ben marad. Nincs új globális sikerességi cache, állapottulajdonos vagy asset-képlet. A második n=10 kör megmaradt [shared-cache-ab](../../../evidence/osveny-render-refactor/shared-cache-ab/ab-summary.json) alatt: útlerakás 321→126 ms, de állomás 483→2007 ms és hideg tartalmas belépés 1037→1772 ms maradt. Ebből két további konkrét költséget azonosítottunk: az initial/full prop-előkészítés megismételte ugyanazon sikeres adapterhívásokat, a sikertelen terrain trial pedig túl nagy mintakeretet kapott. Most a típus+asset kulcsú proof csak ticket-életű, az előző teljes azonos témájú/katalógusú intent közös jobjai újrahasználhatók; retry/cancel/owner-csere vagy részleges/hibás állapot nem örökíti tovább. A trial 3000-es korlátját változatlan víz-, part-, normál- és UV-követelmény mellett ellenőriztük. A gyors propok ugyanazon soros engine-ben legfeljebb négy callbacket vagy 4 ms eltelt munkát kapnak a következő root event-yield előtt; a futó callback nem preemptálható. Ground/template esetén az alapértelmezett egyjobos ütemezés maradt. Minden job előtt current-ellenőrzés véd; nincs párhuzamos új dekódolási hullám.

### A CI előtti harmadik azonos pályás A/B és a következtetés határa

Minden cella **medián / p95, ms**, n=10/ág/csoport. A teljes [82-csoportos összesítés](../../../evidence/osveny-render-refactor/pre-ci-ab/ab-summary.json), [régi nyers export](../../../evidence/osveny-render-refactor/pre-ci-ab/ab-old.json), [új nyers export](../../../evidence/osveny-render-refactor/pre-ci-ab/ab-new.json), [forrás- és időmanifest](../../../evidence/osveny-render-refactor/pre-ci-ab/measurement-provenance.json), [független ellenőrzés](../../../evidence/osveny-render-refactor/pre-ci-ab/ab-validation.json). Áganként820 export; minden megnevezett veszteség nulla. A640 új kameraművelet számlálói nullák; a430 egyező retained report valódi surface-hit, nulla friss terrain/fallback és nulla új picture. A production580 fájlja mindkét ág alatt változatlan.

| Pálya / belépés | Shell régi | Shell új | Első tartalmas raw draw régi | Első tartalmas raw draw új |
|---|---:|---:|---:|---:|
| 50 út / cold-route | 272.0 / 1010.3 | 18.0 / 114.9 | 1081.5 / 2086.9 | 1967.9 / 2084.4 |
| 8 út / cold-route | 425.4 / 765.6 | 36.5 / 123.9 | 1353.8 / 3369.1 | 1885.2 / 5198.3 |
| 50 út / warm-route | 183.9 / 621.0 | 21.7 / 123.7 | 940.7 / 1293.0 | 1405.1 / 2243.1 |
| 8 út / warm-route | 295.7 / 336.5 | 54.2 / 139.3 | 905.0 / 1446.1 | 1404.1 / 2330.8 |

| Üres pálya / belépés | Shell régi | Shell új | Hám az empty_board végéig régi | Ugyanez új |
|---|---:|---:|---:|---:|
| cold-route | 434.8 / 3272.1 | 43.3 / 353.9 | 1156.0 / 6453.7 | 1592.0 / 5668.6 |
| warm-route | 376.3 / 1236.6 | 28.9 / 68.0 | 1081.6 / 2936.1 | 1127.8 / 2385.2 |

Az üres oszlop hámideje nem tartalomrajz és nem azonos a pointer→draw mérőszámmal.

| Művelet / grafika / pálya / kártya | Régi | Új |
|---|---:|---:|
| 3×3 állomás 0,5× / Régi / 50 út / ki | 214.3 / 925.5 | 358.0 / 503.0 |
| 3×3 állomás 0,5× / Alkony / 50 út / ki | 482.8 / 664.7 | 489.7 / 991.9 |
| 3×3 állomás 0,5× / Alkony / 8 út / ki | 229.7 / 607.0 | 489.9 / 1096.5 |
| Léptetés 1× / Régi / 50 út / ki | 59.5 / 163.4 | 49.5 / 75.8 |
| Léptetés 1× / Alkony / 50 út / ki | 48.5 / 114.9 | 43.6 / 86.6 |
| Léptetés 1× / Régi / 50 út / be | 56.6 / 107.9 | 67.7 / 227.7 |
| Léptetés 1× / Alkony / 50 út / be | 39.3 / 114.9 | 56.9 / 138.1 |
| Vissza térképre / Régi / 50 út / be | 154.4 / 369.5 | 162.0 / 255.4 |
| Vissza térképre / Alkony / 50 út / be | 134.7 / 382.7 | 159.7 / 350.3 |
| Vissza térképre / Régi / 8 út / be | 132.1 / 306.3 | 108.6 / 252.2 |
| Kép nyitás / Régi / 50 út / be | 127.8 / 343.9 | 121.3 / 184.1 |
| Kép nyitás / Alkony / 50 út / be | 104.7 / 157.3 | 100.4 / 329.9 |
| Kép nyitás / Régi / 8 út / be | 112.4 / 349.3 | 106.2 / 210.5 |
| Útlerakás 0,5× / Régi / 50 út / ki | 91.7 / 271.8 | 83.4 / 210.7 |
| Útlerakás 0,5× / Alkony / 50 út / ki | 317.3 / 412.9 | 117.4 / 282.5 |
| Útlerakás 0,5× / Alkony / 8 út / ki | 100.7 / 246.8 | 94.2 / 333.2 |
| Zoom 1× / Régi / 50 út / ki | 37.5 / 75.5 | 52.1 / 165.8 |
| Zoom 1× / Alkony / 50 út / ki | 43.2 / 58.3 | 39.7 / 117.0 |
| Zoom 1× / Régi / 50 út / be | 47.0 / 75.3 | 42.8 / 109.1 |
| Zoom 1× / Alkony / 50 út / be | 55.8 / 122.7 | 50.8 / 58.1 |

**Következtetés: vegyes eredmény, nem általános teljesítménysiker.** A sűrű Alkony útlerakás medián63%-kal, a shell93%-kal kisebb. A sűrű hideg tartalmas belépés82%-kal lassabb, a meleg49%-kal; üres cold hám1156→1592ms, warm1082→1128ms. A8 utas 3×3 állomás230→490ms, a50 utas Alkony állomás483→490ms, p95-je665→992ms. Több kamera/kártya p95 is romlott. A25%-os telefonos célt és az üres pálya regressziómentességét ez a software/JIT mérés nem igazolja. A normál jelölt mérhető old/new visszakapcsolást ad; a fizikai teljesítményelfogadás a felhasználó kifejezett, későbbi fázisa.

A sűrű Alkony terrain surface medián út:242,3→26,1ms; állomás:291,6→156,0ms, ebből új terrain155,1ms/fallback101,5ms. Ez a konkrét előkészítési munka csökkent, de a teljes állomás- és belépési kritikus út nem lett általánosan gyorsabb. A korábbi regressziók javítása ezért nem tekinthető a fizikai várakozás eredetét bizonyító profilnak.

Ubuntu proot ARM64, Flutter3.41.4/Dart3.11.1 debug/JIT software Skia, SQLite memóriaadatbázis, 412×892/DPR1. Azonos seed466, revision42, serial8, készlet és állomások; 0/8/50 út; Régi/Alkony, 2D/3D, Basic/Extended, kártya ki/be; 0,5×/0,75×/1×/2×; hideg/meleg valódi főmenü-belépés, pan/zoom, út/3×3 állomás, elért kép és visszatérés. A cold-route új route-katalógust jelent; processz/bundle/Skia cache már lehet meleg. A lerakási mérőablak a kész előnézet után indul, így az előnézetbe áthelyezett munka nem nevezhető teljes interakciós nyereségnek. A stage-részidők beágyazottak; új módban a `coast_prepare` a `geometry_cache` részideje, külön `duration_scope` jelöléssel.

A shell nem tartalmas világkép, a draw-submission nem fizikai megjelenés. Az engine/UI/raster minták unpaired adatok, nincs művelethez vagy GPU-okhoz kitalált párosítás. A szoftveres mérésekből nem állítunk 25%-os telefonos gyorsulást. A normál HUMAN ugyanebben a munkamenetben átkapcsolható régi/új renderer között, külön a Régi/Alkony artworktől; nincs két egyszerre futó renderer vagy tartós mentésmód-váltás.

### Csík, víz, part és változatlan játékadatok

A valódi privát Android-referenciát közvetlenül megtekintettük: `/storage/emulated/0/Pictures/Screenshots/Screenshot_20261211-053523.png`. Nem másoltuk a repóba. A hat nézetes fixture Kertmozi–Vámpírkastély–Holdstég 3×3 szomszédságot, egyenes/kanyar/szurdok kapcsolatot, tört kamerát és DPR2,75 értéket használ. A hosszú telefonos csík a software környezetben nem reprodukálódott, ezért a fizikai csíkelfogadás nyitott.

A száraz, két pixellel erodált textúrakontrollban az összesített RGB-eltérés>40 régi→új száma: 0,75×: 10→0/172770 minta, külön Holdstég: 3→0/179253, 1,17×: 11→0/376349, 2D: 0→0/535996, Basic: 12→0/268342. Az öt nézet 69349/69039/55271/46683/59520 valódi vízmintájából megváltozott **0**. A szurdok waterCuts és a Holdstég-kapu külön ellenőrzött; a beszúrt vízszínű/kevert szárazpixel és a feltöltött valódi víz negatív kontrollja hibát jelez. Nincs általános félpixeles felnagyítás, belső stroke, új textúra vagy asset-újrarajzolás. [Azonos koordinátájú régi/új kivágások és teljes képek](../../../evidence/osveny-render-refactor/task-seams-report.md), [végső képi napló](../../../evidence/osveny-render-refactor/seams/final-software.log). A képeket a cache-javítások után újrageneráltuk és ismét közvetlenül megtekintettük.

A független frozen legacy sampler, az öt asset-oracle és a végső távoli látható rekordok szigorú azonossága őrzi a part/UV/normál viselkedést; két egymást követő edit után is zárt a kontúr és folytonos az UV. Merge/split/lyuk, 0,1 világpixeles vízcsatorna, aborted trial után completed-chunk reuse, Basic/Extended 2D/3D útillesztés, Classic RGBA és a 2D nagy-zoom rim külön kontroll. A mentés, adatbázisséma, készlet, jutalom, játékszabály, RNG és a javított Holdstég-helykeresés production-forrása változatlan maradt.

### Forráskapu, egyetlen HUMAN és tulajdonosi teszt

Helyi bizonyíték: [legutolsó 35 fókuszteszt](../../../evidence/osveny-render-refactor/extra-batch-green.log), benne a teljes12 v6,5 scheduler és hatnézetes seam kontroll; [3000-es trial16](../../../evidence/osveny-render-refactor/trial-budget-green.log); [extra-resource26](../../../evidence/osveny-render-refactor/extra-resources-verified.log); [korábbi 1940-forrású75 integráció](../../../evidence/osveny-render-refactor/performance-fix-integration.log), benne az összes 60 architecture/boundary; [warm-resource23](../../../evidence/osveny-render-refactor/warm-resources-green.log); [connector+oracle12](../../../evidence/osveny-render-refactor/connector-cache-green.log); [coast/promotion8](../../../evidence/osveny-render-refactor/shared-coast-green.log); [domain/repository147](../../../evidence/osveny-render-refactor/domain-regression.log); [séma-v18/build_runner](../../../evidence/osveny-render-refactor/schema-verification.log). A korábbi [105 integráció](../../../evidence/osveny-render-refactor/integration-final.log) a cache-javítások előtti további frame/pixel/route kontroll; a széles helyi próbát 217 sikeres és 12 valódi, később javított hiba után megszakítottuk, ezért az [őrzött napló](../../../evidence/osveny-render-refactor/local-broad-interrupted.log) nem teljes green kör. A célzott regressziós naplók külön jelzik a korábbi hibákat és javításaikat.

A végső alkalmazásforrás [teljes analyze ellenőrzése](../../../evidence/osveny-render-refactor/final-source-analyze.log) tiszta (101,6 s), [510 fájl formátuma](../../../evidence/osveny-render-refactor/final-source-format.log) rendben, nulla átírással. A source-freeze utáni A/B alatt az alkalmazáskód nem változott. A [31 r04/2480 template](../../../evidence/osveny-render-refactor/template-payload-parity.json) payloadja a bázissal bájtra egyezik, csak a forrás-fingerprint fejléc frissült. A teljes végső SHA minden format/analyze/test/séma ellenőrzése a manuális HUMAN workflow kötelező, APK előtti lépése. Ez a build előtti journal nem állít előre online sikert.

A journal, tesztek és mérések commit/pushja után egyetlen exact-SHA kézi HUMAN kör következik, versionCode **131**, ugyanazzal a pinned signerrel és normál `lib/main.dart` belépéssel. Csak sikeres teljes CI enged aláírt APK-t. Az Actions és az átadási válasz közli a teljes SHA-t és az eredményt. Build után kizárólag signer/package/versionCode/SHA-256 és a `/storage/emulated/0/Download/fluvi` tulajdonosi letöltése ellenőrizhető; nincs új teszt, install, emulátor, utólagos source/journal commit vagy publikus release.

Telefonon: főmenü **Térképdiagnosztika → Régi renderer → Mérés élesítése → Mérföldkövek**; ugyanazon mentésen shell/tartalmas kép, azonos pan/zoom, elért kép és Vissza, majd Térképnapló/Másolás. Főmenüből **Új renderer** és ugyanaz a menet, n>=10 művelet/ág. Lerakáshoz külön tesztmentésből induljon mindkét ág azonos készlettel; a felhasználó meglévő pályáját nem reseteljük. Kertmozi–Vámpírkastély fű tört kamerán/két zoomon, Holdstég-kapu és híd/szurdok víznyílás, Régi/2D/Basic kontroll. [Részletes rövid runbook](../../../evidence/osveny-render-refactor/README.md). Az átadás után stop. Fizikai rátelepítés, teljesítmény és csíkelfogadás: **PENDING, USER ONLY**, a prompt §4 szerinti kifejezett tulajdonosi fázis.

## 2026-12-11 – Ösvény renderrefaktor: CI-regressziózárás és végső HUMAN-forrás

Pontos bázis továbbra is `origin/design/hajnal-osveny-render-refactor` **`b68be8a3531a86ac4967f2e5fc992f86b9d42e79`**. A végső alkalmazásforrás **`7e9862b2b05dc3bb891d3a0f1daf5253a31760b7`**, `feat/osveny-render-refactor` ágon. Production-ujjlenyomat: `b4387da71fcd1c54066e5d6d9e8c12b0382808cb4023057afbbe07289e17c2ec`,581 lib/asset/pubspec fájl. A build teljes SHA-ja a jelen journal és a végső mérés commitját is tartalmazó későbbi HEAD; az alkalmazásfájlok ujjlenyomata azonos marad.

Az első teljes exact-SHA online kapu7abe618-on **1133PASS/43FAIL** után megállt, **APK nem készült**: [Actions48767259151](https://github.com/elizerpist/hajnal/actions/runs/48767259151). Nem tekintettük a korábbi35 fókusztesztet teljes regressziós sikernek. A18 adapterfájlban az első használható/teljes/matching replacement állapotot az adott elfogadási pont szerint várjuk; minden eredeti assertion, határidő és cold/pending negatív kontroll megmaradt.

Három tényleges alkalmazáshiba lezárult. A kamera-publikáció a teljes oldalt újraépítette (4 HUD-próba:8 station+3 stock rebuild). A publication értesítésének elnémítása viszont tiltva hagyhatta a kamera közben épült gombokat; ezt a valódi fullscreen Lerakás, a6 zoomos UI-folyamat és a parent→false→publication→true unit igazolta. A végső kis presentation-only WorldReadinessBuilder csak a ténylegesen renderelt készséget használja render-szelekcióra; a matching állapotot továbbra is kizárólag a preparer birtokolja. Controller/parent update mindig frissít; a fullscreen action-pár külön a tényleges frame-publicationt követi, station/stock azon kívül marad. Viewport-változás ugyanazon controller-revízión is friss frame-publikáció. Nincs második readiness authority.

A kezdeti, még retained világ nélküli geometriai cél választása az aktuális frame célpoligonja, bounds/occlusion ellenőrzése és a meglévő WaterController.select után azonnali; retained/stale világ, kártya és elhelyezés gate-je sértetlen. A loading Semantics külön containert kapott: csak a Pálya betöltése státusz élő, a térkép állomás- és kártyafeliratai nem olvadnak hozzá. A csendes játékmenet állítását nem lazítottuk. A mentés, készlet, jutalom, RNG, szabály, Holdstég fallback, adatbázisséma és artwork production-forrása változatlan. [Részletes CI-zárójelentés és minden RED](../../../evidence/osveny-render-refactor/ci-closure.md).

### Végső azonos forrású A/B

**82 csoport × n=10 × két ág**,820 export/ág, minden megnevezett veszteség0. A581 production-fájl az egész mérés alatt változatlan. [Teljes82-csoportos táblázat, minden regresszióval](../../../evidence/osveny-render-refactor/ab-results.md), [összesítés](../../../evidence/osveny-render-refactor/ab-summary.json), [régi nyers export](../../../evidence/osveny-render-refactor/ab-old.json), [új nyers export](../../../evidence/osveny-render-refactor/ab-new.json), [idő/forrás/93 PNG manifest](../../../evidence/osveny-render-refactor/measurement-provenance.json), [veszteség és kamera ellenőrzés](../../../evidence/osveny-render-refactor/ab-validation.json). Medián / nearest-rank p95, ms.

| Pálya / route | Shell régi | Shell új | Tartalmas raw draw / empty hám régi | Ugyanez új |
|---|---:|---:|---:|---:|
| 50 út / cold-route | 298.8 / 853.9 | 17.2 / 109.5 | 1158.7 / 1623.0 | 1876.9 / 2285.2 |
| 50 út / warm-route | 187.2 / 329.9 | 21.5 / 93.1 | 881.6 / 1111.8 | 1385.2 / 1748.8 |
| 8 út / cold-route | 247.6 / 585.1 | 32.5 / 157.5 | 1045.5 / 2446.1 | 1925.4 / 4647.9 |
| 8 út / warm-route | 345.9 / 974.3 | 39.5 / 134.1 | 1111.4 / 1834.8 | 1424.8 / 2152.9 |
| 0 út / cold-route | 362.2 / 2818.0 | 48.8 / 398.7 | 1257.3 / 5286.8 | 1521.5 / 5047.2 |
| 0 út / warm-route | 511.5 / 1186.1 | 41.1 / 63.9 | 1278.4 / 2557.3 | 1217.0 / 2546.5 |

Az üres oszlop hámideje az `empty_board` végéig tart, nem tartalomrajz és nem pointer→draw. A shell nem tartalmas, interaktív világkép. A `draw_submitted` nem fizikai megjelenés.

| Alkony / Extended /3D /kártya ki /0,5× | Régi input→raw draw | Új |
|---|---:|---:|
| 50 út: útlerakás |334.7 /475.5|130.1 /211.1|
| 50 út:3×3 állomás |479.7 /721.0|449.4 /544.8|
| 8 út:3×3 állomás |249.3 /487.8|500.1 /740.6|

**Vegyes eredmény, nem általános teljesítménysiker.** A sűrű Alkony út medián61%-kal, shell94%-kal kisebb; a sűrű állomás480→449ms és p95721→545ms. Ugyanakkor50 hideg tartalmas1159→1877ms, meleg882→1385ms,8 utas állomás249→500ms; az üres cold hám1257→1521ms, warm1278→1217ms. A belépés/üres pálya és több kamera/p95 regresszió nyílt eredmény, nem elfogadott fizikai gyorsulás.

A640 új kameraművelet world/local/contour/image/clip/template munkája0. Ebből430 tartalmas, mindegyikhez egyező surface-hit retained report tartozik,0 új picture és0 friss terrain/fallback.140 művelet kamera-határ miatt elutasított,80 üres pályás (közös rész10); ezeket nem számoljuk sikeres tartalomrajznak. Az összesítő külön jelöli a tényleges mérőszámot, a n=0 rajzot nem helyettesíti kitalált draw-idővel.

Ubuntu/proot ARM64, Flutter3.41.4/Dart3.11.1 debug/JIT software Skia,412×892/DPR1, SQLite memória. Azonos seed466/revision42/serial8/készlet/állomások; azonos0/8/50 út és teljes nézet/kártya/zoom/protokoll. A régi és új a jelölt diagnosztikai renderága, nem két külön APK. A cold-route új route-katalógust jelent; processz/bundle/Skia cache meleg lehet. A shell nem tartalmas világ; draw-submission nem fizikai megjelenés. Engine/UI/raster unpaired, nincs kitalált művelet/GPU-párosítás. A lerakási ablak kész preview után indul; a beágyazott stage-idők nem összeadandók. A25%-os fizikai célt ez a software mérés nem igazolja. Mindhárom korábbi n=10 kör megmarad, köztük a [84ada91 nyers adatai bájtra változatlanok](../../../evidence/osveny-render-refactor/pre-ci-ab/parity.json).

### Forrás- és képi kapu, egy HUMAN és STOP

A végső owner-fókuszkör42PASS/1FAIL után csak az új teszt SemanticsHandle-lezárása igényelt teszthám-javítást. Utána a [lezáró23/23](../../../evidence/osveny-render-refactor/ci-owner-closure.log) sikeres: mind9 pending/error/cold, mind12 asset-readiness eset, hatnézetes seam és valódi main-menu képi próba. A4 HUD nulla-build/refresh-pozitív,6 zoomos teljes UI, V5 és új fullscreen action/selector/publication kontroll sikeres. A [teljes analyze](../../../evidence/osveny-render-refactor/ci-owner-analyze.log) tiszta115,2s; a514 CI Dart-cél formátuma0 változás (504 lib/test+10 integration/scripts). A teljes végső source/schema/test CI kötelező az aláírt APK előtt, nem előre állított siker.

A friss hatnézetes száraz textúrakontroll új eltérése0, megváltozott valódi vízmintája0; a negatív kontrollok továbbra is felismerik a beszúrt száraz rést és feltöltött vizet. A 3D1,17× és Holdstég új kivágását közvetlenül is újranéztük; az artwork/part/dock víznyílás megmaradt. [Régi/új azonos koordinátájú kivágások és teljes képek](../../../evidence/osveny-render-refactor/task-seams-report.md). A privát telefonos referencia hosszú csíkját a software fixture nem reprodukálta; **fizikai csíkelfogadás PENDING, USER ONLY**.

Minden tesztforrás, nyers szintetikus A/B és a jelen közös journal commit/pushja a végső build előtt történik. A manuális HUMAN normál `lib/main.dart`, profile, versionCode **131**, pinned signer és package `hu.elizerpist.hajnal`. A teljes exact-SHA kapu csak siker után enged APK-t; az első hibás kapu nem készített példányt. A végső Actions és átadás azonosítja az egyetlen aláírt APK-t, build SHA-t és SHA-256-ot. Build után csak signer/package/versionCode/hash és a `/storage/emulated/0/Download/fluvi` tulajdonosi letöltése ellenőrizhető; nincs új teszt, install, emulátor, post-build commit vagy publikálás.

Telefonos menet: főmenü **Térképdiagnosztika → Régi renderer → Mérés élesítése → Mérföldkövek**; ugyanazon mentésen shell/tartalmas kép, azonos pan/zoom, elért kép és Vissza, majd Térképnapló/Másolás. Főmenüből **Új renderer**, ugyanaz a menet n>=10 művelet/ág. Lerakáshoz mindkét ág külön azonos tesztmentésből/készlettel, a meglévő felhasználói pálya resetelése nélkül. Kertmozi–Vámpírkastély fű tört kamerán/két zoomon, Holdstég-kapu és híd/szurdok víznyílás, Régi/2D/Basic kontroll. [Rövid runbook](../../../evidence/osveny-render-refactor/README.md). Az átadás után **STOP**; rátelepítés és fizikai teljesítmény/csíkelfogadás **PENDING, USER ONLY**.
