# Végső azonos pályás A/B

Forrás: `7e9862b2b05dc3bb891d3a0f1daf5253a31760b7`, production-ujjlenyomat `b4387da71fcd1c54066e5d6d9e8c12b0382808cb4023057afbbe07289e17c2ec`.

**82 csoport × n=10 × két ág**, áganként820 export, minden megnevezett veszteség0. A640 új kameraművelet world/local/contour/image/clip/template számlálója0; a430 egyező retained report valódi surface-hit,0 új picture és0 friss terrain/fallback. A production581 fájlja mindkét ág alatt változatlan. A640 kameraműveletből430 tartalmas;140 határ miatt elutasított és80 üres pályás (ezek közös része10). Mind430 tartalmas művelethez egyező retained report tartozik; elutasítást/üres hámidőt nem nevezünk tartalomrajznak.

[Összesített adatok](ab-summary.json), [régi nyers export](ab-old.json), [új nyers export](ab-new.json), [forrás- és időmanifest](measurement-provenance.json), [független ellenőrzés](ab-validation.json). Minden cella medián / nearest-rank p95, ms.

## Belépés

| Pálya / route | Shell régi | Shell új | Tartalmas raw draw / empty hám régi | Ugyanez új |
|---|---:|---:|---:|---:|
| 50 út / cold-route | 298.8 / 853.9 | 17.2 / 109.5 | 1158.7 / 1623.0 | 1876.9 / 2285.2 |
| 50 út / warm-route | 187.2 / 329.9 | 21.5 / 93.1 | 881.6 / 1111.8 | 1385.2 / 1748.8 |
| 8 út / cold-route | 247.6 / 585.1 | 32.5 / 157.5 | 1045.5 / 2446.1 | 1925.4 / 4647.9 |
| 8 út / warm-route | 345.9 / 974.3 | 39.5 / 134.1 | 1111.4 / 1834.8 | 1424.8 / 2152.9 |
| 0 út / cold-route | 362.2 / 2818.0 | 48.8 / 398.7 | 1257.3 / 5286.8 | 1521.5 / 5047.2 |
| 0 út / warm-route | 511.5 / 1186.1 | 41.1 / 63.9 | 1278.4 / 2557.3 | 1217.0 / 2546.5 |

Az üres oszlop hámideje az `empty_board` végéig tart, nem tartalomrajz és nem pointer→draw. A shell nem tartalmas, interaktív világkép. A `draw_submitted` nem fizikai megjelenés.

## Teljes műveleti mátrix

| Művelet / azonos konfiguráció | Mérőszám | Régi | Új |
|---|---|---:|---:|
| 3×3 állomás / 50 út / Régi / Extended / 3D / kártya ki / 0.5× | Input→raw draw | 191.7 / 618.0 | 284.1 / 755.8 |
| 3×3 állomás / 50 út / Alkony / Extended / 3D / kártya ki / 0.5× | Input→raw draw | 479.7 / 721.0 | 449.4 / 544.8 |
| 3×3 állomás / 8 út / Alkony / Extended / 3D / kártya ki / 0.5× | Input→raw draw | 249.3 / 487.8 | 500.1 / 740.6 |
| Léptetés / 0 út / Régi / Basic / 2D / kártya ki / 0.5× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.6 / 6.6 | 0.6 / 3.8 |
| Léptetés / 8 út / Alkony / Basic / 3D / kártya ki / 0.5× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.1 / 1.7 | 0.3 / 1.9 |
| Léptetés / 8 út / Alkony / Basic / 3D / kártya ki / 0.75× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.1 / 0.6 | 0.5 / 2.2 |
| Léptetés / 0 út / Régi / Basic / 2D / kártya ki / 0.75× | Hám / üres pálya; nincs tartalomrajz | 90.0 / 305.2 | 74.8 / 232.7 |
| Léptetés / 0 út / Régi / Basic / 2D / kártya ki / 1× | Hám / üres pálya; nincs tartalomrajz | 69.3 / 180.2 | 78.9 / 230.1 |
| Léptetés / 0 út / Régi / Basic / 2D / kártya ki / 2× | Hám / üres pálya; nincs tartalomrajz | 64.3 / 223.0 | 57.1 / 163.4 |
| Léptetés / 8 út / Alkony / Basic / 3D / kártya ki / 1× | Input→raw draw | 40.6 / 88.3 | 51.4 / 114.8 |
| Léptetés / 8 út / Alkony / Basic / 3D / kártya ki / 2× | Input→raw draw | 32.6 / 51.6 | 46.0 / 146.3 |
| Léptetés / 50 út / Régi / Extended / 3D / kártya ki / 0.5× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.1 / 0.3 | 0.2 / 0.9 |
| Léptetés / 50 út / Régi / Extended / 3D / kártya ki / 0.75× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.1 / 0.2 | 0.1 / 0.5 |
| Léptetés / 50 út / Alkony / Extended / 3D / kártya ki / 0.5× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.1 / 0.4 | 0.4 / 6.3 |
| Léptetés / 50 út / Alkony / Extended / 3D / kártya ki / 0.75× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.1 / 0.6 | 0.1 / 1.7 |
| Léptetés / 8 út / Alkony / Extended / 3D / kártya ki / 0.5× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.4 / 1.5 | 0.2 / 1.2 |
| Léptetés / 8 út / Alkony / Extended / 3D / kártya ki / 0.75× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.1 / 0.6 | 0.3 / 0.3 |
| Léptetés / 50 út / Régi / Extended / 3D / kártya ki / 1× | Input→raw draw | 93.5 / 182.6 | 63.4 / 216.0 |
| Léptetés / 50 út / Régi / Extended / 3D / kártya ki / 2× | Input→raw draw | 37.8 / 84.1 | 47.0 / 187.6 |
| Léptetés / 50 út / Alkony / Extended / 3D / kártya ki / 1× | Input→raw draw | 33.1 / 68.7 | 68.7 / 174.6 |
| Léptetés / 50 út / Alkony / Extended / 3D / kártya ki / 2× | Input→raw draw | 34.4 / 82.3 | 40.3 / 104.1 |
| Léptetés / 8 út / Alkony / Extended / 3D / kártya ki / 1× | Input→raw draw | 44.3 / 61.3 | 53.4 / 141.2 |
| Léptetés / 8 út / Alkony / Extended / 3D / kártya ki / 2× | Input→raw draw | 32.4 / 47.6 | 35.4 / 67.9 |
| Léptetés / 8 út / Régi / Extended / 2D / kártya be / 0.5× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.2 / 0.4 | 0.2 / 4.0 |
| Léptetés / 50 út / Régi / Extended / 3D / kártya be / 0.5× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.4 / 1.4 | 0.2 / 0.8 |
| Léptetés / 50 út / Régi / Extended / 3D / kártya be / 0.75× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.2 / 0.5 | 0.1 / 0.7 |
| Léptetés / 50 út / Alkony / Extended / 3D / kártya be / 0.5× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.3 / 1.6 | 0.1 / 0.2 |
| Léptetés / 50 út / Alkony / Extended / 3D / kártya be / 0.75× / határ miatt elutasítva | Hám / elutasítás; nincs tartalomrajz | 0.1 / 0.2 | 0.1 / 0.4 |
| Léptetés / 8 út / Régi / Extended / 2D / kártya be / 0.75× | Input→raw draw | 60.8 / 189.9 | 51.2 / 86.1 |
| Léptetés / 8 út / Régi / Extended / 2D / kártya be / 1× | Input→raw draw | 60.5 / 185.5 | 53.6 / 174.3 |
| Léptetés / 8 út / Régi / Extended / 2D / kártya be / 2× | Input→raw draw | 32.3 / 62.4 | 26.4 / 96.8 |
| Léptetés / 50 út / Régi / Extended / 3D / kártya be / 1× | Input→raw draw | 65.5 / 146.8 | 67.3 / 103.7 |
| Léptetés / 50 út / Régi / Extended / 3D / kártya be / 2× | Input→raw draw | 41.4 / 60.2 | 40.8 / 235.1 |
| Léptetés / 50 út / Alkony / Extended / 3D / kártya be / 1× | Input→raw draw | 40.2 / 79.3 | 51.0 / 107.8 |
| Léptetés / 50 út / Alkony / Extended / 3D / kártya be / 2× | Input→raw draw | 59.6 / 188.7 | 52.8 / 70.4 |
| Vissza térképre / 50 út / Régi / kártya be | Vissza→használható térkép | 160.6 / 301.6 | 158.7 / 309.8 |
| Vissza térképre / 50 út / Alkony / kártya be | Vissza→használható térkép | 148.2 / 334.0 | 143.5 / 245.6 |
| Vissza térképre / 8 út / Régi / kártya be | Vissza→használható térkép | 163.9 / 365.9 | 156.4 / 263.6 |
| Kép nyitás / 50 út / Régi / kártya be | Route→elért kép | 114.9 / 170.9 | 125.0 / 262.5 |
| Kép nyitás / 50 út / Alkony / kártya be | Route→elért kép | 122.4 / 283.1 | 92.7 / 118.3 |
| Kép nyitás / 8 út / Régi / kártya be | Route→elért kép | 113.1 / 522.2 | 102.5 / 339.1 |
| Útlerakás / 50 út / Régi / Extended / 3D / kártya ki / 0.5× | Input→raw draw | 83.9 / 170.1 | 78.4 / 94.2 |
| Útlerakás / 50 út / Alkony / Extended / 3D / kártya ki / 0.5× | Input→raw draw | 334.7 / 475.5 | 130.1 / 211.1 |
| Útlerakás / 8 út / Alkony / Extended / 3D / kártya ki / 0.5× | Input→raw draw | 94.7 / 186.1 | 122.1 / 289.3 |
| Zoom / 0 út / Régi / Basic / 2D / kártya ki / 0.5× | Hám / üres pálya; nincs tartalomrajz | 98.7 / 277.5 | 99.3 / 328.2 |
| Zoom / 0 út / Régi / Basic / 2D / kártya ki / 0.75× | Hám / üres pálya; nincs tartalomrajz | 74.2 / 159.1 | 78.9 / 254.9 |
| Zoom / 0 út / Régi / Basic / 2D / kártya ki / 1× | Hám / üres pálya; nincs tartalomrajz | 77.9 / 255.0 | 95.6 / 211.7 |
| Zoom / 0 út / Régi / Basic / 2D / kártya ki / 2× | Hám / üres pálya; nincs tartalomrajz | 77.2 / 242.2 | 75.1 / 144.0 |
| Zoom / 8 út / Alkony / Basic / 3D / kártya ki / 0.5× | Input→raw draw | 65.5 / 127.6 | 66.3 / 309.2 |
| Zoom / 8 út / Alkony / Basic / 3D / kártya ki / 0.75× | Input→raw draw | 52.5 / 199.9 | 57.3 / 105.4 |
| Zoom / 8 út / Alkony / Basic / 3D / kártya ki / 1× | Input→raw draw | 33.5 / 141.2 | 50.8 / 111.0 |
| Zoom / 8 út / Alkony / Basic / 3D / kártya ki / 2× | Input→raw draw | 45.5 / 73.0 | 57.1 / 199.2 |
| Zoom / 50 út / Régi / Extended / 3D / kártya ki / 0.5× | Input→raw draw | 65.0 / 179.1 | 72.3 / 139.0 |
| Zoom / 50 út / Régi / Extended / 3D / kártya ki / 0.75× | Input→raw draw | 63.5 / 260.0 | 59.4 / 125.7 |
| Zoom / 50 út / Régi / Extended / 3D / kártya ki / 1× | Input→raw draw | 39.6 / 56.0 | 39.8 / 173.9 |
| Zoom / 50 út / Régi / Extended / 3D / kártya ki / 2× | Input→raw draw | 50.4 / 164.8 | 51.4 / 100.1 |
| Zoom / 50 út / Alkony / Extended / 3D / kártya ki / 0.5× | Input→raw draw | 48.9 / 123.5 | 60.0 / 142.4 |
| Zoom / 50 út / Alkony / Extended / 3D / kártya ki / 0.75× | Input→raw draw | 63.5 / 162.5 | 48.2 / 166.9 |
| Zoom / 50 út / Alkony / Extended / 3D / kártya ki / 1× | Input→raw draw | 44.3 / 68.6 | 54.6 / 76.7 |
| Zoom / 50 út / Alkony / Extended / 3D / kártya ki / 2× | Input→raw draw | 55.4 / 145.1 | 54.9 / 75.2 |
| Zoom / 8 út / Alkony / Extended / 3D / kártya ki / 0.5× | Input→raw draw | 45.0 / 70.8 | 61.5 / 146.8 |
| Zoom / 8 út / Alkony / Extended / 3D / kártya ki / 0.75× | Input→raw draw | 45.2 / 152.3 | 48.5 / 109.1 |
| Zoom / 8 út / Alkony / Extended / 3D / kártya ki / 1× | Input→raw draw | 56.8 / 152.6 | 54.9 / 126.2 |
| Zoom / 8 út / Alkony / Extended / 3D / kártya ki / 2× | Input→raw draw | 40.7 / 65.8 | 70.7 / 162.3 |
| Zoom / 8 út / Régi / Extended / 2D / kártya be / 0.5× | Input→raw draw | 109.7 / 265.8 | 136.0 / 327.4 |
| Zoom / 8 út / Régi / Extended / 2D / kártya be / 0.75× | Input→raw draw | 62.5 / 215.0 | 59.0 / 223.5 |
| Zoom / 8 út / Régi / Extended / 2D / kártya be / 1× | Input→raw draw | 49.0 / 145.6 | 63.8 / 134.1 |
| Zoom / 8 út / Régi / Extended / 2D / kártya be / 2× | Input→raw draw | 48.5 / 198.3 | 61.4 / 206.3 |
| Zoom / 50 út / Régi / Extended / 3D / kártya be / 0.5× | Input→raw draw | 78.8 / 297.3 | 79.7 / 135.6 |
| Zoom / 50 út / Régi / Extended / 3D / kártya be / 0.75× | Input→raw draw | 79.0 / 220.0 | 89.7 / 117.0 |
| Zoom / 50 út / Régi / Extended / 3D / kártya be / 1× | Input→raw draw | 64.1 / 164.3 | 52.0 / 186.8 |
| Zoom / 50 út / Régi / Extended / 3D / kártya be / 2× | Input→raw draw | 51.6 / 115.9 | 67.4 / 134.8 |
| Zoom / 50 út / Alkony / Extended / 3D / kártya be / 0.5× | Input→raw draw | 72.7 / 169.1 | 79.8 / 217.1 |
| Zoom / 50 út / Alkony / Extended / 3D / kártya be / 0.75× | Input→raw draw | 62.4 / 125.8 | 70.5 / 158.9 |
| Zoom / 50 út / Alkony / Extended / 3D / kártya be / 1× | Input→raw draw | 63.0 / 189.6 | 46.6 / 197.0 |
| Zoom / 50 út / Alkony / Extended / 3D / kártya be / 2× | Input→raw draw | 67.9 / 188.5 | 65.9 / 74.1 |

## Értékelés

- Útlerakás / 50 út / Alkony / Extended / 3D / kártya ki / 0.5×: **334.7 / 475.5 → 130.1 / 211.1 ms**; surface **255.8 / 319.7 → 42.7 / 59.8 ms**.
- 3×3 állomás / 50 út / Alkony / Extended / 3D / kártya ki / 0.5×: **479.7 / 721.0 → 449.4 / 544.8 ms**; surface **287.4 / 309.1 → 179.9 / 215.2 ms**.
- 3×3 állomás / 8 út / Alkony / Extended / 3D / kártya ki / 0.5×: **249.3 / 487.8 → 500.1 / 740.6 ms**; surface **29.4 / 39.6 → 159.0 / 215.9 ms**.

**A teljesítmény eredménye vegyes; nincs általános vagy25%-os fizikai gyorsulási sikerállítás.** A táblázat minden regressziót is közöl. A normál jelölt futásidőben átkapcsolható régi/új renderer között, külön a Régi/Alkony grafikától. A belépés, az üres pálya és a kamera/p95 elfogadása a telefonos kontrollban továbbra is nyitott.

Ubuntu/proot ARM64, Flutter3.41.4/Dart3.11.1 debug/JIT software Skia, SQLite memória,412×892/DPR1. Fix seed466/revision42/serial8/készlet/állomások. A cold-route új route-katalógust jelent; processz/bundle/Skia cache már meleg lehet. Az engine/UI/raster minták `timing_unpaired` adatok; nincs művelethez vagy GPU-okhoz kitalált párosítás. A lerakási mérőablak a kész előnézet után indul, ezért az előnézetbe áthelyezett munka nem teljes interakciós nyereség. A stage-részidők beágyazottak.

Mindhárom korábbi n=10 kör megmarad: [első terrain](initial-ab/README.md), [shared-cache](shared-cache-ab/README.md), [CI előtti84ada91](pre-ci-ab/README.md). Ezek eltérő forrású történeti adatok; a fenti a végleges forrás azonos hámú összehasonlítása. Fizikai teljesítmény és csíkelfogadás: **PENDING, USER ONLY**.
