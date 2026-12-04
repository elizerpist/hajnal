# Kilátó és útépítés v1 – architektúra és átvétel

Forrás: `HAJNAL_KILATO_ES_UTEPITES_IMPLEMENTACIOS_PROMPT.md`, `kilato/utepites-mechanika.md`, a felhasználó pontosítása; Flutter-specifikáció 2., 4–5., 14.; részletes specifikáció 2., 6., 9., 25. Képi források: `kilato/Hajnal-agvalasztas.png`, `kilato/Hajnal-ut-elonezete.png`, `kilato/Hajnal-kilato-es-panda.png`, `assets/artwork/milestones/sea/lookout_start.svg`, `assets/artwork/milestones/sea/panda.svg` és a `docs/references/source-of-truth/` hét PNG-je. A korábbi galéria és szabad építés történeti; az új prompt az irányadó.

Architektúra: a v13 Drift-táblák az egyetlen tartós igazságforrás, írásuk a meglévő adattár tranzakciója. A közös tiszta Dart-szabály a kilátó helyét, kapcsolatokat, tájolásokat és kompatibilitást számolja. A vezérlő tulajdonolja a kiválasztást, előnézetet és folyamatban lévő mentést; a UI állapotot rajzol és szándékokat továbbít. A régi összeférhetetlen tábla csak kifejezett jóváhagyás után, a megmutatott állapot újraellenőrzésével téríthető vissza tranzakcióban. A megjelenítés csak a szabály nélküli, változtathatatlan `water_view_data.dart` értékeit kapja; ennek szűk határteszt-kivétele akkor szűnik meg, ha önálló megjelenítési szerződésre váltunk. A létező `WaterTileView`, tématokenek és vízháttér közösek. Nincs második úthálózati motor.

Sorrend: boundary és szabályteszt; domain és tranzakció; vezérlő és UI; régi adatok döntése; widget- és natív rátelepítési próbák; képernyőképek; teljes CI; commit, HUMAN kiadás és letöltés. A függő részek közös állapoton dolgoznak, ezért inline kivitelezés. Teljesítmény: a bejárás legfeljebb 49 mezőt érint; külön terheléses mérés nem szükséges.

| ID | Forrás / kódterület | Elfogadási feltétel | Ellenőrzés | Státusz |
|---|---|---|---|---|
| UT-01 | prompt 2; SVG, UI | Kilátó, egy panda és nulla készlet, referenciának megfelelő helyzet | widget és képernyőkép | DONE |
| UT-02 | prompt 3; domain | Összes él, forgatás, kapcsolódás, ütközés, hurok, közös cél és záródás három alakra | domain teszt | DONE |
| UT-03 | prompt 4 és két telefonos kép; controller/UI | T mindkét szabad vége választható; előnézet és készlet, külön megerősítés | widget és két képernyőkép | DONE |
| UT-04 | prompt 3–4; domain/UI | Kihagyott ág, közös cél, egyetlen helyes forgatás és előzetes figyelmeztetés | domain és widget | DONE |
| UT-05 | prompt 5; controller/store | Előnézet költés nélkül; verseny, rollback és újranyitás biztonságos | controller és adattárteszt | DONE |
| UT-06 | prompt 5; v13 adattár/UI | Régi táblák megőrzése, halasztás, atomikus és idempotens visszavétel; reflexió megmarad | fájlos migrációs és rollback teszt | DONE |
| UT-07 | prompt 4; UI, dashboard | Fizikai és szemantikus kiválasztás, reszponzív gombsor, dashboard és reflexió | widget, navigáció, képernyőképek, boundary | DONE |
| UT-08 | prompt 6; Android, CI | Aláírt rátelepítés és újraindítás; előnézet adatbázisor nélkül, jóváhagyás után helyes adat; nyilvános HUMAN APK | natív próba, CI, SHA és letöltés | PARTIAL – a helyi és natív próbák előkészítve, online futás és letöltés a push után |

Bizonyíték: `test/milestones/`, `test/architecture/milestones_boundary_test.dart`; 412×892 widgetrender: `verification/utepites-start.png`, `verification/utepites-agvalasztas.png`, `verification/utepites-elonezet.png`. Az aláírt natív próba előnézet és véglegesítés állapotát külön is rögzíti; a HUMAN kiadás ellenőrzése csak push után lehetséges.
