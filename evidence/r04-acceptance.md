# R04 – architektúra és átvétel

Forrás: a felhasználó R04-feladata; `docs/implementation/merfoldkovek/HAJNAL_MAP_R04_JAVITASI_TERV.md` (bd09242); `docs/implementation/merfoldkovek/TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md`; `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md` 5. és 14. fejezet; a naplóablak szemléltető referenciája `docs/implementation/merfoldkovek/terv/r04-terkepnaplo.png`.

## Szerkezeti kártya

A mentett világ forrása a meglévő store és tranzakció; a kamera és szerkesztési állapot tulajdonosa a `WaterController`, a vetítésé a `BoardCamera`. A terepi cella-, él- és sarokrészek egyetlen szabályrendszerét a `ForestBlockCache` és a meglévő katalógus adja; a generátor ugyanezt készíti elő csomagoláskor. A dekódolt képeknek megjelenítési életciklusa van, amelyet a kompakt és teljes nézet megoszt. A diagnosztikai munkamenet az egyetlen tulajdonosa a műveletek időzítésének és exportjának, a renderer csak a ténylegesen beadott rajz tényét jelenti. A panel modellt jelenít meg és a meglévő vágólapadaptert használja. Az alkalmazáskód adatútja változatlanul UI → vezérlő → store → repository; nincs új tartós írási út. A nagy meglévő fájloknál az R04 megtartja a jelenlegi tulajdonosokat: a `forest_geometry` a közös terepszabály és összeállítás, a `water_board_view` a jelenet és asset-életciklus, a `water_page` a felület és a bemenet, a `board_diagnostics` a műveleti munkamenet tulajdonosa. A csomagformátum külön `core/forest_template_archive.dart` egység. A későbbi bontás sorrendje: a diagnosztikai sorok tiszta formázójának kivétele, majd a jelenet-erőforrások koordinátorának kivétele a nézetből, végül a képernyő részpaneljeinek szétválasztása; ezeknél a jelenlegi publikus viselkedést és a határteszteket meg kell tartani.

## Elfogadás

| ID | Forrás és érintett terület | Feltétel | Igazolás | Állapot |
| --- | --- | --- | --- | --- |
| R04-1 | Terv 1.; `forest_picture_catalog`, `water_board_view`, `forest_terrain` | Mentett és új út/állomás ténylegesen rajzol, egy mellékasset hibája nem tiltja a többit, célzott újrapróbálás, életciklus és közös vetítés megmarad | Éles csomagolt assetes natív próba, render- és pixeltesztek négy nézetben | PARTIAL |
| R04-2 | Terv 2.; `forest_geometry`, generátor, bundle, `hajnal_app`, `water_page` | Csomagolt, reprodukálható katalógus; hideg/meleg út, a kezdőlapi érintéstől külön első használható felület és tényleges első rajz; futáskor nincs teljes sablongyártás | Generált adat ellenőrzése és integrációs mérés | DONE |
| R04-3 | Terv 3.; controller/store, `board_diagnostics`, festő | Egy azonosító végigköveti az elfogadott műveletet, revíziót és cél tényleges rajzát; hibák és elavult/kimaradó eredmények őszinték | Operációs, festői, késleltetett és hibás assettesztek | PARTIAL |
| R04-4 | Terv 4. és `terv/r04-terkepnaplo.png`; `board_diagnostic_console`, `board_diagnostics` | Egy görgethető lista és másoló gomb; tétlenségben változatlan; max. 32 lezárt és 8 KiB UTF-8; belépés megőrzése | Widget- és exportteszt, referencia szerinti képernyőellenőrzés | DONE |
| R04-5 | Terv réteghatárok; `test/architecture` | Egyetlen állapot- és szabálytulajdonos, függőségi irány és UI-határok érvényesek | Önálló architektúrateszt és kódvizsgálat | DONE |
| R04-6 | Felhasználói kérés és terv; journal, GitHub Actions | Összevont ellenőrzés rögzítve, commit és push, pontos SHA-ra sikeres HUMAN, aláírt rátelepíthető APK és SHA-256 | Teljes ellenőrzés, Actions és APK fájlellenőrzés; telefonos teszt a tulajdonosé | PARTIAL |

## Előkészítés és javasolt munkahatárok

Az alap a `5da4ed855aecaf802977c4d2f6dccd7e875b07e0` commit; a munkafa új helyi ága `feat/map-r04`. A meglévő commitolatlan bizonyítékok változatlanul megmaradtak. A részterületek a következők: (1) a reprodukálható csomagolt geometria és katalógusellenőrzés; (2) képenkénti előkészítés, életciklus, hibák és valódi rajz; (3) a belépéstől követett műveleti napló és az egyetlen másolófelület; (4) együttes integráció, a régi rátelepítési hiba kivizsgálása, összevont ellenőrzés és HUMAN-kiadás. Ezek közös képkocka- és műveleti szerződésre támaszkodnak, ezért egyetlen teljes csomagként kell átvenni őket.

A `d111c1f` sikertelen futásának megőrzött bizonyítékaiban a `+1 lapka` felirat külön szemantikai elem lehet; `enabled=true`, `clickable=false` értéke önmagában nem bizonyít hibát. A tényleges vezérlőt, a kiválasztott típust, az egyszeri koppintás jelútját és a megfelelő készletsort a kész jelölt natív ellenőrzésében kell együtt követni. Bizonyíték: `evidence/r04-prior-failure/`, [Actions 47723105231](https://github.com/elizerpist/hajnal/actions/runs/47723105231). A pontos ok továbbra is nyitott.

## Folyamatban lévő ellenőrzés

A R04-kód és a 31 artworkre bontott, 2480 sablont tartalmazó generált adat a munkafában van. A generálás két futása fájlonként azonos SHA-256-ot adott. A hibás és beragadt mellékassetre, a tényleges festői visszajelzésre, a részleges hideg/meleg betöltésre, az útillesztés négy nézetére és a kamera alatti geometria-megtartásra célzott próbák sikerültek. Az architektúra- és mérföldkőfuttatásban 595 próba sikerült, egy régi Kertmozi-teszt első képkockás dekódolási feltétele elbukott; a nem blokkoló készültséghez igazított teszt mindkét mérettel külön átment. A teljes statikus elemzés tiszta, a generált adatbáziskód és a 18-as séma változatlan. Naplók: `/data/data/com.termux/files/home/tmp/r04-technical-evidence/r04-acceptance-ci2.log` és `r04-verification-final.log`. A GitHub teljes `verify` feladata sikerült; a natív `+1` jelút az első jelöltben igazolt, de a teljes HUMAN-feladatot a javított teszttel újra kell futtatni. A korábbi `evidence/` tartalmat a tesztfutáshoz külön bind mount védi.

Az alkalmazáscommit `7e8125f6589609ac424763f9f7f404c45afb618e`; a [HUMAN-futás](https://github.com/elizerpist/hajnal/actions/runs/47803923702) `verify` feladata sikeres, 949 teszt átment. A natív feladat később sikertelenül zárult.

Az aláírt jelölt azonosítója `hajnal_S0_HUMAN_7e8125f65896.apk`, SHA-256: `0c80c29379275f48c1423c38bb0f9827d969a33ac945c44535eba47c94d99f90`. A letöltött példány a jelölt metaadatával egyezik; a sikertelen HUMAN-feladat miatt az APK nem átadott.

A `7e8125f6589609ac424763f9f7f404c45afb618e` [natív futása](https://github.com/elizerpist/hajnal/actions/runs/47803923702) a kiválasztott Egyenes készletét egyetlen koppintással 1-ről 2-re növelte, és a Kilátó tényleges rajzát is naplózta. Ezután a teszt a már automatikusan kijelölt cél régi „választható útvég” címkéjét kereste, miközben az „előnézet” állapotban volt; a teljes HUMAN-feladat ezért sikertelen, az APK nem átadott. A teszt a meglévő előnézetet ezután felismeri.
