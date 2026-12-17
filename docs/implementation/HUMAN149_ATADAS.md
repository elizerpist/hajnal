# HUMAN149 – kiadás és telefonos átadás

Kezdés: 2026-12-17 11:17:18 UTC. A felhasználó most kifejezetten kérte az APK-t
és a telefonra letöltést; ez felülírja az előző, már lezárt implementációs feladat
APK-tilalmát. A meglévő feature ág és az alkalmazáskód megmarad.

Implementációs forrás: `86c8236a29913811270eceeccda238a2ed754373`.
Javított buildforrás: `ac4f3fa23b132a3e1f03e0bf089521799a7926be`.
[Elkészült 11 pontos csomag és bizonyíték](HUMAN148_UTANI_JAVITAS_NAPLO.md).
HUMAN148: versionCode148; az új csomag tervezett kódja149.

| ID | Forrás / tulajdonos | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| R1 | user / meglévő HUMAN workflow | exact forrás, teljes CI és változatlan v25 séma zöld | Actions attempt1, build előtti kapu SUCCESS | DONE |
| R2 | user / meglévő signing + artifact gate | normál lib/main.dart, helyes csomag, kód149, a korábbi signerrel azonos aláírás | CI inspect + helyi apksigner/aapt PASS | DONE |
| R3 | user / telefonos letöltés | egyetlen teljes APK a Download/fluvi mappában, CI-vel egyező SHA-256 | teljes helyi fájl hash, méret és asset digest egyezik | DONE |
| R4 | user / átadás | elérhető közvetlen link, teljes SHA, hash, Actions és pusholt napló | publikus teljes HTTP200 letöltés + dokumentációs push | DONE |

A kiadási workflow a meglévő `feat/osveny-render-refactor` indítórefet igényli;
annak előreléptetése fast-forward, a munkafa végig `feat/hajnal-tulelocsomag-v2`.
Egyetlen új HUMAN-futás indul a pontos forrásra, verzió149-cel. Nincs helyi
APK-build, új natív/vizuális audit, kiadási kapu lazítása vagy vak újraindítás.
A végső napló csak dokumentációs commit lesz, az APK forrását nem változtatja.

## Indított futás

- Actions: https://github.com/elizerpist/hajnal/actions/runs/50040819451
- Job: `154262223722`, attempt1, indítás: 2026-12-17 11:19:52 UTC.
- A validáció és az exact-SHA draft/reservation kapu sikeres. A draft célpontja
  a teljes forrás-SHA, benne az egyetlen ehhez a futáshoz kötött reservation.
- Az indítóref fast-forward előrelépett `c12e8eeb…` → `86c8236a…`; a munkafa
  változatlanul a `feat/hajnal-tulelocsomag-v2` ágon van. Nincs reset/checkout.
- A teljes forrás/séma kapu 11:31:50 UTC-kor piros: 1778 sikeres, 1 sikertelen
  Flutter-teszt. Az elemzés 0 hibás (24.5 s). Build/sign/inspect/stage kihagyva.
- Pontos eset: `post148_history_layout_test.dart`,
  `small anchored reader reserves text and buttons before audio`.
  A hiba az olvasó nyitása előtt: hónapfejléc 22 px alsó overflow,
  majd a képernyőn kívüli lista miatt hiányzó eseménykártya.
- A külön capture nélküli piros→zöld futás által igazolt teszt-fixture hiba: a fontbetöltő a capture környezeti változóhoz
  kötött, a kis képernyős eset önállóan nem is hívja. A CI Ahem fonttal mér,
  a korábbi képes célzott kör valódi Roboto betűkkel futott.

## Szűk teszt-fixture javítási kapu

A `$structuring-apps` kompakt ellenőrzése: a tulajdonos a meglévő
`history_visual_fixture.dart` fontbetöltő; nincs új állapot, alkalmazásmechanizmus
vagy adatírás. Minden hívó megkeresve (history layout/reader/calendar és onboarding
calendar). A meglévő fontbetöltés használandó, új harness nélkül.

| ID | Forrás / kódhely | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| F1 | CI / history fixture + kis képernyős teszt | normál, capture nélküli és önálló futás valódi appfonttal; az összes geometriai állítás megmarad | CI-azonos piros reprodukció, majd 1/1 és 34/34 célzott zöld | DONE |
| F2 | user / diff | app, natív mérés, séma, workflow és aláírás nem változik | diff + format/analyze 0 jelzés | DONE |

A piros SHA reservationje megmarad auditnak. Csak igazolt javítás és zöld célzott
ellenőrzés után indulhat új, pontos javított SHA-ra kötött HUMAN149 futás.


11:37–11:40 UTC: a kis képernyős eset önálló, capture változó nélküli futása
ugyanazzal a 22 px overflow-val piros. A két tesztfájlos fontbetöltési javítás
után ugyanaz az eset 1/1 PASS, változatlan geometriai állításokkal (6 s tesztidő).
A javítás nem alkalmazás-layout javítás: a tesztben az app Roboto és MaterialIcons
fontjai töltődnek, ahogy a korábbi képes mérésben is. A capture opcionális marad.
A következő bekezdések rögzítik a teljes fixture-hívói kör és az elemzés zöld eredményét.

11:43 UTC: a teljes érintett font-fixture kör **34/34 PASS**, capture változók
nélkül: post148_history_layout, history_reader, history_calendar_v2,
post148_calendar. Tesztidő 46 s, a proot Flutter-előkészítése külön idő.
Az önálló 1/1 eset átfed ezzel, nem további külön regressziószám.
A célzott Dart formátum-ellenőrzés 2 fájlt vizsgált, 0 változás.
A diff pontosan két tesztfájl, 2 beszúrás/2 törlés; az app/natív/séma/workflow
útvonalak diffje üres. A teszt sem assertet, sem méretfeltételt nem gyengít.

11:44 UTC: célzott statikus elemzés **0 jelzés**, 43.8 s. A diff átnézve,
commit és feature push sikeres. Javított teljes buildforrás:
`ac4f3fa23b132a3e1f03e0bf089521799a7926be`.
A `86c8236a…` alkalmazás-/natív/buildbemenetei byteazonosak ezzel; csak a két
fent nevezett teszt változott. A korábbi termékellenőrzések nem lettek új
natív vagy vizuális auditnak alávetve. A kötelező teljes CI megmarad.

## Javított forrás kiadási futása

Actions: https://github.com/elizerpist/hajnal/actions/runs/50045195824,
attempt1. Source `ac4f3fa23b132a3e1f03e0bf089521799a7926be`, versionCode149.
A draft és a workflow-indítóref pontosan erre a SHA-ra mutat; mindkét push
fast-forward. Az aktív munkafa ága változatlan. Az előző SHA nem kap újrafutást.

A javított futás job ID-ja `154277315359`. Az exact-SHA/version és draft/reservation
kapuk zöldek, a teljes forrásellenőrzés 11:47 UTC körül indult.

Helyi javítási bizonyíték: [eredeti piros](../../evidence/human149/checks/small-red.log),
[önálló zöld](../../evidence/human149/checks/small-green.log),
[34/34 célzott zöld](../../evidence/human149/checks/font-targeted.log),
[formátum](../../evidence/human149/checks/font-format.log),
[elemzés](../../evidence/human149/checks/font-analyze.log).

11:59 UTC végére a javított forrás teljes build előtti CI-kapuja **SUCCESS**.
A build csak ezt követően indult. A forrás, a teljes tesztkör, generált
adatbáziskód és v25 sémadump kötelező kapuját nem kerültük meg.

## Lezárt kiadás és telefonos fájl

- **Buildforrás:** `ac4f3fa23b132a3e1f03e0bf089521799a7926be`.
- **HUMAN149:** 1.0.0, **versionCode149**, csomag `hu.elizerpist.hajnal`;
  normál `lib/main.dart` profilbuild a meglévő engedélyezett HUMAN útvonalon.
- **[Közvetlen APK](https://github.com/elizerpist/hajnal/releases/download/hajnal-s0-ac4f3fa23b13/hajnal_S0_HUMAN_ac4f3fa23b13.apk)**,
  430603586 bájt.
- **APK SHA-256:** `cfd0a865e4bb3d6376c3fa4527ca5b98d93eb88ea90f020680fdca8a4a6d13e8`.
- **Telefon:** `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_ac4f3fa23b13.apk`.
  A teljes, bejelentkezés nélküli publikus letöltés HTTP200, 19 s, 430603586 bájt.
  A helyi SHA-256 egyezik a CI-metaadattal, a GitHub asset digestjével és a
  külön nyilvános checksum sidecarral. Helyi ellenőrzés lezárva:
  **2026-12-17 12:04:55 UTC**. A `.part` csak az összes ellenőrzés után lett
  végleges `.apk`; egyetlen új HUMAN149 APK készült/került a telefonra.
- A telefonra letöltött fájlon a helyi `apksigner` **v2 PASS**, az aláíró
  `1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383`,
  a HUMAN148-cal azonos. `aapt`: helyes csomag, kód149, név1.0.0, teljes
  beágyazott forrás-SHA, ARM64 támogatás, `allowBackup=false`; privacy probe nincs.
  Azonos csomag/aláíró és nagyobb verziókód alapján rátelepíthető csomag.
- **[Actions SUCCESS](https://github.com/elizerpist/hajnal/actions/runs/50045195824)**,
  job154277315359, attempt1, 11:45:15–12:01:42 UTC. Teljes CI:
  **1779/1779 Flutter PASS**, statikus elemzés0jelzés (26.1 s), formátum,
  Python kiadási/export/natív-harness szabálykontrollok, build_runner,
  generált DB-kód és **v25 sémadump eltérés nélkül**.
- Build előtti kapu: **11:46:47–11:59:14 UTC**; Flutter-tesztek tesztideje9:11.
  Aláírt fordítás **11:59:14–12:01:16 UTC**, identitás/hash kapu12:01:17-ig,
  feltöltés12:01:38-ig. Nincs újrafutás ugyanarra a SHA-ra, sem új natív vagy
  vizuális audit. Az első piros forrás nem jutott APK-fordításig; a második,
  igazolt teszt-fixture javítás utáni forrás egyetlen APK-t eredményezett.

[Géppel olvasható telefonos bizonyíték](../../evidence/human149/checks/phone-artifact-verification.json),
[CI-összefoglaló](../../evidence/human149/checks/ci-summary.log),
[pontos job-időpontok](../../evidence/human149/checks/actions-jobs.json),
[helyi aláírásellenőrzés](../../evidence/human149/checks/signature.txt).
Az aláírás, checksum, artifact és build-metaadat a nyilvános release assetjei
között is elérhető. E napló és bizonyítékai dokumentációs push; az APK forrását
nem változtatják, új buildet nem igényelnek.

**Korlátok:** fizikai telepítést/rátelepítést nem végeztem. A korábban jelzett
Nothing OS screenshot/Recents hardveres elfogadást, külön iOS-buildet és a
csomagon kívüli kézi titkosított export/importot nem vizsgáltam újra. Ezeket
nem állítja elvégzettnek sem a CI, sem a telefonra letöltés.
