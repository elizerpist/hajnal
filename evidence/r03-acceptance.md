# R03 – architektúra és átvételi jegyzék

Forrás: `FETCH_HEAD:docs/implementation/merfoldkovek/HAJNAL_MAP_R03_JAVITASI_PROMPT.md` (`e1d85fe`), `TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md`, `bizonyitekok/r02-lapkaillesztes.png`, `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md` 5. és 14. fejezet. Kiindulás: `e1d85fe` (`build/starter`); a helyi munka korábbi alapja `8d4bfa71e0d5eaa716899a0b1a3e05c85dd206d8`. Az R02 előnézeti blokkcsere a telefonon 110–122 ms-os szinkron geometriát hagyott, az R01 boundary csak a külső festést szigetelte. A mostani próba közös világrajzot, lokálisan előkészített részeket és tényleges útpixelek vizsgálatát alkalmazza.

## Szerkezeti kártya

A Drift az egyetlen tartós igazságforrás, írása a meglévő store-on és tranzakción át történik. A szerkesztési, kamera- és diagnosztikai munkamenetet a `WaterController` és a route birtokolja. A `PathRules`, állomáskapuk és `BoardCamera` maradnak az egyetlen szabály- és vetítési források. A terep renderelője birtokolja a megtartott képeket és cache-eket, a képnéző a route-kép életciklusát, a diagnosztikai munkamenet a korlátos eseményeket. Az UI szándékokat továbbít és megjelenít; nincs új tartós írási vagy második szabályút. A nagy `water_page.dart` és `water_board_view.dart` fájlok módosításakor a feladat kizárólag a meglévő felelősségek bekötése; a számítás- és erőforrás-tulajdonost külön kell tartani.

## Összevont munka és átvétel

| ID | Forrás / kódterület | Feltétel | Igazolás | Állapot |
| --- | --- | --- | --- | --- |
| R03-1 | R03 1.; `forest_terrain`, `water_board_view`, SVG-k, `BoardCamera`; telefonos PNG | forrás-, világ-, vetített és tényleges útvég összevetése; közös cellaél és talaj, 2D/3D és Basic/Extended, állomás és blokkhatár | tényleges útsáv pixelteszt, hibás kontroll, katalógus és pan: átment | DONE |
| R03-2 | R03 2.; `forest_geometry`, `forest_terrain`, controller és store | első új szomszédság 4×4-es blokkhatárnál is cella/él/sarok-kompozícióból, nulla blokképítés és kontúrbejárás első preview-n és forgatáskor, preview-átvétel, globális állapot és mentések megőrzése | számlálós vezérlő-, integrációs és migrációs próbák: átment | DONE |
| R03-3 | R03 3.; `reward_page`, `water_page`, controller | egyszeri kiválasztott assetbetöltés, méret/bundle cache, idempotens megtekintés és interaktív visszatérés | asset- és route-életciklus-, érintés- és adattesztek: átment | DONE |
| R03-4 | R03 3.; `board_diagnostic_console`, `board_diagnostics` | LOGS közben nulla teljes JSON, igény szerinti korlátos és fagyasztott export | tele pufferes widget- és exportteszt: átment | DONE |
| R03-5 | R03 5.; diagnosztikai munkamenet és route/probe | op/revíziók, előkészítés/festés, kép/átmenet és panel készültség őszinte jelzése, korlátos puffer | diagnosztikai és widgetteszt: átment; telefonos használat a tulajdonosra vár | DONE |
| R03-6 | napló és kézbesítés | tényszerű első eltérés, módosítás és ellenőrzés rögzítése; aláírt, commitazonos HUMAN; telefonos állapot vár | összevont helyi ellenőrzés elkészült; normál CI és jelölt hash a push után | PARTIAL |

## Felelősségi határok

1. Terep és világrajz: erdei geometria/rajzolás és az érintett renderer. 2. Képnéző: saját képbetöltés és élettartam. 3. Debugpanel: diagnosztikai események és exportszerializáció. 4. Integráció, közös állapot, világpixelek és átvételi napló: fő munkamenet. Közösen használt fájlra a tulajdonostól csak egyeztetett API-kérés érkezik; tesztek és build kizárólag a kész csomagon futnak.

Az R03-1 forrás- és világpontjai egyeznek, az új jelölt tényleges útpixelpróbája és szándékosan megszakított kontrollja mind a négy mód/kamera kombinációban átment. A korábbi telefonos képkocka első hibás belső rajzlépése ettől még nem azonosított. Az első összevont helyi futás konkrét hibái és a célzott javítások utáni eredmények a közös naplóban szerepelnek. A szinkron katalógus-előkészítés telefonos indulási és memóriaigénye, a teljes CI, a kiadás és a tulajdonosi telefonos átvétel nyitott; ezekről a jelen pontig nincs eredmény.

A `3d0bacb` CI-futása három betöltés közbeni vezérlési regresszió miatt nem jutott APK-építésig. A közös rendererhez kötött Basic katalógusigény és a betöltés alatti útvég/cellakezelés javítása után az érintett readiness-, hideg előnézeti és pixeles célpróbák átmentek; a javított jelölt teljes CI-je és HUMAN-kiadása még hátravan.

A `dcbe299` teljes CI-je 940 sikeres teszttel és tiszta elemzéssel átment, a HUMAN aláírt jelölt elkészült. A natív v14-rátelepítés az eltűntnek hitt `+1 lapka` vezérlő keresésénél állt meg; a kereső az alsó görgetési pozícióból nem indult visszafelé. A natív kereső kétirányú javítása után a teljes rátelepítési próba és a kiadás eredménye továbbra is nyitott.

A `3b499eb` natív futása a v14/v15/v16 régi pályás rátelepítésen és újraindításon túljutott. Az érvényes v16 pálya mentésének ellenőrzése után az Extended SVG-betöltés az izolátumnak átadott `PlatformAssetBundle` nem küldhető gyorsítótára miatt meghiúsult. Az előkészítés a bundle helyett immár az SVG szövegét adja át; a készülékes ellenőrzés és a kiadás nyitott.
