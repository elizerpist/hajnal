# Alkony: architektúra és átvétel

Forrás: felhasználói megbízás és `docs/implementation/merfoldkovek/HAJNAL_ALKONY_MAP_IMPLEMENTATION.md` (36edc5f), vizuális irány `docs/implementation/merfoldkovek/terv/HAJNAL_ALKONY_PREVIEW.jpg`; a telefonos és R01–R04 előzmény `docs/implementation/merfoldkovek/TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md`. A képlap tájékoztató; az elfogadási kép a valódi térképrender. Specifikáció: `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md` 5., 14. szakasz, `docs/HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO.md` 9. fejezet.

## Szerkezeti kártya

A tartós világ egyetlen forrása a meglévő store/repository; írása változatlanul a vezérlőn és meglévő tranzakción megy át. A kamera és szerkesztési állapot tulajdonosa a WaterController. Az egyszeri témaválasztást a WaterPage birtokolja, sem mentésbe, sem világgeometriába nem kerül. A klasszikus ForestCatalog és ForestBlockCache marad a geometriai forrás; a megjelenítési assetfeloldás témánként változik. A dekódolt képeket a meglévő korlátos ForestPictureCatalog kezeli. A BoardDiagnostics az egyetlen műveleti nyomkövető; a festő csak mért számlálókat és ténylegesen beadott képeket jelent. UI → vezérlő → store → repository irány és meglévő vágólapfelület megmarad. A nagy WaterPage a shell és helyi állapot, WaterBoardView a jelenet és eszközéletciklus, ForestGround a rajz, ForestGeometry a meglévő közös pályageometria tulajdonosa; szétválasztás most a feladat által tiltott széles refaktor volna.

| ID | Forrás / kódterület | Átvétel | Igazolás | Állapot |
| --- | --- | --- | --- | --- |
| ALK-01 | Terv 2.; BoardDiagnostics, controller, painter | Egyetlen eseményvezérelt, korlátos másolható nyom; csak valós út/állomás művelet, pontos revízió, cél, időszakaszok és számlálók; tétlenségben néma | Egység-, widget-, rajzteszt, inaktivitásvizsgálat | DONE |
| ALK-02 | Terv 2.; régi render | Azonos kamerás 0/20/50 pálya, offscreen-pár, állomásos és 2D/3D, hideg/meleg mérés; H1/H2/H3 bizonyítékkal | Reprodukálható fixture, mérési táblázat; emulátor nem fizikai mérés | PARTIAL |
| ALK-03 | Terv 2.; forest_terrain | Csak bizonyított H1 esetén célzott culling; ellenkező esetben ellenbizonyíték és spekulatív módosítás nélkül | Számlálók és pixel/illesztési regresszió | DONE |
| ALK-04 | Terv 3.; WaterPage, katalógus, assetek | Akadálymentes Régi/Alkony, alapértelmezett Régi; 2D/3D és shell alatt megtartott állapot, változatlan mentés, kamera, geometria | Widget-, geometria-, állapot- és assetteljesítési teszt | DONE |
| ALK-05 | Terv 3.; forest_terrain, WaterBoardView | Alkony víz, assetek és vastagabb ibolya partfal, Basic és Extended teljes lefedettséggel; váltás blank és elavult eredmény nélkül | Assetbeolvasás, fókuszált render/pixelteszt és azonos kamerás 2D/3D A/B képek | DONE |
| ALK-06 | Terv 4.; architecture, journal, CI | Réteghatárok, összevont célzott teszt, mérések és napló; normál aláírt, rátelepíthető HUMAN vagy konkrét átadási kapuhiba és futáslink | Architektúrateszt, analyze, fókuszált tesztek, Actions/kiadási kapu | BLOCKED |

## Ellenőrzési eredmény és nyitott tételek

- ALK-01: az in-memory Drift adatbázissal, tényleges felületi koppintással indított állomás- és útlerakás ugyanazon revízióhoz tartozó célassetének beadása igazolt; a másolat tétlenségben változatlan. A 109 próbás összevont futás tartalmazza a korlát- és sikerteszteket.
- ALK-02: a rögzített 0/20/50 út, 0/2 állomás, 2D/3D és távoli út párok öt-öt meleg festést mérnek. A hideg/meleg eredmény önálló cache-mikromérés; öt ismételt, azonos viewporton végzett teljes hideg/meleg felületi művelet nem történt. A telefonos profil és az összevethető UI/raszter-képkocka a terv szerint nyitott. A minták és azok korlátai a journalban és a mellékelt naplókban vannak.
- ALK-03: a számlálók valóban bizonyították a képernyőn kívüli beadásokat. Az új térbeli index a metsző többcellás elemeket és rajzsorrendet tartja; egy helyi új út egy indexcellát módosító próbája és a régi pixelillesztési próbák sikeresek.
- ALK-04: az azonos állapotú A/B render, az oda-vissza váltás, a lassú váltás megszakítása, a hiányzó asset melletti régi kép és a shell/2D/3D állapottartás próbája sikeres. A régi assetek, a séma és a geometriaforrás nem módosult.
- ALK-05: a teljes assetkészlet becsomagolása és dekódolása, valamint a 3D-s A/B render sikeres; mind a négy végleges A/B kép a látható bélyegképek betöltését bevárva készült. A fizikai képi átvétel a tulajdonosé.
- ALK-06: a teljes statikus elemzés tiszta, 109 összevont helyi próba sikeres, a 423 Dart-fájl CI-formázási ellenőrzése sikeres. A workflow `build-human` és `human-apk` feltétele kizárólag `push` és `refs/heads/build/starter`; a terv tiltja ennek megkerülését. A 7d14af3 GitHub-futtatása 974 sikeres és 4 sikertelen próbával állt meg; a négy hibát javítás után tartalmazó 15 célzott és 91 további regressziós próba helyben sikeres. A javított fejlesztői SHA Actions-ellenőrzése a push után következik; aláírt, rátelepíthető Alkony APK addig nincs.
