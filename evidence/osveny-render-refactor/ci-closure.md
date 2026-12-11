# A teljes CI regressziós záróköre

Az első exact-SHA kapu7abe618fb7e62d178588faca585f53a1429b05cd-on1133PASS/43FAIL után APK nélkül állt le: [run48767259151](https://github.com/elizerpist/hajnal/actions/runs/48767259151), [nyers CI-log](ci-7abe618-red.log). A18 tesztadapter eredeti assertionjei, határidői és negatív kontrolljai megmaradtak. Első használható, teljes és matching replacement állapotot az adott elfogadási pont szerint várnak; a cold/pending kontrollok nem várnak complete-ra.

| Kör | Tényleges eredmény | Következtetés |
|---|---|---|
| [Négy terrain adapter](ci-readiness-terrain-focused.log) |14PASS/2FAIL|cold cél-input valódi hiba; legacy trace fixture javítása|
| [Teljes világ után HUD](ci-hud-readiness.log) |0PASS/4FAIL|8 station+3 stock kamera rebuild, valódi forráshiba|
| [Első publication unit](ci-publication-red.log) |0PASS/1FAIL|az értesítés-elnémító kísérlet referenciája; nem a végleges szerződés|
| [18 fájl+boundary közös kör](ci-readiness-combined.log) |126PASS/8FAIL|a publication elnémítása hibás;6 zoomos UI-folyamat,1 V5 matching-wait,1 merged live region|
| [Új kontrollok RED](ci-actions-a11y-selector-red.log) |0PASS/3FAIL|valódi fullscreen action és render-szelekció RED; a harmadik a teszt SemanticsHandle-lezárása, nem a maszk bizonyítéka|
| [Végső owner első kör](ci-owner-first.log) |42PASS/1FAIL|minden viselkedési assertion sikeres; csak az új szemantikai fogantyú lezárása hibázott|
| [Lezáró újrafutás](ci-owner-closure.log) |23/23PASS|9 pending/error/cold+12 asset-readiness+seam+entry pixel; handle lezárás is jó|

A `ci-actions-a11y-red.log` korábbi, hibás teszt-getter miatti compile-kör; nem tekintjük viselkedési RED-nek. A többi nyers napló megőrzi a negatív eredményt is. [Teljes analyze](ci-owner-analyze.log): nincs issue115,2s; [lib/test format](ci-owner-format-all.log):504 fájl0 változás. A teljes végső source/schema/test CI a következő manuális HUMAN kötelező build előtti lépése.

A végleges megoldás egyetlen publication ownerrel működik. A kis WorldReadinessBuilder csak a legutóbb ténylegesen renderelt készséget hasonlítja, nem ír világállapotot vagy erőforrás-státuszt. Controller/parent update mindig frissít; változatlan kamera-publication nem építi újra az egész oldalt. A fullscreen action-pár közvetlen publication-listenert kap, stock/HUD azon kívül marad. A változatlan4 HUD nulla-build és refresh pozitív kontroll,6 zoomos teljes UI-folyamat, V5 és az új action-teszt együtt őrzi az újraengedélyezést. A viewport-változás külön matching-frame publikációt kap.

Hideg, még retained világ nélküli geometriai cél választása a meglévő polygon/bounds/occlusion ellenőrzés és WaterController.select után azonnali. Retained régi világ, állomás/kártya és elhelyezés matching gate-je megmarad. A két loading Semantics saját containert kap, hogy kizárólag a Pálya betöltése státusz legyen élő; a meglévő csendes-játék assertiont nem lazítottuk. Nincs domain/store/schema/asset változás.

Fizikai elfogadás PENDING USER ONLY. APK még nem készült. A végső kódforráson a friss n=10 A/B82 csoport/820 export/ág/veszteség0; a közös journal/evidence commit és exact-SHA online teljes kapu következik.

Végleges alkalmazásforrás: `7e9862b2b05dc3bb891d3a0f1daf5253a31760b7`, production-ujjlenyomat `b4387da71fcd1c54066e5d6d9e8c12b0382808cb4023057afbbe07289e17c2ec`,581 lib/asset/pubspec fájl. A514 CI-formázási cél (lib/test504 +integration/scripts10) mind0 változás. A régi értesítés-elnémító unit elvárást a valódi action/zoom RED cáfolta; a végleges unit ezért a matching frame és a szükséges notification megmaradását védi. A végső exact-SHA online kapu minden tesztet újrafuttat.
