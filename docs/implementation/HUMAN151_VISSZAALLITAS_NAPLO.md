# HUMAN151 – újratelepítés utáni visszaállítás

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
| R151-4 | felhasználó / kiadás | aláírt rátelepíthető HUMAN151, pontos SHA, teljes kapu, telefonos fájl hash/aláírás | approved HUMAN workflow, tényleges letöltés Download/fluvi | NOT DONE |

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
