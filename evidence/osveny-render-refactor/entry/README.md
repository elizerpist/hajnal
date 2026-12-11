# Belépési diagnosztika — szoftveres képi ellenőrzés

412 × 892 logikai képpont, DPR 1; valódi Roboto és MaterialIcons betűk, renderelt dashboard-háttér. A képek Flutter widget tesztből származnak, nem telefonról. A fixture 24 pontos felső és alsó safe-area paddinget használ; a tényleges Android-ablak ellenőrzése külön fizikai feladat.

- `menu-before.png`: diagnosztikamenü megnyitása előtti dashboard, bekapcsolt Történetem funkcióval.
- `menu-diagnostics-open.png`: megnyitott menü.
- `entry-shell.png`: a route váltása utáni, késleltetett store miatti WaterPage töltési állapot 350 ms-nál. Ez nem a külön instrumentált első shell-frame képe.

A teszt a gombok téglalapját ellenőrzi: diagnosztika (284,24)–(332,72), Menü (20,32)–(68,80), Történetem (344,32)–(392,80). Nem fedik egymást; a két meglévő gomb hit-testelhető. A Mérföldkövek gomb és a diagnosztika gomb sem fedik egymást. A betöltő oldalon megjelenik a Mérföldkövek cím, a vissza gomb és a Reset.

```sh
proot-distro login ubuntu -- bash -lc 'cd /data/data/com.termux/files/home/ubuntu/flutteruser/flutterapps/hajnal/.worktrees/osveny-render-refactor && RENDER_ENTRY_EVIDENCE=1 /home/flutteruser/flutter/bin/flutter test --no-pub test/milestones/render_refactor_entry_pixels_test.dart'
```

A végső képek a `1940b55eb93608d3f959f53f1e50a7cd1022a8ba` production-forrásával egyező munkafán készültek, a 75/75 sikeres végső integráció részeként. A root mindhárom képet közvetlenül megtekintette; a teljes lib/asset lenyomat a szülő könyvtár measurement-provenance.json fájljában van.
