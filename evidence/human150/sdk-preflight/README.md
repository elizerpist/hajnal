# Rögzített SDK és natív crypto elővizsgálat

2026-12-17, a felhasználó SDK-/alkalmazászár-pontosítása után.
Az alkalmazás production pubspec/lock fájlja változatlan. Két izolált cache-projekt
az eredeti teljes pubspec/lock készletet használja, a meglévő record_ios path
ugyanarra a harmadik féltől származó forrásra mutat. Nincs dependency override a
sodiumhoz, SDK-frissítés, saját native binding vagy külön APK/CI.

SDK: Flutter3.41.4 (`ff37bef603469fb030f2b72995ab929ccfc227f0`), Dart3.11.1,
Ubuntu/proot linux_arm64. A csomag- és hivatalos SDK-metaadat a JSON-ban.

| Vizsgálat | Eredmény |
|---|---|
| `sodium: 4.1.5+1`, `flutter pub get` | exit1, nem oldható fel; minimum Dart3.14 |
| `sodium: 4.0.2+1`, `flutter pub get` | exit0 az alkalmazás teljes függőségi készletével |
| `dart run tool/native_crypto_probe.dart` | exit0, natív libsodium1.0.21, saját csomag-build hookkal |
| Argon2id13,64MiB,3ops,p1,32B,16B só | független natív referencia egyezik; egy deriválás432ms |
| XChaCha20-Poly1305 secretstream,64KiB | 200003 bájt pontos visszaolvasás, eltérő streamdarabolással |
| Rossz PIN / vezető nullák | elutasítva; a 00123456 és 123456 nem azonos |
| Ciphertext módosítás / bájtcsonkolás | elutasítva |
| Teljes utolsó blokk/final tag hiánya | StreamClosedEarlyException |

A probe csak determinisztikus szintetikus bájtokat/PIN-t használ. A kulcsokat
felszabadítja, a password bufferét nullázza. A KDF és stream worker isolate-ban fut.
A referencia a rendszer libsodium crypto_pwhash C API-jával, azonos szintetikus
PIN/só/Argon2id13 paraméterekkel külön kiszámított32 bájt. Nem saját algoritmus.
A próba forrása `.dart.txt`, hogy az app jelenlegi, még sodium nélküli függőségeivel
ne kerüljön tévesen az alkalmazás normál analyzer-scope-jába.

A teljes lock-delta külön fájl: 5 hozzáadott csomag, 3 szükséges visszalépés
(hooks2.0.2→1.0.3,code_assets1.2.1→1.0.0,objective_c9.5.0→9.3.0).
A production lock ezt még nem vette át; a Mentés V1 integrációs/kiadási kapuja
ellenőrzi majd az összes közös függőséget. A kezdeti próba a record_ios path
hiánya miatt exit66-tal megállt; a setup-log megőrizve, a forrás-symlink bekötése
után a két valós dependency-eredmény a fenti táblázat szerinti.

A configure SIGABRT-signal warninggal befejeződött; a könyvtár elkészült és a
műveletek futottak. Ez nem fizikai Android/iOS app-mérés. Nincs még végleges
konténer-/DB-/rollback round-trip vagy platform-fájlválasztó bizonyítás; ezek
B1–B5-ben hátravannak. A végleges közös APK egyetlen későbbi kiadás marad.

Reprodukció a rögzített Ubuntu SDK-val: eredeti app pubspec és lock másolata,
az adott pontos sodium dependency-sor hozzáadása, `flutter pub get`, majd a
mellékelt `.dart.txt` forrás `tool/native_crypto_probe.dart` néven és
`/home/flutteruser/flutter/bin/cache/dart-sdk/bin/dart run tool/native_crypto_probe.dart`.
A logok sorvégi whitespace-je normalizált; más szövegmódosítás nincs.
