# Napi reflexió v2 — HUMAN v140 átadási jegyzék

- [Közvetlen aláírt APK](https://github.com/elizerpist/hajnal/releases/download/untagged-452cb5ffd806cbcb0dfe/hajnal_S0_HUMAN_5387bcb48b7d.apk)
- [Gépi ellenőrzési jegyzék](https://github.com/elizerpist/hajnal/releases/download/untagged-452cb5ffd806cbcb0dfe/hajnal-v140-handoff.json)
- [Sikeres HUMAN futás](https://github.com/elizerpist/hajnal/actions/runs/49112384167), attempt1, workflow_dispatch.
- Alkalmazáscommit: `5387bcb48b7d8f0d941b2d12cbaec375441365e0`.
- Célzott ellenőrzés, tesztek és journal ebben a commitban, a végleges build előtt.
- Normál belépés: `lib/main.dart`, az engedélyezett HUMAN profile build.
- Csomag: `hu.elizerpist.hajnal`; versionName `1.0.0`, versionCode **140** (>139).
- APK: `hajnal_S0_HUMAN_5387bcb48b7d.apk`, **428787084 bájt**.
- A ténylegesen telefonra letöltött APK SHA-256-a:
  `a51e3499b6a8d643b876048357ad40268709f816d4fb9e38458155197abe5f86`.
- Aláíró SHA-256:
  `1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383`.
- Helyi fájl: `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_5387bcb48b7d.apk`.

A jóváhagyott HUMAN workflow a pontos forráscommiton egyszer futtatta a
teljes ellenőrzést az aláírás előtt: **1429 Flutter-teszt zöld**, teljes
analyze, formázás, exports/release-ellenőrzések, DST, codegen-diff és v20
sémadiff sikeres. A régi, foglalt SHA nem indult újra.

A build után csak átadási azonosságellenőrzés történt: a tényleges letöltés
SHA-256-a a candidate.json, a hajnal-human-artifact.json és a GitHub asset
digest értékével is egyezik. A bájtméret azonos. Az apksigner verify
sikeres (exit0), egyetlen, a repository pinjével egyező aláíróval. Az aapt
szerint a csomag/verzió helyes és a manifestben a teljes forrás-SHA szerepel.
Az exact-SHA foglalás a fenti egyetlen futáshoz kötött. A letöltési URL a
végső release-jegyzék frissítése után lett kiolvasva.

A kiadásvázlat tesztjelölt marad. Fizikai telefonos mikrofon- és
billentyűzetelfogadás nincs állítva; ezt a tulajdonos végzi. Személyes mentéshez
nem történt hozzáférés. Ez a jegyzék és a checklist lezárása dokumentációs
utóbejegyzés; az APK forráscommitja változatlan.
