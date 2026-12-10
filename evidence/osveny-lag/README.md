# Ösvény lag – helyi kontroll, 2026-12-10

Alap: `63ee2f9610516f5ac19112e2e62a657bb784eaa6`. Nincs grafikai vagy cache-javítás. A két adatsor ugyanazt a renderelőt méri; a második megerősítő ismétlés, nem optimalizálás utáni gyorsulás.

Ubuntu proot / Android ARM64, Flutter 3.41.4 / Dart 3.11.1, debug szoftveres widget-engine, 412×892 dp, DPR1. ADB: nincs eszköz. A mérések egymás után, a többi Flutter-ellenőrzés nélkül futottak. Ez nem profil módú telefonos frame-mérés; JIT, teszthám és proot ütemezés is terheli.

Fixture: `osveny-v1`, boardSeed=466, placementSerial=8. Az első nyolc straight_meadow út (3..10,7); az 50-es jelenet további 42 útja (0..13,10..12). Azonos négy 1×1-es állomás: lookout(2,7), holdsteg(3,2), fenyszovo(7,2), leghajokikoto(11,2). Régi grafika, Extended, 3D, fullscreen, állomáskártya nélkül. Gombkontroll: kamera focus(10.5,7.5), 1×/2× zoom. Valós léptetés-, zoom- és Lerakás-gomb, memóriabeli SQLite; a cél (11,7), minden ismétlés előtt visszaállított készlettel és pályával. A DB-visszaállítás a mérési ablakon kívül történik.

Körönként 12×10=120 valódi gombművelet és 8×10=80 kamerakontroll. Mind a 400 művelet sikeres draw_submitted eseménnyel zárult. A kamerakontroll közvetlen kamera-beállítás, nem érintési késésmérés: focus(8.5,7.5), dx=0.000001 változatlan látható cellakészlettel, dx=1 változóval; a cellalisták a nyers adatban. A szomszédság a változatlan cellalistából származó kétcellás ráhagyás, a világállapot azonos.

## Valós gombok – medián / p95, ms

| Út | Zoom | Művelet | n előtte/ismétlés | Koppintás→draw előtte | Koppintás→draw ismétlés | DB előtte/ismétlés | Scene előtte/ismétlés |
| ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 8 | 1 | pan | 10/10 | 109.317 / 319.735 | 99.064 / 217.217 | ?/? | 0.116/0.116 |
| 8 | 1 | place | 10/10 | 111.847 / 205.608 | 140.064 / 191.922 | 6.646/10.307 | 0.098/0.090 |
| 8 | 1 | zoom | 10/10 | 88.061 / 143.977 | 87.627 / 103.606 | ?/? | 0.111/0.097 |
| 8 | 2 | pan | 10/10 | 62.262 / 203.625 | 57.446 / 133.669 | ?/? | 0.095/0.080 |
| 8 | 2 | place | 10/10 | 76.492 / 179.470 | 84.853 / 266.986 | 6.359/5.873 | 0.089/0.078 |
| 8 | 2 | zoom | 10/10 | 75.922 / 159.694 | 74.035 / 91.797 | ?/? | 0.092/0.084 |
| 50 | 1 | pan | 10/10 | 59.321 / 422.997 | 66.342 / 243.042 | ?/? | 0.207/0.282 |
| 50 | 1 | place | 10/10 | 79.820 / 172.883 | 76.155 / 144.715 | 5.606/7.678 | 0.189/0.173 |
| 50 | 1 | zoom | 10/10 | 60.788 / 131.530 | 70.690 / 140.183 | ?/? | 0.203/0.178 |
| 50 | 2 | pan | 10/10 | 40.292 / 64.809 | 43.151 / 72.034 | ?/? | 0.156/0.146 |
| 50 | 2 | place | 10/10 | 66.448 / 231.345 | 73.424 / 92.045 | 5.147/4.925 | 0.175/0.140 |
| 50 | 2 | zoom | 10/10 | 55.059 / 107.537 | 58.297 / 153.922 | ?/? | 0.262/0.261 |

## Változatlan / eltérő lefedettség – scene-medián, ms

| Út | Zoom | Cellák | n előtte/ismétlés | Scene előtte | Scene ismétlés |
| ---: | ---: | --- | ---: | ---: | ---: |
| 8 | 1.0 | changed | 10/10 | 0.119 | 0.107 |
| 8 | 1.0 | same | 10/10 | 0.184 | 0.125 |
| 8 | 2.0 | changed | 10/10 | 0.086 | 0.097 |
| 8 | 2.0 | same | 10/10 | 0.096 | 0.089 |
| 50 | 1.0 | changed | 10/10 | 0.280 | 0.259 |
| 50 | 1.0 | same | 10/10 | 0.204 | 0.208 |
| 50 | 2.0 | changed | 10/10 | 0.137 | 0.160 |
| 50 | 2.0 | same | 10/10 | 0.149 | 0.143 |

Az előkészítés ismétlődése látszik, de a scene és retained ideje túl kicsi ahhoz, hogy a 273 ms-os telefonos lerakás bizonyított fő oka legyen. Új cache nem készült, így gyorsulási állítás sincs. A frame_capture vége és a board_prepare kezdete közötti rés jelentős; ez még nem választja külön a widget-összeállítást, layoutot és tesztkörnyezetet. A következő telefonos adat a hiányzó bizonyíték. A telefonos 31 ms DB / 6,7 ms festés és a korábbi 22,5 ms-os festőpróba nem adható össze ezekkel a helyi adatokkal.

A szakaszok egymásba ágyazódnak: a board_prepare tartalmaz scene/persistent/geometry munkát, a frame_capture a visibility munkát. A táblázat oszlopait tilos összeadni. A draw_submit_us a tényleges festői beadás pontja; a draw_submitted.us a később érkező callback. Az utóbbi külön submit_callback_us adat, nem festési idő. A next_frame csak a publikálás utáni, azonos world/camera revíziójú első frame_begin időpontjára támaszkodik.

A végleges meleg helyi kontrollok mind a 240 gombműveleténél az asset_readiness kész, és a pictures_attempted/pictures_drawn azonos. A külön catalog-loading jelzés háttérkérést mutathat, ez nem jelent blokkoló asset-hiányt; a ground_ready wait csak tényleges SVG-előkészítéskor keletkezik. A UI/raster mintaszám itt 0: a widgethám nem szolgáltat telefonos engine-időket. Az APK kézi ablakában a meglévő engine adapter külön, unpaired összesítést ad, nem állítja, hogy egy adott művelethez tartozik. A frame-minta-kimaradt a 240 elemű pufferből kihullott mintákat jelenti, nem eldobott képkockát.

## Reprodukció és nyers adat

Ubuntu prootban: `OSVENY_LABEL=baseline flutter test --no-pub --reporter expanded --concurrency=1 test/milestones/osveny_lag_measurement_test.dart test/milestones/osveny_scene_coverage_test.dart`; majd ugyanígy `OSVENY_LABEL=confirmation`. Összesítés: `python3 scripts/summarize_osveny_lag.py evidence/osveny-lag/baseline.json evidence/osveny-lag/confirmation.json evidence/osveny-lag/baseline-coverage.json evidence/osveny-lag/confirmation-coverage.json`.

[Gombok előtte](baseline.json) · [gombok ismétlés](confirmation.json) · [lefedettség előtte](baseline-coverage.json) · [lefedettség ismétlés](confirmation-coverage.json) · [minden szakasz, medián/p95 és cache-találat](summary.json). Nincs személyes telefonadat.

A korai mérési jelzés a háttérben futó katalóguskérést is blokkoló asset-várásnak nevezte; a végleges kontroll ezt a különbséget és a ténylegesen beadott képszámot külön asserteli. A korai hámhibák (pointer önmagát felülíró op, üres fixture-készlet, fake/real async DB-kezelés, dupla dispose) naplói helyben megmaradtak. A közölt két végleges kör mind a 8 tesztje zöld; a hibás körök nem keverednek a közölt mintákba.
