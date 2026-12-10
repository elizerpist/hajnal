# Alkony III – megosztható helyi mérés

Ubuntu proot ARM64 Flutter3.41.4 debug software raster; SQLite NativeDatabase.memory; no ADB/physical display

A két állomáskontroll ugyanarról a 42-es revízióról, azonos 10/type készlettel, serial=8 és seed=466 értékkel indul; 8/50 út, azonos 4 állomás. A 3×3 Fényszövő célja mindkét esetben (8,3), kamera 0,5×, 196 látható cella. Külön 1 hideg + 10 meleg lerakás mindkét táblán. A before és final között nincs megtartott lagoptimalizálás; az eltérések nem gyorsulási bizonyítékok.

A 16 kamerás exportot a tényleges Térképnapló → 20 mp indítás → Bezárás → egy zoom/pan → leállítás → egyetlen másoló gomb útvonal állította elő (8/50 út × Régi/Alkony × 1×/2× × zoom/pan). Esetenként n=1: formátum- és adatfolyam-igazolás, nem kamera-sebességállítás. Emellett 160, kameramátrixot mozgató származtatott kontroll: minden kombinációban n=10 változatlan és n=10 megváltozott látható cellakészlet. Kameragyorsulás: **INCONCLUSIVE**.

A szakaszok egymásba ágyazottak, ezért ne add össze őket. Az export surface/retained/coast ideje műveleten belüli összeg; egy későbbi cache-találat nem fedi el az előző költséget. A UI/raster unpaired fejlécben n=0/1 szintetikus WidgetTest frame-minta is lehet: nem telefonos frame-idő.

| Kontroll | n | Tranzakció medián / p95 ms | Candidate CPU medián / p95 ms | Surface összeg medián / p95 ms | Tap→draw medián / p95 ms |
|---|---:|---|---|---|---|
| before/8 | 10 | 81.231 / 242.602 | 72.218 / 218.410 | 79.856 / 114.985 | 367.613 / 1221.561 |
| before/50 | 10 | 48.648 / 106.995 | 39.129 / 89.236 | 462.712 / 856.400 | 739.895 / 1179.450 |
| final/8 | 10 | 78.734 / 160.356 | 70.994 / 120.988 | 78.897 / 142.867 | 457.881 / 971.525 |
| final/50 | 10 | 41.023 / 141.187 | 29.770 / 108.021 | 415.668 / 443.222 | 621.484 / 1144.357 |

Egyetlen gyorsítási próba: zárt kontúron az első él belső/külső előjelének újrahasználata. A 33 geometriai oracle-esetből 14-ben összesen 772 normál megváltozott; ezért a próba **elutasítva és visszavonva**. A végső DuskSurface kód a grafikai commit változatlan kódja.

- [Összesített teljes JSON](summary.json)
- [Végső 38 UI-művelet teljes nyers trace](raw.json)
- [Próba előtti 38 UI-művelet](before/raw.json)
- [160 változatlan/megváltozott lefedettség kontroll](ci-control-coverage.json)
- [Pure surface előtte: n=10/10](surface-before.json)
- [Elutasított próba: n=10/10](surface-rejected-trial.json)
- [Visszaállított végső surface kontroll](surface-final.json)
- [Teljes normál/UV/koordináta ellenpéldák](surface-parity-rejected-trial.json)
- [Visszavont patch](rejected-surface.patch)
- [Végső paritás-eltérések: üres](surface-parity-final.json)
- [Candidate CPU kontroll előtte](candidate-before.json)
- [Candidate CPU kontroll végső](candidate-final.json)

Telefon: Alkony / Extended / 3D / teljes képernyő. Térképnapló → 20 mp mérés indítása → Bezárás → egy 3×3 Fényszövő lerakás → napló → leállítás → Másolás a vágólapra. Külön új ablakban csak zoomolj, másikban csak léptess; 1×/2×, Régi/Alkony azonos kiindulásról. A meglévő mentést nem állítjuk vissza; a tesztben használt SQLite-reset kizárólag memóriabeli szintetikus fixture.

[8/classic/1.0/pan](8-classic-1.0-pan.txt) · [8/classic/1.0/zoom](8-classic-1.0-zoom.txt) · [8/classic/2.0/pan](8-classic-2.0-pan.txt) · [8/classic/2.0/zoom](8-classic-2.0-zoom.txt)
[8/dusk/1.0/pan](8-dusk-1.0-pan.txt) · [8/dusk/1.0/zoom](8-dusk-1.0-zoom.txt) · [8/dusk/2.0/pan](8-dusk-2.0-pan.txt) · [8/dusk/2.0/zoom](8-dusk-2.0-zoom.txt)
[50/classic/1.0/pan](50-classic-1.0-pan.txt) · [50/classic/1.0/zoom](50-classic-1.0-zoom.txt) · [50/classic/2.0/pan](50-classic-2.0-pan.txt) · [50/classic/2.0/zoom](50-classic-2.0-zoom.txt)
[50/dusk/1.0/pan](50-dusk-1.0-pan.txt) · [50/dusk/1.0/zoom](50-dusk-1.0-zoom.txt) · [50/dusk/2.0/pan](50-dusk-2.0-pan.txt) · [50/dusk/2.0/zoom](50-dusk-2.0-zoom.txt)
