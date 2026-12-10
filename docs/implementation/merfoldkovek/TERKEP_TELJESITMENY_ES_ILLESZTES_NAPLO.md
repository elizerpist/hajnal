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

## A következő bejegyzés

1. Új javítás vagy implementációs prompt előtt olvasd el a teljes előzményt. Nevezd meg, melyik korábbi hipotézishez kapcsolódik a feladat, és milyen új bizonyíték vagy eltérő mechanizmus indokolja a következő próbát. Változatlan hipotézis és azonos eredmény esetén zárd le azt a kísérleti irányt.
2. Új jelöltnél a dátumhoz és alkalmazás-SHA-hoz rögzítsd a hipotézist, a tényleges kódváltozást és az összevont technikai ellenőrzés eredményét. A jelölt átadásakor a telefonos átvétel státusza **visszajelzésre vár**. Egy újabb mérésre várás ne tartsa fel az APK átadását.
3. A fizikai tesztet a tulajdonos végzi, és ő küldi a logot. Amikor megérkezik, ehhez a bejegyzéshez írd hozzá a műveleteket és időket, a telefonon észlelt tüneteket, a képi bizonyítékot, az eredményt és a nyitva maradt kérdést. A korábbi méréseket és sikertelen próbákat őrizd meg. Az egymást követő verziók így később is visszakereshetők.
