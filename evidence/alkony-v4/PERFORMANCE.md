# Sűrű pálya – régi/új szoftveres kontroll

Ugyanaz a `test/milestones/trace_v2_measurement_test.dart` és változatlan `support/osveny_fixture.dart`: 50 út, négy állomás, seed 466, Extended / 3D / fullscreen, Alkony, 412×892 / DPR1, SQLite memória. A régi futás az `aa10bb326174264534d08c120b92555c6b54606b` detached checkoutban, az új a V4 megvalósítás munkafájában készült, a későbbi 2×2 Csillagvonat-sprite csoportosítás előtt. Ez a fixture nem tartalmazza a Csillagvonatot; a két fázis alatt más helyi tesztek is futhattak. Ubuntu/proot ARM64, Flutter 3.41.4 debug/JIT szoftveres renderer, nem telefonos profil. A nyers JSON `base` és `appSha` mezője a régi mérőhámba írt érték/unknown, nem a V4 forrásazonosság bizonyítéka.

A két nyers fájlban 320/320 mintabejegyzés, 0 jelzett eseményvesztés és 0 teljes pálya adatbázis-olvasás szerepel. A határon elutasított műveletek nem rajzidőminták. Az alábbi értékek a 10–10 ténylegesen rajzot beadó eseményből a pointer-felengedéstől rajzbeadásig mért medián / p95, milliszekundumban; nem fizikai megjelenés és nem GPU-idő. A 16-os pálya miatt a kamera által látott cellaszám eltérhet.

| Művelet | Zoom | Régi | Új |
|---|---:|---:|---:|
| Kamera léptetése | 1× | 48,9 / 76,5 | 54,6 / 97,7 |
| Útlerakás | 1× | 115,5 / 151,2 | 122,5 / 139,9 |
| Kamera léptetése | 2× | 48,1 / 87,7 | 48,0 / 64,5 |
| Útlerakás | 2× | 104,1 / 175,7 | 90,1 / 383,4 |

A 2× lerakás p95 mintában romlott; a kis elemszám és a közös terhelés miatt az ok és a telefonos hatás nem állapítható meg. Sem lagjavítást, sem fizikai teljesítményelfogadást nem állítunk. [Összesítő](perf-summary.json), [régi nyers adatok](perf-before/controls-before.json), [új nyers adatok](perf-after/controls-after.json).

## Ismétlés a csoportosítás utáni kóddal

A [végső új futás](perf-after-final/controls-after-final.json) ugyanazzal a hámmal készült a 2×2 peron csoportosításának beépítése után. A 320 bejegyzésben jelzett eseményvesztés és teljes tábla adatbázis-olvasás nincs. A csillagvonatot ez a fixture nem tartalmazza; más tesztek a mérés alatt is futhattak. Medián / p95, 10–10 minta:

| Művelet | Zoom | Régi | Végső új |
|---|---:|---:|---:|
| Kamera léptetése | 1× | 48,9 / 76,5 | 75,6 / 96,5 |
| Útlerakás | 1× | 115,5 / 151,2 | 124,8 / 176,3 |
| Kamera léptetése | 2× | 48,1 / 87,7 | 53,4 / 90,3 |
| Útlerakás | 2× | 104,1 / 175,7 | 117,3 / 185,8 |

A végső mediánok magasabbak; a körülmények miatt a különbség oka és a telefonos hatása nem állapítható meg. Ez nem a csoportosítás izolált költségmérése.
