# HUMAN151 – újratelepítés utáni visszaállítás

**Átadás kész: a HUMAN151 APK a telefon Download/fluvi mappájában, a teljes
fájl SHA-256-, aláíró-, verzió- és forrásazonossága ellenőrizve.**

## Forrás és diagnózis

- Felhasználói hibajelentés: export után újratelepített app nem tud importálni.
- Megnyitott referencia: `/storage/emulated/0/Pictures/Screenshots/Screenshot_20261217-204843.png`.
  A leválasztott helyreállítási képernyő általános fájlműveleti hibát mutat.
- Kiindulás: `3b28b84ab0c90b4f67817cd6d9b78decfdaf96d7`,
  `feat/hajnal-tulelocsomag-v2`; HUMAN150 app: `a1aa445fe245a6d124eb2d6811ac434a7125b565`.
- Szabályok: AGENTS, systematic-debugging, TDD, structuring-apps, Ponytail;
  részletes specifikáció teljesen újraolvasva, Flutter-spec §13–13.2.
  Nincs UI/vizuális döntés; a hiba tényleges képernyőképét vizsgáltam.
- A repository `_syncGeneration(root)` a gyökér után annak szülőjére is
  meghívja a platform syncet. Androidon a platform maga is szinkronizálja
  a kért út szülőjét, így ez a második kérés a sandboxon kívüli `/data/data`
  vagy `/data/user/0` könyvtár megnyitását is megkísérli.
- Ezen a fizikai telefonon: `/data/data/com.termux` open+fsync sikeres,
  `/data/data` open: `PermissionError / errno 13`. Ez a jogosultsági határt
  igazolja, nem a Hajnal folyamatának naplója. ADB-hez nincs csatlakozott eszköz.
  Az eredeti hiba pontos telefonos hívási lánca ezért külön nem igazolt.

## Kompakt architektúrakapu és javítási terv

Tulajdonos: `SqliteBackupSnapshotRepository._syncGeneration`, az export,
teljes csere és rollback egyetlen közös generációszinkronizálója.
Új állapot, API, adattárolási út, séma vagy komponens nem szükséges.
A platform `syncPath` már a fájlt/könyvtárat **és szülőjét** tartósítja
Androidon és iOS-en; a repository második szülőkérését kell megszüntetni.
A kötelező fájl-, médiakönyvtár- és generáció-fsync megmarad.
Előbb a meglévő valós SQLite/crypto restart teszt kapja meg a natív sandbox
határát és friss telepítési esetét; piros eredmény után az egyetlen közös
hívás javítása, ugyanott zöld tesztek és boundary/analyze, majd jóváhagyott CI.
Az összefüggő kis javítást inline végzem; a delegálás itt többlet lenne.

## Elfogadási lista

| ID | Forrás / kódterület | Feltétel | Bizonyítás | Állapot |
|---|---|---|---|---|
| R151-1 | felhasználó / screenshot, repository + Android sync | mérhető gyökérok; korábbi kódon piros reprodukció | sandbox jogosultság + meglévő restart teszt | DONE |
| R151-2 | felhasználó + spec13 / snapshot repository | korábbi titkosított export friss DB-vel és új kulcstárral visszaállítható | valódi archive+SQLite, forrásadatok/hangbájtok, zár kikapcsolva marad | DONE |
| R151-3 | adatbiztonság / közös replace és recovery | korábban megszakadt csere rollbackje is működik, fsync és validálás megmarad | restart/recovery tesztek és célzott boundary | DONE |
| R151-4 | felhasználó / kiadás | aláírt rátelepíthető HUMAN151, pontos SHA, teljes kapu, telefonos fájl hash/aláírás | approved HUMAN workflow, tényleges letöltés Download/fluvi | DONE |

A fizikai Hajnal export/import próbája külön bizonyítás; az automatizált,
eldobható adatbázisos tesztet nem nevezzük telefonos alkalmazáspróbának.

## Javítás és ellenőrzés

- A régi kódon az új friss-telepítési eset **piros, exit1**, 00:31 tesztidő;
  üzenete pontosan `A fájlművelet nem sikerült. Próbáld újra.`.
- Javítás: az egyetlen redundáns `syncPath(directory.parent.path, true)`
  elhagyása a közös generációszinkronizálóból. A BackupFiles szerződése
  kifejezetten dokumentálja a meglévő path+közvetlen szülő fsync viselkedést.
- A meglévő restart suite platformmodellje most a kért út **szülőjére** is
  érvényesíti a sandbox határát. Ez a korábbi hamis zöld rését zárja be.
  A friss telepítés valódi app-migrátoron létrehozott DB-t és HUMAN-fixture-t
  használ, üres secure-store-ral. A korábbi változatlan crypto exportot
  importálja, megőrzi a kikapcsolt zárat, a média bájtjait és a fixture-markert.
- Célzott kör: **29/29 PASS, exit0, 02:15**:
  `backup_restart_test`, `snapshot_repository_test`,
  `platform_backup_boundary_test`, `architecture/backup_boundary_test`.
  Hat tartós journal-fázis, félbeszakadt csere, ismételt teljes csere,
  minden cél-zármód, rossz PIN és sérült DB/média változatlan védelme lefutott.
- Statikus elemzés: **No issues found, exit0, 170.1s**. Formázás kész;
  `git diff --check` tiszta. Nem futott helyi teljes regresszió vagy APK build.
- Diff-review: nem változott a fájlformátum, kriptográfia/KDF, PIN,
  rollback-journal/key lifecycle, validálás, index/trigger, séma, médiaút,
  app-lock beállítás, Android/iOS kód vagy capture/Recents-védelem.
  Az import/export/rollback egyazon repository-függvényt használja.
- A végleges közös forrás teljes kötelező kapuját a HUMAN151 workflow futtatja.

Bizonyítékok: [piros](../../evidence/human151/restore/reinstall-red.log),
[zöld](../../evidence/human151/restore/targeted-green.log),
[elemzés](../../evidence/human151/restore/analyze.log),
[telefon jogosultsági mérés](../../evidence/human151/restore/android-sandbox-permissions.json).

## Kiadás – sikeres

- Pusholt pontos buildforrás: `792a8c368ba1824f93acbd2a80a2a0b35c0d5b5f`.
- HUMAN151, normál `lib/main.dart`, rögzített SDK és változatlan teljes kapuk.
- [Egyetlen indított Actions-futás](https://github.com/elizerpist/hajnal/actions/runs/50145231191),
  indítás: 2026-12-17 20:02:36 UTC.
- A kötelező workflow-ref fast-forwarddal ugyanarra a SHA-ra került; az aktív
  munkaág megmaradt. Nincs reset, force-push vagy külön natív/vizuális audit.
- A workflow és a tényleges telefonos letöltés, hash/aláírás-ellenőrzés sikeres.


## Végleges APK és bizonyítás

- **VersionCode: 151**, versionName 1.0.0, csomag `hu.elizerpist.hajnal`.
- Buildforrás: `792a8c368ba1824f93acbd2a80a2a0b35c0d5b5f`.
- [Közvetlen APK](https://github.com/elizerpist/hajnal/releases/download/hajnal-s0-792a8c368ba1/hajnal_S0_HUMAN_792a8c368ba1.apk).
- Telefon: `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_792a8c368ba1.apk`.
- Méret: **433029477 bájt**. Nyilvános link HEAD: **HTTP200**;
  két sikeres HTTP206 átvitelből a teljes APK összeállítva, telefonon újraolvasva.
- APK SHA-256: `daddc86097833450e2a93d3145ad954dc227a3093a1bdd83c42d7e7eb9632674`.
  A telefonon olvasott teljes hash egyezik a CI-, candidate- és GitHub asset digesttel.
- `apksigner verify`: **Verifies, v2=true, 1 signer**, signer SHA-256:
  `1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383`.
  Egyezik a HUMAN150 aláírójával, 151 > 150; ARM64 támogatott.
  A manifestben szereplő teljes forrás-SHA is ellenőrizve.
- Telefonos fájlellenőrzés: **2026-12-17 20:34:16 UTC**.
- [Actions 50145231191](https://github.com/elizerpist/hajnal/actions/runs/50145231191):
  **success**, egyetlen futás, attempt1, minden lépés zöld.
- Teljes CI: **1888/1888 PASS**, 13:28 tesztidő; analyze **No issues found (39.0s)**;
  generált DB és v25 schema-diff kapu zöld. Teljes forráskapu 19:30,
  aláírt build 20:23:29–20:27:16 UTC. Nincs újrafuttatás vagy kapulazítás.

[Telefonos ellenőrzés](../../evidence/human151/delivery/phone-verification.json),
[CI-eredmény](../../evidence/human151/delivery/ci-success.json),
[CI-kivonat](../../evidence/human151/delivery/ci-verification-summary.txt),
[aláírás](../../evidence/human151/delivery/signature.txt),
[APK-azonosság](../../evidence/human151/delivery/badging.txt).

A piros/zöld automatizált reprodukció valódi libsodium-konténert, SQLite DB-t,
friss telepítési adatbázist, üres secure-store-t és a natív adapter sandbox-
szülőkorlátját használta. A fizikai Hajnal alkalmazásban az újratelepítés és
saját adatokat tartalmazó export/import próba **nem futott le**; ezt nem
állítjuk igazoltnak. A telefonos fájlátadás nem jelent automatikus telepítést.
A korábban megszakadt csere helyreállítási útja ugyanazon javított repositoryt
használja, külön restart esetekben zöld. Nincs új séma, fájlformátum vagy PIN-szabály.

Ez az átadási napló és az APK-ellenőrzési evidence külön dokumentációs commit;
**nem új buildforrás, nem indítunk rá új APK-t**.
