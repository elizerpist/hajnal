# R02 – architektúra és átvételi terv

**Telefonos átvétel, 2026. december 6. – sikertelen.** A tulajdonos a `7c55d5f` buildben továbbra is erős akadást és léptetéskor az egész térképet érintő lapkaillesztési hibát tapasztalt. Az alábbi ellenőrzőlista az átadást megelőző mérnöki állapotot rögzíti. A későbbi műveleti idők, a képi bizonyíték és az egyes hipotézisek eredménye a [térkép vizsgálati naplójában](../docs/implementation/merfoldkovek/TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md) olvasható.

Forrás és jóváhagyott architektúra: `docs/implementation/merfoldkovek/HAJNAL_MAP_R02_TELJES_REFAKTOR.md`. Alap: `41be2d1e786cdb8c1fee5870bd0f5b9820474bad`. A teljes csomag készítése közben nincs részfeladatonkénti teszt–javítás–újramérés ciklus; a végén egy összevont technikai ellenőrzés és egy HUMAN jelölt készül.

## Szerkezeti kártya

A Drift az egyetlen tartós igazságforrás; írása a meglévő `WaterBoardStore` szerződésen és a `WaterBoardRepository` tranzakcióin át, a `WaterController` koordinálásával történik. A szerkesztési, kamera- és diagnosztikai munkamenet memóriában marad. A közös `PathRules`, `BoardCamera`/`BoardProjection`, erdei geometria és tématulajdonos újrafelhasználandó, második szabálymotor vagy adatút nem készülhet. A UI a megjelenítésért és szándékok továbbításáért felel, a route birtokolja az erőforrásait. `water_page.dart` és `water_board_view.dart` nagy, vegyes felelősségű fájlok: az R02 a munkamenet és a megtartott terep felelősségét elkülöníti; az éles útvonalakat át kell kötni, nem elég párhuzamos új megoldást hozzáadni.

## Integrációs terv és ellenőrzőlista

| ID | Forrás / tulajdonos | Feltétel | Végső bizonyítás | Állapot |
|---|---|---|---|---|
| R02-01 | terv: terep; `forest_geometry.dart`, `water_board_view.dart` | lokális blokkok és determinisztikus élek/sarkok, külön cserélő előnézet, helyes réteg és blokkhatár | geometriai, előnézeti és widgetpróbák; közös teljes/helyi számlálók | DONE |
| R02-02 | terv: tranzakció; `water_controller.dart`, `water_board_store.dart`, `water_board_repository.dart` | típusos, egyetlen revízió-ellenőrzött tranzakció; előnézet megtartása; célzott commit, normál sikeres úton nulla teljes visszaolvasás; hibabiztos egyeztetés és kompatibilitás | repo-, migrációs és controllerpróbák | DONE |
| R02-03 | terv: kamera és kártyák; `board_camera.dart`, `board_frame.dart`, `station_card.dart`, `water_board_view.dart` | közös értékalapú kamera, megtartott vetítés és determinisztikus cache-elt kártyaelrendezés | kamera-, célpont-, 2D/3D és kártyatesztek | DONE |
| R02-04 | terv: jutalom; `reward_page.dart`, controller/store/repository | viewporthoz illő korlátos képcache, kiválasztott kép, helyes route-életciklus, célzott idempotens megtekintés és megőrzött térkép | jutalom-, kép- és adatútpróbák | DONE |
| R02-05 | terv: naplózás; `board_diagnostics.dart`, `water_page.dart`, mérőpontok | minden művelet külön ID; helyes tartalom, route/DB/festés, összefoglalók külön korlátos pufferben; őszinte frame- és fizikai bizonytalanság | diagnosztikai és widgetpróbák | DONE |
| R02-06 | terv: kompatibilitás és szerkezet | mindkét shell, Basic/Extended, 2D/3D, R01 boundary, régi mentés/seed/variáns/jutalom és meglévő határtesztek | egy összevont célzott ellenőrzés és szokásos CI | PARTIAL – célzott ellenőrzés kész, CI és telefonos átvétel függőben |
| R02-07 | terv: kézbesítés | egy aláírt, commitazonos HUMAN; publikus vagy ellenőrzött helyi jelölt, APK SHA-256, Actions | release workflow és tényleges fájl hash | NOT DONE – a commit utáni kiadás feladata |

## Felelősségi határok a megvalósításhoz

1. Tranzakció és koordinátor: controller/store/repository és a közvetlen domain-adatszerződések; nem módosít UI-fájlokat.
2. Terep és előnézet: erdei geometria, megjelenítő és azok saját adattípusai; nem módosít controller/store/repository fájlokat.
3. Kártya és képnézegető: station-card algoritmus és reward-page erőforrások; nem módosít controller/store/repository vagy `water_board_view.dart` fájlokat.
4. Integráció, kamera, naplózási munkamenet és oldal: az első három felelősséget a meglévő szerződéseken keresztül kapcsolja, felülvizsgálja az együttes eredményt és elvégzi az összevont technikai ellenőrzést.

## Helyi ellenőrzés

- Ubuntu proot: `flutter analyze --no-pub` hibamentes.
- Összevont célzott csomag: 103 sikeres próba; a feltárt három ok javítása után az érintett 32 próba újrafuttatva sikeres.
- A kör lefedte a tranzakciót, revízióütközést, geometriát és blokkhatárt, kamerát, migrációt, jutaloméletciklust, képpontos Kertmozit, 2D/3D kártyákat, az R01 határt és a diagnosztikai gyűrűt.
- A teljes CI, aláírás, natív rátelepítési kapu, publikáció és fizikai telefonos visszajelzés még nem történt meg ezen a helyi ellenőrzésen. A sebességmérés és telefonos átvétel a tulajdonos feladata.

A `c26de594effa9ec25fc4871f5665bf6de511dde3` első CI-futása hét hibán megállt: elavult bázison második állomás lerakása, a viewporthoz igazított képszolgáltató betöltésének és ellenőrzésének régi próbái, valamint két tiltott közvetlen grafikai import. A javítás után a teljes statikus elemzés és a releváns kétvezérlős, képpontos, jutalomarchívumos, képéletciklusos és függőségi próbák átmentek; a konkrét importellenőrzés külön is sikeres. A javító commit teljes CI-je és kiadási folyamata még függőben van.
