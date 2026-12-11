# B – változatlan tereprészek újrahasználata

Forrás: jóváhagyott prompt §3; architektúrakártya és B01–B05. Az eredeti immutable ForestLandPart Path+Rect lokális metszete az egyetlen új cache-elt adat; gyenge Path-identitás, érték szerinti Rect. Új assemblyt ad vissza, világorigó, forgatás, előnézet és az új teljes part továbbra is friss. Katalógus/asset-verziót a tényleges immutable lokális Path azonosítja; nincs régi végső teljes part reuse, source Path vagy visszaadott assembly közös mutáció. A közel 2000 soros forest_geometry.dart továbbra is a meglévő koherens geometriamotor, az új cache ebben a már létező gazdában van; nincs új persistence, workflow vagy UI-felelősség.

## Friss elkülönített kontroll

`ab-after-focused.log`: 11/11 sikeres, benne part-identitás/clip/eredmény-mutáció és a teljes 40 minta partkoordináta/UV/normál egyezése. `surface/before.json` és `surface/after.json`: azonos osvenyStationFixture, 8/50 út, négy állomás, új út vagy új Fényszövő 3×3, mintánként új persistent cache, előbb base majd tényleges topológiaváltás. 1 warmup + **10 minta/sor/fázis**. Ubuntu proot ARM64 debug/JIT szoftveres Flutter teszt, CPU-előkészítés; nem telefonos profil vagy kijelzőkésés.

Medián / nearest-rank p95, ms:

| Utak / művelet | geometry.land előtte | geometry.land utána | teljes surface előtte | teljes surface utána |
| --- | --- | --- | --- | --- |
| 8 / út | 24,062 / 33,460 | 0,699 / 3,887 | 47,072 / 71,695 | 32,920 / 62,384 |
| 8 / állomás | 45,540 / 51,273 | 0,516 / 1,376 | 78,121 / 82,567 | 45,691 / 62,924 |
| 50 / út | 123,598 / 138,175 | 1,201 / 5,630 | 387,378 / 444,690 | 289,028 / 361,353 |
| 50 / állomás | 136,995 / 155,263 | 0,999 / 3,108 | 458,402 / 502,886 | 292,484 / 300,247 |

Az új részszakaszok külön: geometry.land/clip, artwork parse/water cut, port, extra maszk, union, contour. A union/contains beágyazott, nem adhatók a teljes idők mellé újra; a teljes részletes aggregátum a summary.json-ban van. Az ismételt clip előkészítés a mérésben jelentős és azonos bemenetű volt; a tényleges új contour ára megmaradt.

## Diagnosztika és review

A publish_to_board csak időben későbbi, world/camera/edit revízióban egyező frame_begin-t ad, különben null. A végső review további, ténylegesen reprodukált hibát talált: a saját művelet utolsó paintje revíziószűrés nélkül előzhette meg a más előkészítési műveletben megrajzolt állomást. A négy meaningful RED null/1500 helyett 1700-at adott. Most a saját és az előkészítési művelet legújabb, mindhárom revízióban és időben megfelelő nyers draw_submit_us ideje kerül a célrajz mellé. Nincs megfelelő pár: nincs kitalált draw_us. A hat pairing és a hat meglévő diagnosztikai próba frissen sikeres (`review-fix-green.log`); a független reviewer lezárta a findingot.


## Valódi appkontroll, ugyanaz a mentési út

`trace_v2_measurement_test`: **320 minta/fázis**, 8/50 út × Régi/Alkony × 1/2/0.5 zoom, pan/zoom/út; a 0.5 zoom 40 elutasított pan inputja nem késésminta. `alkony_iii_lag_measurement_test`: **38 minta/fázis**, benne méretenként egy hideg és tíz meleg állomáslerakás, valamint kamera-kontrollok. SQLite NativeDatabase.memory, tényleges WaterPage→controller→repository tranzakció és valódi célrajz, nem telefonos fájlos I/O. Mind a 320+38 célcellalista egyezik az alappal, nincs eldobott esemény/részlet/művelet/engine-frame. A UI-hám a tile/készlet/seed/serial és revízió invariánsokat is ellenőrzi.

A nyers draw timestamp mindkét fázisban ellenőrizve: 280/280 elfogadott út/kamera és 38/38 állomás/kamera minta a helyes world/camera/edit revízió, alkalmazás utáni és callback előtti painthez tartozik; nincs placeholder/korábbi frame-ből állított nyereség. A publish_to_board csak a nyers szakaszokból újraszámolt, három revízióban és időben helyes pár; régi negatív/hiányzó summary nem érvényes minta.

Alkony, n=10 meleg/sor/fázis, medián/p95 ms:

| Eset | Teljes surface előtte | Teljes surface utána | pointer_up→célrajz előtte | pointer_up→célrajz utána |
| --- | ---: | ---: | ---: | ---: |
| 8 út, új út | 49,441 / 152,000 | 26,039 / 61,852 | 153,803 / 488,348 | 113,919 / 648,147 |
| 50 út, új út | 421,192 / 455,412 | 274,371 / 397,265 | 495,704 / 694,071 | 393,779 / 789,630 |
| 8 út, új állomás | 91,674 / 317,257 | 31,472 / 50,075 | 461,133 / 1192,406 | 343,256 / 757,948 |
| 50 út, új állomás | 503,224 / 535,608 | 312,029 / 393,728 | 800,397 / 989,863 | 581,584 / 1078,620 |

A részszámítás nyeresége mind a CPU-, mind az appkontrollban igazolt. A teljes késés p95-je nem egyöntetűen javult; a kamera vegyes, például az 50 utas Alkony 1× zoom mediánja 50,007→157,757 ms lett. Ebből nem állítunk kamera- vagy telefonos gyorsulást, és nem indult további általános renderrefaktor. A teljes tranzakció és a következő frame-ig várás összes n/medián/p95 adata a summary.json appControls részében szerepel; az egymásba ágyazott idők nem adhatók össze. Hideg station n=1/méret/fázis kontroll, nem statisztikai nyereség.

## Pixel- és végső kapuk

A valós mentési út és a 33 teljes geometriai oracle/14 negatív példa sikeres. Az első képmátrix70/72 hash egyezést adott; két széles 2D képen a még dekódolódó SVG-vízháttér fallbackje látszott. A teszt most a csomag meglévő vg.waitForPendingDecodes API-jával várja a tényleges hátteret; az eredeti képhash-referenciát nem írja felül. A végső teljes regressziós futásban elkészült **72/72 kép bájtra egyezik az eredetivel** (artwork-parity-final.json). Négy teljes/közeli reprezentatív PNG közvetlenül ellenőrizve. A forrásujjlenyomat miatt ténylegesen újragenerált31 r04 sablon minden payloadbájtja és fingerprinten kívüli fejlécadata változatlan (templates-parity.json, 2480 bejegyzés). Teljes suite/séma és online átadás még függő; telefonos gyorsulás nem állítható.
