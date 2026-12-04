# Kertmozi v2 – architektúra és átvétel

Forrás: `HAJNAL_KERTMOZI_V2_IMPLEMENTACIOS_PROMPT.md`, `kertmozi/KERTMOZI_PALYATERV.md`, `kertmozi/deploy-peldak.json`, a felhasználó pontosítása, Flutter-specifikáció 2., 4–5., 7., 14. Képi források: `kertmozi/01-lerakas-elott.webp`, `02-kertmozi-a-tablan.webp`, `03-palya-visszaallitasa.webp`, `04-jutalomkep.webp`; `assets/artwork/milestones/sea/garden_cinema.svg`, `assets/artwork/milestones/rewards/rambo_panda.png`, valamint a hét `docs/references/source-of-truth/` PNG. A korábbi mérföldkő-galéria és napi kép történeti; a kertmozi-terv az irányadó.

Architektúra: a Drift adatbázis az egyetlen tartós igazságforrás, a változásokat a `WaterBoardRepository` tranzakciói és a pályarevízió őrzi. A meglévő `PathRules` a közös él- és kapcsolatszabály, a kiosztás ugyanazt használja. A `WaterController` tulajdonolja az előnézetet, kamerát és műveleteket, a UI állapotot jelenít meg és szándékokat továbbít. A rajzhoz a meglévő `WaterTileView` és központi `WaterVisual` tokenek szolgálnak. Az adatbázis és UI között a `WaterBoardStore` határ marad. A keresés kizárólag kiosztási szándékra fut. A függő részek közös állapoton dolgoznak, ezért inline kivitelezés; önálló delegálásuk többlet koordinációt okozna.

Sorrend: boundary és domainpróbák; világ és kiosztás; séma és tranzakciók; vezérlő és UI; widget, migráció és natív rátelepítési próba; képernyőképek; teljes CI; commit, HUMAN kiadás és letöltés. A korlátos D=3 keresést sűrű pályával és független kimerítő összevetéssel ellenőriztük.

| ID | Forrás / kódterület | Elfogadási feltétel | Ellenőrzés | Státusz |
|---|---|---|---|---|
| MOZI-01 | prompt 2; domain/controller/UI | 14×14 világ, 7×7 ablak, négy egymezős nyíl, 64 origó érintés és világkoordinátás szemantika | Dart, widget, screenshot | DONE |
| MOZI-02 | prompt 4; Drift migráció | v13 útpozíciók pontos +3 eltolása, készlet és más adatok megőrzése, régi elrendezés kezelése | valós v13 séma, Drift és aláírt upgrade | PARTIAL – valódi v13 séma, megszakítás és ismétlés sikeres; aláírt Android-futás push után |
| MOZI-03 | terv és JSON; PathRules/kiosztás | teljes hálózatból valódi szabályos út minimális költsége, minden példával és ággal | domainpróba, kimerítő összevetés | DONE |
| MOZI-04 | prompt 3–4; store/repository/controller | egyedi, tartós, készlettől független sziget, előnézet és nyitott ágak megőrzése, verseny és sikertelen keresés | adattár-, konkurencia-, widgetpróba | DONE |
| MOZI-05 | négy referencia; controller/UI | előnézet és kiválasztás más nézetben; minimális kameraeltolás; akadálymentesség | widget és két képernyőkép | DONE |
| MOZI-06 | prompt 4–5; domain/store/UI | tranzakciós megérkezés, egyszeri jogosultság, függő átadás, teljes képernyős asset és újranyitás | domain-, adattár-, widgetpróba és screenshot | DONE |
| MOZI-07 | reset referencia; store/controller/UI | jóváhagyás, készlet-visszaadás, revízió, verseny és rollback, jutalom megtartása | adattár-, widgetpróba és resetpanel screenshot | DONE |
| MOZI-08 | prompt 6; Android/CI | reszponzivitás, T-ágak, főmenü/reflexió, aláírt frissítés és újraindítás, publikus HUMAN APK | widget, Android, CI, közvetlen letöltés | PARTIAL – helyi CI és widgetpróbák sikeresek; HUMAN futás és letöltés push után |
| MOZI-09 | AGENTS, structuring-apps; minden réteg | egyetlen állapot- és szabálytulajdonos, függőségi irány, közös vizuális tokenek | boundary suite és kódellenőrzés | DONE |

Helyi bizonyíték: `scripts/ci_verify.sh` sikeres, 441 Flutter-teszt; a további készletpélda külön tesztje is sikeres. A `test/milestones/camera_test.dart` mind a 64 kamerát, a `cinema_rules_test.dart` a JSON-t és egy független kimerítő keresést, a `cinema_repository_test.dart` a tranzakciókat, a `migration_atomicity_test.dart` a valós v13 sémából végzett megszakítást, a `reward_widget_test.dart` a tényleges átadást és újranyitást ellenőrzi. A négy referenciaállapot renderje: `verification/kertmozi-elotte.png`, `kertmozi-utan.png`, `kertmozi-reset.png`, `kertmozi-jutalom.png`. A háromlépéses keresés csak kiosztási szándékra fut, nem getterben vagy újrarajzoláskor; a sűrű pálya célzott tesztje is lefutott.

A 791 soros `water_page.dart` kizárólag képernyő-kompozíciót és lokális prezentációs állapotot tartalmaz; adatírás és útkeresés nem itt történik. Újabb képernyőviselkedés esetén a kamerát és a jutalomnézetet külön prezentációs fájlba kell bontani. A fejlesztői triggerek és a korábbi galéria között a promptban megadott új játékterv az irányadó.
