# Fontos commitok

A telefonon kipróbált, későbbi összehasonlításhoz megőrzendő Hajnal-buildek.

## 2026-12-11 | Ösvény renderrefaktor, HUMAN v131

- **Commit:** [`1076fca33cfb0264ff49a69f9ba6a3f706bc5873`](https://github.com/elizerpist/hajnal/commit/1076fca33cfb0264ff49a69f9ba6a3f706bc5873)
- **Git commit neve:** `Record final A/B and close render refactor regressions before HUMAN`
- **Build:** [aláírt HUMAN v131, GitHub Actions](https://github.com/elizerpist/hajnal/actions/runs/48779011454)
- **Telefonos visszajelzés:** eddigi legjobb alap. A lag később jelentkezik, de a jutalomállomásokkal telepakolt pálya továbbra is használhatatlanná lassul. Megőrzendő összehasonlítási alap, nem lezárt teljesítményjavítás.

A terhelt Android profile mérés Alkony / Extended / 3D módban, 22 úttal és 8 állomással indult. Két útlerakás kb. 381–382 ms volt inputtól rajzbeadásig; ebből kb. 280–287 ms a terep-előkészítés tartalék ága. A kamera műveleteinél a terep gyorsítótár-találat volt, de az ablak egészében a párosítatlan raster medián 122 ms. Ezek nem fizikai megjelenési idők, és a mérés nem választja szét a grafikai rétegek költségét.
