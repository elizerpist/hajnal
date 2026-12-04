# Víztábla v0 – architektúra és átvétel

Forrás: `HAJNAL_VIZTABLA_V0_IMPLEMENTACIOS_PROMPT.md`, a felhasználó pontosítása; Flutter-specifikáció 2., 4–5., 7. szakasz; korábbi specifikáció 6., 9., 21. és 25. szakasz. Vizuális referencia: `fomenu-belepo.webp`, `viztabla-v0.webp`, valamint `docs/references/source-of-truth/` hét kötelező PNG-je. A korábbi mérföldkő-képernyő helyett a legújabb kifejezett víztábla-követelmény irányadó.

## Architektúrakártya és terv

- Egyetlen tartós igazságforrás: Drift készlet- és foglaltmező-táblák; kizárólag a víztábla-adattár írja. Tranzakcióban készletellenőrzés, készletcsökkentés és egyedi pozíciójú beszúrás, hiba esetén visszagörgetve.
- Tiszta Dart-logika: pályaméret és koordináták a domainben, típus és tájolás az adattárszerződésben; nincs meglévő hasonló lapka- vagy koordinátamotor (`rg` vizsgálat). A UI csak típus/forgatás átmeneti állapotát és szándékokat kezeli. Vezérlő → adattár interfész → Drift adapter; a megjelenítés csak mentett állapotot kap. Hibát a vezérlő ad vissza.
- A dashboard saját `DashboardLayout` geometriáját és a meglévő téma/gomb tokeneket használjuk; a homok és út közös SVG-renderelője az egyetlen új rajzoló. Szolgáltatás a meglévő alkalmazásösszekötésen keresztül, útvonal-életciklus követéssel.
- Sorrend: architektúrahatár- és domain/adattárteszt; séma és tranzakció; widget és navigáció; migráció és teljes ellenőrzés; két képernyőkép; commit, push, HUMAN ellenőrzés és letöltés. A részek egymásra épülnek, inline kivitelezés.

| ID | Forrás / kódterület | Elfogadási feltétel | Ellenőrzés | Státusz |
|---|---|---|---|---|
| VIZ-01 | prompt 1; dashboard, app, víztábla UI; `fomenu-belepo.webp`, `viztabla-v0.webp` | Középre igazított belépő, visszaút; kártyahúzás és reflexió változatlan; reszponzív, görgethető oldal | widgetpróba, képernyőkép | PARTIAL – widgetpróba sikeres; natív húzás és panelnyitás újbóli ellenőrzése folyamatban |
| VIZ-02 | prompt 2; domain, UI | Üres 7×7, nulla készlet, pontos koordináták és lekerekített határ | domain/widgetpróba, üres képernyőkép | DONE |
| VIZ-03 | felhasználó és prompt 3; controller/store/UI | +1 kiválasztott lapka, egy koppintásos lerakás távoli sarkokban | widget- és adattárteszt | PARTIAL – widget- és adattárpróba sikeres; HUMAN-eszközpróba folyamatban |
| VIZ-04 | prompt 3–4; SVG-k és közös renderer | Három típus, külön készlet, forgó út és változatlan homok; azonos előnézet/tábla | widgetteszt és képernyőkép | DONE |
| VIZ-05 | prompt 2–3, 5; domain/store | Foglalt/üres visszajelzés, külső pont figyelmen kívül, versenyhelyzetben konzisztens mentés | koordináta- és konkurenciatesztek | DONE |
| VIZ-06 | prompt 5; Drift és migráció | Újranyitás után állapot, 12→13 additív migráció a korábbi adatokkal | adattár- és migrációs teszt, sémagenerálás | DONE |
| VIZ-07 | architektúrakapu | Réteghatárok és kizárólagos írás, közös renderelő | boundary suite és ellenőrzés | DONE |
| VIZ-08 | prompt 6 és felhasználó | célzott és `scripts/ci_verify.sh`, pontos SHA HUMAN kiadás és rátelepíthető letöltés | teszt, CI, APK SHA-256 | PARTIAL – célzott és teljes helyi ellenőrzés kész (404 teszt, analízis, generálás, séma); HUMAN kiadás és letöltés folyamatban |

Bizonyíték: `test/milestones/`, `test/architecture/milestones_boundary_test.dart`, `test/architecture/dependency_graph_test.dart`; 412×892 widgetrender: `verification/viztabla-dashboard.png`, `verification/viztabla-empty.png`, `verification/viztabla-placed.png`. A táblaképek az eredeti SVG-rétegeket jelenítik meg. A teszt több táblaméretet, foglalt és üres mezőt, kerekített sarkot, két versenyző kérést, teljes táblát, rollbacket, újranyitást és a v12-es adatmegőrző migrációt vizsgálja.

Nagy fájlok áttekintése: a 733 soros `dashboard.dart` a dashboard megjelenítését, panelanimációját és UI-szándékait tartalmazza; a tartós víztáblaállapot nem került bele. A 559 soros `hajnal_app.dart` a meglévő útvonalakat és életciklust köti össze; az új route ugyanazt a lezárási mintát követi. A víztábla logikája és tárolása külön felelősségű fájlokban maradt.
