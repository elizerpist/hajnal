# HUMAN 150 — közös UI/swipe és Mentés V1 átadás

**Átadás kész:** a közös HUMAN150 APK a telefon Download/fluvi mappájában van; a teljes fájl hash-, aláírás- és identitásellenőrzése sikeres.

- Teljes buildforrás: `a1aa445fe245a6d124eb2d6811ac434a7125b565`.
- Ág: `feat/hajnal-tulelocsomag-v2`, a meglévő munka megőrizve.
- [Rögzített implementációs prompt](https://github.com/elizerpist/hajnal/blob/a2017cde51523a7c7bdfc0a1c854d94020dd623e/docs/implementation/HAJNAL_HUMAN149_MENTES_ES_FINOMITAS_IMPLEMENTACIOS_PROMPT.md).
- [Elfogadási mátrix és implementációs napló](HUMAN150_IMPLEMENTACIOS_NAPLO.md).
- [Végső HUMAN workflow](https://github.com/elizerpist/hajnal/actions/runs/50119176074), verziókód150.

## A közös forrás tartalma

`7a1be5e1178ea4c7714f340dc0e700d1da46d6ca`: T1–T4, F1–F6 és P1 UI/swipe
javítások. A működő editor, történeti identitások, napi korlát és capture-védelem
megmaradnak. A saját mechanizmus helyett közös drag/settle, starter és naptárhatár.

`bdd12b1d8cbc430a9d27871cafd6fc2786b79d81`: mentés adatcore, ellenőrzött DB/média
snapshot, libsodium hitelesített hordozható konténer, tartós teljes csere és
külön készülékkulcsos rollback/recovery. Nincs merge, nincs új séma/migráció.

`d7add88d3d8ff043c81f0d501098e293fe230a93`: mentés UI, onboarding/beállítás
belépés, Android/iOS dokumentumadapterek, alkalmazásleállítás/újranyitás és
reset, valamint a boundary és szintetikus platformközi bizonyítás bekötése.

`e6595424182f51827a6e0038602921c63ff78ef1`: egyetlen boundary expect formázása;
alkalmazáskód, natív kód, tesztfeltétel és adatbiztonsági kapu változatlan.

A cél app-zármódja és secure-store titka megmarad, mode0 is megengedett. Új
telefonon az alkalmazászár továbbra is a meglévő onboarding-választás szerint
állítható be; a mentési PIN külön és kötelező. Flutter3.41.4/Dart3.11.1,
sodium4.0.2+1; nincs SDK-frissítés vagy külön aláírt crypto-próbabuild.

## Meglévő helyi bizonyítás és a kiadási korrekció

- Végső célzott kör: **84/84 PASS, exit0, 03:29**; változatlan kódon nem ismételtük.
- Az utána befejezett statikus elemzés: **No issues found, exit0, 162.5s**.
- [Célzott log](../../evidence/human150/backup/backup-final-targeted.log),
  [elemzés](../../evidence/human150/backup/backup-final-analyze.log).
- Egy összefüggő diff-review: import előtti validálás, read-only cancel,
  restart/rollback, DB-index/trigger/ID high-water, média és cél lock megőrzése.
  További igazolt kiadási apphiba nem került elő.
- [Első futás](https://github.com/elizerpist/hajnal/actions/runs/50108016978):
  a formatter egy hiányzó sortörést jelölt a backup_boundary_test.dart-ban,
  exit1 az APK-fordítás előtt. Helyben a rögzített formatter javította; a
  célzott új ellenőrzés 0 changed, exit0. Tesztfeltételt nem gyengítettünk.
  Az új SHA új attempt1 futást kapott, nem ugyanazt futtattuk vakon újra.

- [Második futás](https://github.com/elizerpist/hajnal/actions/runs/50109257431):
  **1887/1887 Flutter PASS (10:44)** és statikus elemzés0jelzés (28.3s),
  generált DB-kód eltérés nélkül. Eredeti SHA:
  `e6595424182f51827a6e0038602921c63ff78ef1`. A Drift CLI a közös verziókonstansos
  getter miatt a célkönyvtárból nem tudott automatikus fájlnevet képezni.
- `d33fc58de161b17a53cc0dcd1fafebb37c6ee6e2`: kizárólag explicit kimeneti
  JSON-fájlnév a kiadási sémadumpnak. Az alkalmazás/natív/függőség változatlan.
  A helyi célzott sémadump + v25 diff exit0; az érintett workflow boundary1/1PASS.
  A teljes schema writer, referencia-diff és a meglévő verzió25 boundary megmarad.
  Az új SHA a változatlan teljes workflow-kaput kapta.

- [Harmadik futás](https://github.com/elizerpist/hajnal/actions/runs/50114457898):
  teljes kapu PASS, **1887/1887 Flutter PASS (09:47)**, elemzés0jelzés (29.7s),
  generált DB-kód és v25 sémadiff eltérés nélkül. Eredeti SHA:
  `d33fc58de161b17a53cc0dcd1fafebb37c6ee6e2`. A Kotlin-fordításnál a BackupFiles
  két nem publikus OsConstants.O_DIRECTORY hivatkozása megállította a buildet.
- `a1aa445fe245a6d124eb2d6811ac434a7125b565`: a natív syncPath-adapter publikus
  O_RDONLY|O_NOFOLLOW|O_NONBLOCK flaget és a megnyitott fájl/szülőkönyvtár
  explicit típusellenőrzését használja fsync előtt. A symlink-, tartóssági és
  capture-védelem megmarad. Helyben a teljes BackupFiles.kt Kotlin2.2.20
  fordítása az Android36 SDK és Flutter3.41.4 embedding ellenében exit0;
  az érintett, szigorított boundary1/1PASS. Kizárólag osztály/JAR fordult,
  helyi APK-build nem volt. A végleges pontos SHA változatlan teljes kaput kapott.

## Adatbiztonsági hibasor

| Eset | Bizonyítás | Eredmény |
|---|---|---|
| Rossz PIN, vezető nulla, hibás kulcsmód | crypto_archive_test | elutasítás, aktív adat érintetlen |
| Manipulált/csonka csomag, hiányzó final tag, nem támogatott verzió | crypto_archive_test + crypto_manifest_test | elutasítás a publikálás előtt |
| Hiányzó ready média, hibás owner/útvonal/DB-reláció | snapshot_repository_test | staging elutasítása, aktív adat érintetlen |
| Kevés hely | backup_service_test | nincs írólezárás vagy csere |
| Ellenőrzés közbeni Mégsem | backup_cancel_test + backup_page_test | staging törlése, nincs preview vagy aktív írás |
| Hiányzó DB-index/trigger | schema_normalization_test | eredeti app-séma és ID high-water visszaáll a privát stagingben |
| Csere/write/open hiba | backup_service_test + backup_restart_test | régi generáció helyreáll, hiba esetén recovery evidence megmarad |
| Tartós fázisnapló utáni új service-példány | backup_restart_test, valódi SQLite/média/sodium/fájlnapló | ép régi vagy ellenőrzött új állapot, nincs kevert megnyitás |
| Ugyanazon csomag kétszeri teljes importja | snapshot_repository_test + backup_restart_test | nincs duplikálás, cél zárbeállítása és titka megmarad |

## Külön jelölt platformkorlát

A hordozhatósági próba eltérő szintetikus Android/iOS fájlgyökerekkel és
secure-store-okkal futott. Fizikai Android/iOS fájlválasztó és teljes
export/import nem futott; nincs elérhető ADB-készülék vagy iOS futtató.
Ez nem valódi telefonköltöztetés igazolása. A felhasználó legutóbbi utasítása
szerint külön jelöljük, nem új kiadási előfeltételként kezeljük.

## APK és teljes kiadási bizonyítás

- **[Közvetlen APK](https://github.com/elizerpist/hajnal/releases/download/hajnal-s0-a1aa445fe245/hajnal_S0_HUMAN_a1aa445fe245.apk)**, 433029473 bájt; egyetlen új HUMAN150 APK.
- **Teljes buildforrás:** `a1aa445fe245a6d124eb2d6811ac434a7125b565`.
- **APK SHA-256:** `98b45ca673f3a8a6da268bb21352e1659fb3cfc18d85356801a0606b75cfa823`.
- **Verziókód150**, verziónév1.0.0; csomag `hu.elizerpist.hajnal`;
  normál `lib/main.dart` HUMAN profilbuild, ARM64 támogatással.
- **Telefon:** `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_a1aa445fe245.apk`.
- A telefonra letöltött teljes fájlon a helyi apksigner **v2 PASS**, egy aláíró:
  `1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383`, a HUMAN149-cel azonos.
  A helyi aapt igazolta a csomagot, verziókódot és beágyazott teljes forrás-SHA-t.
  Azonos csomag/aláíró és nagyobb verziókód alapján rátelepíthető csomag;
  tényleges készülékes telepítés/export/import nem volt része a bizonyításnak.
- A teljes SHA-256 egyezik a CI-metaadattal, candidate.json-nal és a GitHub
  asset digestjével. A bejelentkezés nélküli közvetlen link HEAD **HTTP200**;
  a lassú hálózaton megőrzött prefix után két publikus Range GET **HTTP206**
  fejezte be a letöltést. Mindkét rész pontos hossza ellenőrizve, összefűzés után
  teljes fájlhash és aláírás ellenőrizve. A `.part` csak ezután lett `.apk`.
- Telefonos fájlellenőrzés lezárva: **2026-12-17 18:30:38 UTC**.
- **[Végső Actions SUCCESS](https://github.com/elizerpist/hajnal/actions/runs/50119176074)**,
  attempt1: **1887/1887 Flutter PASS (10:30)**, statikus elemzés0jelzés (30.3s),
  formátum és Python kiadási/export/natív szabálykontrollok; build_runner,
  generált DB-kód és teljes **v25 sémadiff eltérés nélkül**. A teljes kapu után
  Android/Kotlin és a signed HUMAN fordítás, signer/identitás/hash kapu és
  a feltöltés is sikeres. APK elkészült18:13:13UTC, 433.0MB.
- [Telefonos bizonyítás](../../evidence/human150/delivery/phone-verification.json),
  [helyi aláírás](../../evidence/human150/delivery/signature.txt),
  [APK-metaadat](../../evidence/human150/delivery/hajnal-human-artifact.json),
  [CI-állapot és lépések](../../evidence/human150/delivery/ci-success.json).

Az elfogadási mátrix T1–T4/F1–F6/P1/B1–B5/ARC/R1 sorai a hivatkozott
ellenőrzési módszer szerint DONE. A fizikai Android/iOS export/import és picker
korlátja fent külön szerepel, a felhasználó legutóbbi utasításának megfelelően.
Az átadási napló/evidence véglegesítése dokumentációs commit; nincs új APK-build.

