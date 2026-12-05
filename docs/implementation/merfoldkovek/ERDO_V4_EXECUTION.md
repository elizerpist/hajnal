# Erdei pálya V4 – megvalósítási és architektúrakártya

Forrás: `HAJNAL_ERDO_V4_IMPLEMENTACIOS_PROMPT.md`, `ERDO_V4_ATVETEL.md` (E4-01–E4-10), `erdo-v4/LAPKAMOTOR.md`, `erdo-v4/probak.json`, `erdo-v4/*.png`, `assets/artwork/milestones/forest/catalog.json`; a projekt hét `docs/references/source-of-truth/*.png` képe. A referenciák tervek, a futtatásból származó képernyőképek önálló bizonyítékok.

A tartós állapot egyedüli írója `WaterBoardRepository`; a `WaterBoardStore` szerződés és a `WaterController` közvetíti a felhasználói szándékokat és az átmeneti célválasztást. A többállomásos gráf és maszkok tulajdonosa a Flutter-független `PathRules`. A kamera, közös képkocka, terep és állomásrétegek megjelenítési tulajdonosok; a kártya és a cél érintése ugyanabból a geometriából származik. A séma következő verziója őrzi a régi adatot, a jutalomelnyerést és a lapkaképet a lerakással közös tranzakció végzi. Az egyszeri képfeltöltés és a viewer megjelenítés utáni `shown` írása név szerinti jutalomhoz kötött.

A 800 sort meghaladó `water_board_view.dart` a pálya renderelésének és találati rétegeinek kompozícióját tartja egy helyen: nincs benne tárolóírás vagy gráfkeresés. Az önálló felelősségű frame-geometria, erdei terep és kártya külön fájlba került; a megmaradó nagy fájl méretét az egymáshoz vetített mozi-, út-, Semantics- és érintési rétegek indokolják. További bontásnál a mozivászon-réteg lehet külön renderer, ugyanazzal a közös vetítési és találati szerződéssel.

## Feladatok és elkülöníthető felelősségek

1. Először a `probak.json` vegyes forgatású pályáján a tényleges `WaterPage` és nyilak használatával rögzíteni a Basic 3D világállapotát, első képkockás út- és célmegjelenést, valamint a még nem igazolt okokat. Hideg/meleg render, stabil és belépő mezők. E4-02, E4-06. A javítás ezt követheti.
2. Független domainhatár: `milestone_definition.dart`, `path_rules.dart`, saját domain tesztek. Két állomás, közös gráf, D=3, négy kapu, ciklusok és ütközés. E4-07–08.
3. Független erdei katalógus és tereprajzi mag: új önálló `forest_*` domain/prezentációs fájlok és saját tesztjeik; a kilenc stabil FNV-változat, szomszédság, partok és a commitolt SVG-rétegek. E4-04–05. A végső bekötés a közös frame-be kerül.
4. A repository, Drift séma/migráció, `WaterBoardStore`, `WaterController` és tesztjeik: több állomás és név szerinti jutalom, tartós variáns/motor, atomicitás, régi mentés/reset. Az 1–3. feladat eredményére épül. E4-03, E4-07–09.
5. A közös `WaterBoardView`-kompozíció, `water_page.dart`, néző és felületi tesztek: Basic 3D regresszió, frame-világazonosítók, kártyák, célok, Extended és két független állomássor. E4-01–07, E4-10.
6. Integrációs és natív próba, tényleges képkocka- és eszközbizonyíték, teljes `scripts/ci_verify.sh`, sémaegyezés, majd commit, push, aláírt HUMAN-futás, vizuális ellenőrzés és azonos SHA-jú közvetlen APK letöltése. E4-01–10. Az iOS és a fizikai hardver hiányát külön jelölni kell, nem helyettesíti a widgetteszt.

Az 1–3. vizsgálata eltérő fájlhivatali határon párhuzamosítható. A megvalósítás nem kezdődhet meg a két reprodukciós útvonal dokumentálása előtt; a többi illesztés és az integráció sorrendi függőségű. A fail-closed architektúratesztet az alkalmazáskód módosítása előtt bővíteni kell.
