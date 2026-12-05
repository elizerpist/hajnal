# Erdei Mérföldkövek V5 · átvétel

A tervezési csomaghoz négy kész állomásgrafika, két kész fotó, a képek négyzetes kártyái, hat képernyőterv, a telefonképek mérése és futtatható referenciaellenőrző tartozik. Az első táblázat ennek az átadását, a második a következő Flutter-megvalósítás állapotát rögzíti. Az implementáló agent a valós képernyő és mérések elkészülésekor frissítse a hozzájuk tartozó sort.

## Grafikai és tervezési átadás

| ID | Eredmény | Ellenőrzés | Állapot |
|---|---|---|---|
| A1 | Kilátó és Fényszövő 1×1 és 2×2. Négy talaj, öt szerkeszthető SVG-kellék, négy átlátszó PNG. | [Rajzok](erdo-v5/GRAFIKA.md), a 10 rajzi kapu és a 4 footprint megfeleltetése. | DONE |
| A2 | Két szélig érő fotorealisztikus, 1080×2412-es telefonkép és két 512×512-es saját kártyakivágás. | [Képforrás és kivágás](erdo-v5/GRAFIKA.md), automatikus méret-, pixel- és kártyaellenőrzés, vizuális összevetés a motívumokkal. | DONE |
| A3 | A két eltérő irányú nyereményperem és a mini kártya külön rajzolási hibájának diagnózisa. | Két 920×2048-as valódi telefonkép, forrásméretek, renderkód. [Mérési lap](erdo-v5/KEPNEZO.md) | DONE |
| A4 | Alternatív térképmód, öt fullscreen-állapot és a jelenlegi kártyás minta. | [Képernyőtervek](erdo-v5/FULLSCREEN.md), azonos élhossz 196 cellán, 6 képernyőméreten és két vetítésben. | DONE |
| A5 | Üres gyökér, kapuk, migráció, törlés/újrakötés, átvételi próbák és fejlesztési átadás. | [Megbízás](HAJNAL_ERDO_V5_IMPLEMENTACIOS_PROMPT.md) · [példák](erdo-v5/probak.json) · [ellenőrző](erdo-v5/verify_design.py). | DONE |

A grafikai ellenőrző a repó gyökeréből futtatható Python 3 és Pillow használatával.

```sh
python3 docs/implementation/merfoldkovek/erdo-v5/verify_design.py
python3 docs/implementation/merfoldkovek/erdo-v4/verify_assets.py
```

A két eredeti felhasználói telefonképet tartalmazó könyvtár a V5-ös ellenőrzőnek a `--screens` kapcsoló után adható át. A reprodukciós bemenet a két SHA-256-tal azonosított felvétel, az élcsíkok a dokumentációban is megnyithatók.

## A nyolc felhasználói pont Flutter-átvétele

| ID | Felhasználói forrás | Kódterület | Átvételi feltétel | Bizonyítás | Állapot |
|---|---|---|---|---|---|
| V5-01 | „rambó alján és tetején”, „holdhorgász két oldalán”, „egyiknek se legyen neve” | RewardPage, felhívó és minden képforrás | Minden portré aránytartó, szélig ér, címpill nélkül jelenik meg. A visszagomb elérhető, a fotó megtekintésének könyvelése helyes. | P1, P2, N1 | PARTIAL |
| V5-02 | „kilátó assetet újból ... fotorealisztikus ... ugyanolyan méretű” | Erdő-katalógus és jutalomroute | A Kilátóról az új fotó nyílik. A panda a tó felé néz a két hegy között. A kártya ugyanennek a fényképnek a kivágása. | P1, P2, U1 | PARTIAL |
| V5-03 | „Korábban lerakott tile-ok legyenek kijelölhetőek, és törölhetőek” | PathRules, WaterController, WaterBoardRepository, érintés és HUD | Bármely út vagy teljes helyszín kiválasztható és külön művelettel törölhető. Készlet pontos, levált ág megmarad, visszaköthető. | D3, D4, U2, N1 | PARTIAL |
| V5-04 | „ki-be kapcsolja ... a nyeremény preview-okat” | WaterGame, controller, mindkét térképmód | Egy szemkapcsoló minden térképi kártyát elrejt és visszaad, jogosultság szerinti állapotban. A választás újranyitás után megmarad. | P3, U3, N1 | PARTIAL |
| V5-05 | „1 px távolság a keret és az asset közt” | StationCardArt | Nulla belső rés az egyenes éleken és a sarkokban. Színes és zárolt kártya is megfelelő. | P3 | PARTIAL |
| V5-06 | „a térképen ne legyen semmi ... először ... random”, új füves 1×1 és hegyes-tavas 2×2 Kilátó | Perzisztált gyökér, jogosultság, kamera és render | Üres kezdés és reset. A méretre koppintás érvényes véletlen pozícióba teszi az egyetlen Kilátót. Régi utak eredeti helyen maradnak. | D1, D2, D4, U1, N1 | PARTIAL |
| V5-07 | Szövőszék, neonfonalakból sarki fény. Helyszín 1×1/2×2 és egyező stílusú telefonos nyeremény | Állomáskatalógus, kapugráf, render, archívum | Mindkét valódi grafika működik. A többi állomással együtt elhelyezhető. Szürke kártya, elérésre színes és nyitható, tényleges megnyitással bemutatott. | D3, P1, U1, N1 | PARTIAL |
| V5-08 | „alternatív fullscreen ... ikonok”, „több négyzetből ... ne legyen zoom out” | BoardFrame/Projection, kamera, WaterPage, HUD, minitérkép | Váltható az eredeti nézet és fullscreen. Nagyobb rajzterületen több cella, azonos lapkaméret. Előírt ikonsorrend, állomás-méretlerakás és útműveletek. | C1, C2, U2–U4, N1 | PARTIAL |

A nyolc sor `PARTIAL`: a V5-ös megvalósítás és célzott widget-, domain-, migrációs és képpontpróbák elkészültek, de a teljes CI, a HUMAN-jelölt Androidon végzett natív rátelepítése és a publikált bináris ellenőrzése még nem igazolt. A készülékes hiányokat nem helyettesítik a Flutter-widgetképek. A kiinduló hibák mérései: [`evidence/v5-baseline/README.md`](../../../evidence/v5-baseline/README.md); a javított render és életciklus bizonyítékai: [`evidence/v5-fixed/README.md`](../../../evidence/v5-fixed/README.md). Az alkalmazott terv és állapottulajdonosok: [`evidence/v5-plan.md`](../../../evidence/v5-plan.md).

## Futtatandó alkalmazáspróbák

| ID | Megadott próba és elvárt eredmény |
|---|---|
| D1 | Friss DB, betöltés, aktív készlettel vagy anélkül. Nulla út/állomás/cél. A Kilátó telepítése előtt az út és további állomás parancsa a repositoryban is visszautasított. Mindkét méret, az összes szabályos horgony és négy pályaszél. Injektált indexszel az első és utolsó jelölt is elérhető. Újratöltés és eszközforgatás után azonos kulcs, méret, koordináta. Dupla tap és két controller párhuzamos kérése mellett is egy gyökér. |
| D2 | Valós v16-os SQLite fájl és korábbi migrációs lánc. Régi üres/készlet-only, régi út-only, állomás-only, két méretű Kertmozi és Holdstég, megtekintett jutalom, valamint gyökérütközéses régi szabad pálya. Meglévő érvényes pálya pontosan egy (4,6)-os 1×1 gyökeret kap. Ellenőrizd a sorokat, készletet, revíziót, vizuális magot, megtekintést, motorbeállításokat, az új séma dumpját és backup/restore körutat. Külön fixture a V5-ben törölt gyökér és megmaradt utak újraindítására. Félbeszakított migráció újranyitáskor konzisztens eredményre jusson. |
| D3 | [network fixture](erdo-v5/probak.json). A harmadik egyenessel elérhető a 2×2-es Fényszövő, a túlsó kapu után folytatható az út. Töröld a (6,6) útlapkát. A (7,6) és (10,5) darab helye, típusa és vizuális adata megmarad, jutalom szürkül, archívum megnyitható. Kösd vissza egyetlen úttal. Színes kártya, ismételt jutalom nélkül. További esetek: kör második lehetséges megközelítéssel, eltérő forgatások, négy állomás együtt, mindkét méret, valamennyi nem-gyökérkapu, határ és dokumentált D=3 szabály. |
| D4 | Út törlése még egyszer, ugyanoda telepített azonos típusú új út régi törlésparancsa, két eszközparancs ugyanarra a revízióra, megszakítás a törlés és visszaadás között. Mindig csak az aktuális példány törlődhet, visszatérítés legfeljebb egyszer. 2×2 állomás négy mezőjéről kiválasztva egy sort töröl, újra lerakható. Gyökértörlés után maradék hálózat szerkeszthető. Új gyökér szabad keleti iránnyal vagy egyező nyugati porttal, teljesen elfoglalt pályán érthető visszajelzés. Reset után 0 lefoglalt mező, készletbe csak a ténylegesen lerakott utak kerülnek, archívum és szem-beállítás megmarad. |
| P1 | 920×2048-as valódi képarány, valamint 16:9 / 20:9 körüli portré és fekvő kivágás. Négy teljes kép, töredékes DPR is. Feltűnő háttérszín és ettől eltérő homogén fedő fotó használatával a render négy külső élén nulla háttérpixel, 1:1 képarányú tesztminta kör alakú részlete kör marad. A fotó az OS-ikonok mögött is látható, nincs címpill, a visszagomb biztonságos és felolvasható. A valódi képek fontos elemei a céltelefonon láthatók. |
| P2 | Késleltetett dekódolás, korai visszalépés, megszakított vagy takart átmenet, megjelenítés után újraépítés, ismételt megnyitás, offline dekódolási hiba. Csak az első ténylegesen megjelenített, jogosult képkocka után íródhat `shown`; az előzetes route-visszalépés nem fogyasztja el. Megszerzett archív kép útmegszakítás és reset után is nyílik. |
| P3 | 32 dp-es kártya eltérő világos/harsány tesztképpel, eltérő kerettel, 1×, 2×, 2,625× és 3× DPR-en. A görbe normálisa mentén és négy egyenes élen a keret utáni pixel képpixel vagy az élsimítás szerinti keverék. Üres belső alapszíngyűrű nincs. Ellenőrizd színes/szürke kártyán és képernyőolvasóval. Kikapcsoláskor sem festés, sem hit, sem semantics node. A kártya helyén a térkép kapja az érintést. |
| C1 | Ugyanaz a mentés, motor, perspektíva és elsődleges világfókusz. Mindkét nézetben ugyanannak a közeli és távoli cellának mind a négy sarkát mérd. Képernyő-eltolást levonva ≤1 fizikai px különbség. 2D fixture 412×892 dp, 380 dp kártya, 54,285714 dp lapka, teljes sor 7→14. Ismételd 320×568, 360×800, 430×932, 800×360 és 768×1024 ablakon is. 3D-ben távoli és közeli élek, fordított találati koordináta, plusz, kártya, állomástalppont és a világ szélén levágott többmezős figura is egyezzen. |
| C2 | Kamera minden irányba, világ négy széle, töredékmező, szélső gyökér, minitérkép láthatósági poligonja, HUD által fedett alapterület. A látható és a valóban érinthető hely egyezzen. Pásztázással minden foglalt mező és jogosult plusz szabad területre hozható. 3D pan után már az első frame-en ugyanaz az orientáció, a jogosult lila poligon és plusz jelen van, mode flip nem szükséges. Mérd hideg képkockán és felmelegített cache mellett is. |
| U1 | A rendes dashboard-belépőből kezdd üresen. Kilátó méret, közvetlen deploy, képkártya. Utána helyezd le a három jutalomállomást, építs utat, nyisd meg a négy fotót. Ellenőrizd külön a Kertmozi vásznát, a Holdstég pallóit és a 2×2 Kilátón látható egyetlen pandát. A Fényszövő táblarajzát és fotóját vesd össze a [grafikai jegyzékkel](erdo-v5/GRAFIKA.md). |
| U2 | Topbar sorrend és állapotikonok, minimap négy oldali nyila, jobb szélső helyszínsorrend, azonnali méretlerakás, alul három készlet és csak érintésre nyíló Forgatás/Lerakás; lerakott darabhoz Törlés/Bezárás. Egymás utáni gyors koppintások, duplakopp, foglalt állomás fókuszálása, hibás parancs, nézetváltás kijelölt cél és közben érkező DB-frissítés mellett. A léptetett térkép, aktív cél és panel visszatéréskor a megfelelő helyen marad. |
| U3 | 2 megjelenítési mód × 2 motor × 2 vetítés × 2 kártyaállapot összesen 16 kombinációban. Állapotváltások, jutalomroute megnyitás/vissza, rendszer-vissza helyi panelben, forgatás, folyamat újranyitása. A megjelenítési módhoz ne kelljen új board controller vagy új jutalomlekérdezési rendszer. |
| U4 | Kis képernyő, fekvő, nagy szövegmérték, notch, háromgombos és gesztusos Android, biztonságos iOS terület. A jobb sín, a mini négy nyila, a méretválasztó, törlés és forgatás elérhető. Az ikonoknak magyar akadálymentes nevük és megfelelő állapotuk van. Képernyőolvasós út teljesítése elrejtett kártyákkal és térképi törléssel is. |
| N1 | Korábbi nyilvános, aláírt HUMAN APK-val készített régi világ, rátelepítés azonos csomagazonosítóval és aláírással adatürítés nélkül, majd hideg újranyitás. Külön friss telepítés, jutalomroute a két állapotsávval, új gyökér és szemállapot ismételt indításnál. Ments valódi képernyőket kompaktról, 2D/3D fullscreenről és cím nélküli jutalomról. Az aláírás, a build SHA, a változatlanul továbbadott tesztelt APK SHA-256-ja és a közvetlen publikus URL egyezzen. |

A célzott vizsgálatokat és létrehozott SVG/PNG dekódolását a szokásos Flutter tesztbejárat, sémaellenőrzés és Android-folyamat is fedje le. A V4 regressziókban szereplő mozivászon, érintési sorrend, első-frame plusz, kilenc útváltozat, méretválasztás, egyszeri nyeremény és rátelepítés továbbra is átvételi feltétel. A csomag zárásakor rögzítsd az alkalmazás SHA-ját, környezetét, tesztparancsait, az eszközfelvételek repohelyét, a HUMAN-futást és a közvetlen APK előállításának eredményét. A tervezési commit és az alkalmazáskiadás külön SHA-val rendelkezik.

## Felhasznált alapreferenciák

A [részletes specifikáció](../../HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO.md) 3.1., 6. és Screen 21 része, a [Flutter specifikáció](../../HAJNAL_FLUTTER_SPECIFIKACIO.md) 5., 13. és 21. fejezete, a [valós HTML](../../../html-prototypes/offline-ui/index.html) mérföldkő- és archívumkomponensei, valamint a [V4 appképek](verification/erdo-v4-app/README.md) adják a hátteret. A legfrissebb felhasználói megfigyelés határozza meg az üres indulást, a képek címtelenségét és a választható megjelenítést.

A közös vizuális referenciák a `docs/references/source-of-truth/` könyvtárban találhatók.

- [logo.png](../../references/source-of-truth/logo.png)
- [onboarding.png](../../references/source-of-truth/onboarding.png)
- [designnkovetelmenyek.png](../../references/source-of-truth/designnkovetelmenyek.png)
- [checkin_visszaeses_panik.png](../../references/source-of-truth/checkin_visszaeses_panik.png)
- [haladas_naptar_stat.png](../../references/source-of-truth/haladas_naptar_stat.png)
- [eszkozok_12lepes_naplo.png](../../references/source-of-truth/eszkozok_12lepes_naplo.png)
- [sponzor_profil_beallitasok.png](../../references/source-of-truth/sponzor_profil_beallitasok.png)

A két V5-ös jutalomkép kompozíciós referenciája az app `welcome.png` képe és **A sarki fény szövője.png** című korábbi alkotás. A fotó és a térképi kezelőfelület külön grafikai felhasználás. [Forrás, renderelés és export](erdo-v5/GRAFIKA.md)
