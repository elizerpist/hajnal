# Végső páros szoftveres A/B

Medián / nearest-rank p95, ms; n=10/ág/típus. Nem Android profile, nem fizikai kijelzés. A teljes span tartalmazza a két input közötti hámvárást; az aktív összeg kizárja. Nested időket nem adunk egymáshoz.

| Típus / mérőszám | Baseline | Javított |
| --- | ---: | ---: |
| Egyenes: Célválasztás input→draw | 428.861 / 1143.244 | 498.841 / 985.188 |
| Egyenes: Commit input→draw | 253.210 / 647.393 | 269.469 / 487.277 |
| Egyenes: Aktív select+commit összeg | 686.905 / 1790.637 | 749.977 / 1257.787 |
| Egyenes: Teljes input-lánc span (hámmal) | 1005.267 / 2303.063 | 1153.200 / 1658.159 |
| Egyenes: Célválasztás surface | 75.181 / 605.883 | 86.466 / 351.208 |
| Egyenes: Commit surface | 60.020 / 184.522 | 17.445 / 42.090 |
| Egyenes: Lánc surface | 136.784 / 790.405 | 108.287 / 369.182 |
| Egyenes: Commit fallback (nested) | 49.995 / 99.195 | 0.000 / 0.000 |
| Kanyar: Célválasztás input→draw | 294.169 / 474.764 | 282.052 / 749.543 |
| Kanyar: Commit input→draw | 170.395 / 639.023 | 119.811 / 410.530 |
| Kanyar: Aktív select+commit összeg | 478.323 / 875.006 | 434.790 / 923.571 |
| Kanyar: Teljes input-lánc span (hámmal) | 690.731 / 1070.094 | 834.014 / 1128.948 |
| Kanyar: Célválasztás surface | 75.920 / 100.974 | 86.172 / 172.087 |
| Kanyar: Commit surface | 58.639 / 150.905 | 8.650 / 23.534 |
| Kanyar: Lánc surface | 139.793 / 209.568 | 95.395 / 182.675 |
| Kanyar: Commit fallback (nested) | 48.464 / 124.219 | 0.000 / 0.000 |

Mind20 commitban a második komponens-fallback 1→0; rendezett forrásmegőrzés 0/20→20/20. Az előnézeti fallback-szám mediánja 1 maradt mindkét típusban; a láncé 2→1. Nincs elveszett esemény/részlet/művelet/frame, nincs elhagyott komponensdöntés. Engine/UI/raster n=0: telefonos frame-statisztika nem áll rendelkezésre.

**Vegyes teljes interakciós idő.** A commit surface mediánja 60.020→17.445ms (egyenes), 58.639→8.650ms (kanyar), fallback 49.995/48.464→0ms. Az egyenes commit input→draw mediánja 253.210→269.469ms, a kanyaré 170.395→119.811ms. Aktív összeg: 686.905→749.977ms és 478.323→434.790ms. A teljes span mindkettőnél nőtt: 1005.267→1153.200ms és 690.731→834.014ms. A külön célválasztás/p95 is vegyes. Nem állítunk általános vagy telefonos lagjavulást.

A számlálókkal igazolt ismételt számolás megszűnt. A szoftveres surface-részmunka javulása nem azonos a teljes kritikus út elfogadásával. A fennmaradó előnézeti fallback és hám/frame/asset/raszter hozzájárulásra nincs csomagolt spekulatív javítás.

[Raw baseline](ab-before.json), [raw javított](ab-after.json), [összesítés minden páros deltával](ab-summary.json), [forrás-/időmanifest](ab-provenance.json), [RED](final-red.log), [rövid telefonos kontroll](phone-controls.md).
