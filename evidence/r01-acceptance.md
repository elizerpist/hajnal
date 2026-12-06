# R01 – térképfestés

Alap: `813442c5b4c32be9b02f8f5134d06691c5a972a7`. Forrás: a felhasználó R01 kérése.

Szerkezeti rövid kapu: a megjelenítés tulajdonosa a `WaterPage` két meglévő nézete; a Flutter meglévő `RepaintBoundary` eszközét használjuk közvetlenül a meglévő mérőpont körül. Új állapot, adattárolás, motor, téma vagy párhuzamos mechanizmus nem keletkezik. Ellenőrzés: a valódi oldal renderfájának megfigyelése és a kamera célpontjainak próbája.

| ID | Kód | Átvétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| R01-01 | `water_page.dart` | kompakt és fullscreen világmérője közvetlenül stabil `RepaintBoundary` alatt, HUD kívül, `WaterBoardView` belül | valódi oldal renderfa és paint callback, diagnosztika ki/be, mind a négy eset átment | DONE |
| R01-02 | valódi `WaterPage` | álló kamera külső újrafestése: HUD fest, világfestés előtte pozitív, utána nulla | előtte mindkét nézetben HUD>0, világ=1; utána mindkét nézetben HUD>0, világ=0 (diagnosztika ki/be) | DONE |
| R01-03 | kamera, meglévő mérőpont | valódi nyíl és zoom után új kameraállapot, ahhoz tartozó festés és látható célpont új helye | ugyanazon célzott widgetteszt négy esete átment, nyíl és zoom után a megfelelő revízió festése és a célpont elmozdulása megfigyelhető | DONE |
| R01-04 | HUMAN kiadási futás | egy push, egy futás; aláírt, rátelepíthető, nyilvános, ellenőrzött APK | CI és natív próba, publikálás, hash és letöltés még hátra van | NOT DONE |

A 813442c korábbi HUMAN-futása a `+1 lapka` elérhetőségét kereső natív próbánál elbukott: https://github.com/elizerpist/hajnal/actions/runs/47661774151 . Az R01 nem módosítja ezt a tesztet vagy az érintett terméklogikát. A statikus ellenőrzés a két érintett Dart-fájlra hibamentes.
