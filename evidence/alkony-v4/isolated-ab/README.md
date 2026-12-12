# Egyszeri, egymás utáni A/B kontroll

A tulajdonos kérésére egy-egy futás készült azonos mérőhám és fixture mellett: régi forrás `aa10bb326174264534d08c120b92555c6b54606b`, új WIP `8bf1c28273aee5b63208b64a80497cac865d4e31`. A trace-teszt és a fixture forrása a két commitban azonos. A két futás sorrendben, külön Flutter-tesztek vagy build párhuzamos futtatása nélkül készült. A migrációs kód csak a mérés után készült; a rajzolási út nem változott. A környezet Ubuntu/proot ARM64, Flutter debug/JIT szoftveres renderer, nem telefonos profil; a futások páratlanok és egymást követik.

A célminta mindkét esetben ugyanaz az 50 utas, négyállomásos, seed 466-os Alkony / Extended / 3D / fullscreen pálya 1× zoomon. Mind a 10 kameraesemény `(7,4) → (8,4)` mozdulat, a nyers eseményekből ellenőrizve. A 320–320 capture-ben a rögzített eseményvesztés és a teljes tábla adatbázis-olvasás száma nulla. Az egyes minták pointer-felengedéstől rajzbeadásig tartanak; ez nem fotonidő és nem GPU-idő.

| Mérés | Régi | Új |
|---|---:|---:|
| 1× kamera, medián / p95 | 94,950 / 145,410 ms | 99,230 / 383,832 ms |
| 1× lerakás, medián / p95 | 156,889 / 257,565 ms | 149,466 / 180,268 ms |
| 2× kamera, medián / p95 | 66,286 / 104,328 ms | 46,516 / 156,447 ms |
| 2× lerakás, medián / p95 | 123,381 / 146,910 ms | 122,847 / 147,473 ms |

A korábbi 48,9 → 75,6 ms mediánnövekedés nagysága nem ismétlődött: itt a medián 4,280 ms-mal, 4,5%-kal magasabb. Az irány viszont ismét magasabb, és az 1× p95 145,410 → 383,832 ms; utóbbi 10 mintánál a legnagyobb megfigyelés, így erősen zajérzékeny. Emiatt az eredmény nem bizonyít okot vagy telefonos regressziót, de a tulajdonos feltételét óvatosan értelmezve a kiadást megállítja. Lagrefaktor nem készült és további ismétlés nem indult.

[Régi nyers adatok](controls-isolated-before.json), [új nyers adatok](controls-isolated-after.json), [összes mintát tartalmazó táblázat](summary.json), [régi futás](before.log), [új futás](after.log).
