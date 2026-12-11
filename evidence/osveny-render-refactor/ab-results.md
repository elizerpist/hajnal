# Végső azonos pályás A/B

Forrás: `84ada91da6692103cd5fcd78fcda0177b4879fea`, production-ujjlenyomat `45c9fccb6d2d7d5826bdfcf7c01636e03b1ec45cfa8c1f40db403a8eb1465102`.

Minden cella **medián / p95, ms**, n=10/ág/csoport. A teljes [82-csoportos összesítés](ab-summary.json), [régi nyers export](ab-old.json), [új nyers export](ab-new.json), [forrás- és időmanifest](measurement-provenance.json), [független ellenőrzés](ab-validation.json). Áganként820 export; minden megnevezett veszteség nulla. A640 új kameraművelet számlálói nullák; a430 egyező retained report valódi surface-hit, nulla friss terrain/fallback és nulla új picture. A production580 fájlja mindkét ág alatt változatlan.

| Pálya / belépés | Shell régi | Shell új | Első tartalmas raw draw régi | Első tartalmas raw draw új |
|---|---:|---:|---:|---:|
| 50 út / cold-route | 272.0 / 1010.3 | 18.0 / 114.9 | 1081.5 / 2086.9 | 1967.9 / 2084.4 |
| 8 út / cold-route | 425.4 / 765.6 | 36.5 / 123.9 | 1353.8 / 3369.1 | 1885.2 / 5198.3 |
| 50 út / warm-route | 183.9 / 621.0 | 21.7 / 123.7 | 940.7 / 1293.0 | 1405.1 / 2243.1 |
| 8 út / warm-route | 295.7 / 336.5 | 54.2 / 139.3 | 905.0 / 1446.1 | 1404.1 / 2330.8 |

| Üres pálya / belépés | Shell régi | Shell új | Hám az empty_board végéig régi | Ugyanez új |
|---|---:|---:|---:|---:|
| cold-route | 434.8 / 3272.1 | 43.3 / 353.9 | 1156.0 / 6453.7 | 1592.0 / 5668.6 |
| warm-route | 376.3 / 1236.6 | 28.9 / 68.0 | 1081.6 / 2936.1 | 1127.8 / 2385.2 |

Az üres oszlop hámideje nem tartalomrajz és nem azonos a pointer→draw mérőszámmal.

| Művelet / grafika / pálya / kártya | Régi | Új |
|---|---:|---:|
| 3×3 állomás 0,5× / Régi / 50 út / ki | 214.3 / 925.5 | 358.0 / 503.0 |
| 3×3 állomás 0,5× / Alkony / 50 út / ki | 482.8 / 664.7 | 489.7 / 991.9 |
| 3×3 állomás 0,5× / Alkony / 8 út / ki | 229.7 / 607.0 | 489.9 / 1096.5 |
| Léptetés 1× / Régi / 50 út / ki | 59.5 / 163.4 | 49.5 / 75.8 |
| Léptetés 1× / Alkony / 50 út / ki | 48.5 / 114.9 | 43.6 / 86.6 |
| Léptetés 1× / Régi / 50 út / be | 56.6 / 107.9 | 67.7 / 227.7 |
| Léptetés 1× / Alkony / 50 út / be | 39.3 / 114.9 | 56.9 / 138.1 |
| Vissza térképre / Régi / 50 út / be | 154.4 / 369.5 | 162.0 / 255.4 |
| Vissza térképre / Alkony / 50 út / be | 134.7 / 382.7 | 159.7 / 350.3 |
| Vissza térképre / Régi / 8 út / be | 132.1 / 306.3 | 108.6 / 252.2 |
| Kép nyitás / Régi / 50 út / be | 127.8 / 343.9 | 121.3 / 184.1 |
| Kép nyitás / Alkony / 50 út / be | 104.7 / 157.3 | 100.4 / 329.9 |
| Kép nyitás / Régi / 8 út / be | 112.4 / 349.3 | 106.2 / 210.5 |
| Útlerakás 0,5× / Régi / 50 út / ki | 91.7 / 271.8 | 83.4 / 210.7 |
| Útlerakás 0,5× / Alkony / 50 út / ki | 317.3 / 412.9 | 117.4 / 282.5 |
| Útlerakás 0,5× / Alkony / 8 út / ki | 100.7 / 246.8 | 94.2 / 333.2 |
| Zoom 1× / Régi / 50 út / ki | 37.5 / 75.5 | 52.1 / 165.8 |
| Zoom 1× / Alkony / 50 út / ki | 43.2 / 58.3 | 39.7 / 117.0 |
| Zoom 1× / Régi / 50 út / be | 47.0 / 75.3 | 42.8 / 109.1 |
| Zoom 1× / Alkony / 50 út / be | 55.8 / 122.7 | 50.8 / 58.1 |

**Következtetés: vegyes eredmény, nem általános teljesítménysiker.** A sűrű Alkony útlerakás medián63%-kal, a shell93%-kal kisebb. A sűrű hideg tartalmas belépés82%-kal lassabb, a meleg49%-kal; üres cold hám1156→1592ms, warm1082→1128ms. A8 utas 3×3 állomás230→490ms, a50 utas Alkony állomás483→490ms, p95-je665→992ms. Több kamera/kártya p95 is romlott. A25%-os telefonos célt és az üres pálya regressziómentességét ez a software/JIT mérés nem igazolja. A normál jelölt mérhető old/new visszakapcsolást ad; a fizikai teljesítményelfogadás a felhasználó kifejezett, későbbi fázisa.

A sűrű Alkony terrain surface medián út:242,3→26,1ms; állomás:291,6→156,0ms, ebből új terrain155,1ms/fallback101,5ms. Ez a konkrét előkészítési munka csökkent, de a teljes állomás- és belépési kritikus út nem lett általánosan gyorsabb. A korábbi regressziók javítása ezért nem tekinthető a fizikai várakozás eredetét bizonyító profilnak.
