# V6 · élő takaró és cache-elt appváltókártya

Forrás: `bdf7660ccaa5117c866fa5d2296143f6cec9fa5d` V6 prompt §2;
V5 bázis `1383347547d9b94feb62482cfd45f02c10cebfb1` és
`evidence/napi-reflexio-v5/privacy.md` közvetlenül elolvasva.

## Mi igazolt és mi nem?

A V5-ben hozzáadott natív `windowBackground`/szemdrawing már létezik, nem
ismételjük meg. A telefonos fehér/szürke cache-elt kártyán nem volt látható
személyes tartalom. A live takaró és az OS által tárolt helyettesítő két eltérő
renderelési út. A Nothing launcher középre tett szemének támogatása nincs
igazolva; az eredeti telefonhoz nincs ADB-hozzáférés (`adb devices`: üres).
Nem állítjuk, hogy a forrásvizsgálat fizikai mérést helyettesít.

2026-12-14-én közvetlenül lekért hivatalos platformforrások:

- [Activity.setRecentsScreenshotEnabled](https://developer.android.com/reference/android/app/Activity#setRecentsScreenshotEnabled(boolean)):
  az Activity Recents screenshotját tiltja. Nem egyéni képet ígér; a rendszer
  használhatja a téma hátterét. A `FLAG_SECURE` ettől külön védelem.
- [AOSP Activity.java](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/core/java/android/app/Activity.java):
  a fenti publikus API szerződése; `onApplyThemeResource` állítja a téma
  `colorBackground` értékét a task leírásába.
- [AOSP AbsAppSnapshotController.java](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/services/core/java/com/android/server/wm/AbsAppSnapshotController.java):
  `drawAppThemeSnapshot` a `taskDescription.getBackgroundColor()` értékét
  opaque színné alakítja, `drawColor`-ral kitölti a kártyát, majd a
  rendszersávokat rajzolja. Ebben az ágban nincs középre tett drawable.
- [TaskDescription.Builder](https://developer.android.com/reference/android/app/ActivityManager.TaskDescription.Builder#setBackgroundColor(int))
  és [AOSP ActivityManager.java](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/core/java/android/app/ActivityManager.java):
  publikus API33+ háttérszín. A régi TaskDescription mutátorai és nyers
  ikon-erőforrás getterei nem publikusak; ezeket nem hívjuk.

A web olvasó a fenti oldalakat nem tudta kibontani; az AOSP három fájlja a
hivatalos `?format=TEXT` végpontról, base64 dekódolással közvetlenül olvasva.
Ez az AOSP ág bizonyítéka, nem Nothing implementációs bizonyíték.

## Egyetlen tulajdonos és minimális változás

`RecentsPrivacy.kt` kizárólag API33+-on publikus `TaskDescription.Builder`
útján beállítja a háttérszínt. Az alpha mindig 255; színforrás a meglévő
`privacy_background`, majd a már létező `lock_guard/privacyColors` aktuális
témaszíne. Nincs második tématoken, külön takaró vagy lifecycle állapotgép.
A meglévő manifest alkalmazáscímke és `applicationInfo.icon` kerül továbbra
is a task fejlécébe; a szem nem váltja le a Hajnal ikonját. A repóban a V6
előtt nem volt más `setTaskDescription` hívó vagy dinamikus taskikon.

Közvetlenül átnézett referenciák: a teljes részletes specifikáció, különösen
§20 adatvédelem és §25 UX; Flutter specifikáció §§11.3–14; a
`docs/references/source-of-truth/designnkovetelmenyek.png` és
`sponzor_profil_beallitasok.png` közvetlenül megnyitva. Nincs HTML- vagy
alkalmazáson belüli designváltozás.

A MainActivity capture/lifecycle rendje, a LockGate, unlock, iOS
SceneDelegate/AppDelegate privacy része, backup és adatbázis érintetlen marad. A helper nem
kap ablakot, nem módosít screenshot-védelmet és nem kér screenshotot. API33
alatt a meglévő natív témás fallback marad. Ha a launcher a színt is ignorálja,
a biztonságos rendszerkártyát tartjuk meg; nincs timinghack vagy OEM API.

## Döntő A/B/C szintetikus kontroll

A debug variánsban külön `RecentsPrivacyProbeActivity`/task:

- A: explicit task háttér **cián**, `#00c8e8`;
- B: statikus `windowBackground` **arany**, `#ffcc00`, középen meglévő szem;
- C: élő takaró **magenta**, `#ff00b8`, `C: LIVE SYNTHETIC COVER` felirattal;
- D: védendő, kizárólag szintetikus **zöld**, `#44ee22`. Egyetlen alkalmazás-
  vagy személyes adatot sem olvas, Fluttert/adatbázist nem nyit.

A probe csak a debug manifestben van; a profile/release HUMAN APK nem
kaphatja meg. Egy új, külön affinity-jú task elkerüli a régi task cache-ét;
a kontroll nem töröl alkalmazásadatot. A probe ugyanúgy tiltja a Recents
screenshotot és pause előtt `FLAG_SECURE`-t állít; ezeket nem oldja fel.
Visszatéréskor a C takaró fent marad.

`RecentsPrivacyProbeTest` az effektív `taskInfo.taskDescription` háttérszínét
és címkéjét ellenőrzi. Az elvárt manifest ikon-erőforrást külön rögzíti; az
eszköz `dumpsys activity activities` kimenete tartalmazza az effektív task
metaadatot. Az ikon feljegyzése nem jelenti középre tett háttérikon igazolását.

A `scripts/reflection_v6_privacy_control.sh` dedikált szintetikus CI
emulátoron, előre telepített debug app + androidTest APK mellett fut:

1. Közvetlen Recents billentyűzet nélkül, majd új szintetikus taskban nyitott
   teszt-billentyűzettel: nyolc-nyolc képminta, D-szín egyikben sem maradhat. Az effektív háttér A. Ez mintavétel, nem minden
   fizikai képkockára vonatkozó garancia.
2. Hajnal probe → Settings → Recents → előző kártya; külön screenshot és
   A/B/C/D pixelszám. Visszatéréskor a C takaró szemantikája jelen van, D
   nincs. A `FLAG_SECURE` miatt a screenshot a C-t is kitakarhatja; ebből
   nem következtetünk az élő magenta kép megjelenésére.
3. Új szintetikus probe task → másik app → `am kill` kizárólag háttérprocessz.
   Csak üres PID után készül a cache-elt kártya képe. A már lementett képet
   ugyanaz a natív pixel-osztályozó elemzi; ezután újraindulhat a tesztprocessz.
4. A/B/C külön eredmény; B csak arany háttér **és** szemszín jelenlétével
   jelölhető statikus szemes drawable-nak. Ha a kártya nem azonosítható,
   a kontroll hibával áll le, a képet meg kell vizsgálni. Nem lesz belőle
   automatikus „ikon támogatott” állítás.

A szintetikus kontroll sem módosít felhasználói adatot. Nem `pm clear`, nem
`force-stop`, nem task-rejtés. Nem futtatható személyes adatos telefonon.

## Ellenőrzési napló

A boundary teszt a helper előtt elkészült. Előzetes forrás RED (exit1):
`AssertionError: RED: explicit public opaque TaskDescription background missing`.
A két új Dart boundary a publikus API/opaque háttér/eredeti fejlécikon és
kizárólag debugba kerülő, adatot nem olvasó probe szerződését ellenőrzi.
A meglévő privacy lifecycle boundary és LockGate/controller tesztek maradnak
az éles alkalmazás védelmének regressziós kapui.

A `bash -n scripts/reflection_v6_privacy_control.sh` exit0. XML/forrás statikus
ellenőrzés és `git diff --check` eredmény lent, a root futtatja a koordinált
Flutter és natív CI kaput. Helyi APK-build, saját commit/push/CI-dispatch nem
indult.

| Hatókör | Állapot | Bizonyíték / korlát |
|---|---|---|
| Publikus opaque task háttér és változatlan appikon/címke | PARTIAL | DONE: API35 native AppTask háttér/label PASS, eredeti fejlécikon képen megőrizve |
| Capture/lifecycle/iOS megőrzése | PARTIAL | source diff + exact-SHA HUMAN 1573 PASS, szintetikus natív D=0; fizikai eszköz nem mért |
| A/B/C két út, billentyűzet, visszatérés, processz nélkül | DONE | 49345689100: 2 JUnit PASS, PID hiánya igazolt, cached A és D=0 |
| Nothing középre tett háttérszem támogatás | BLOCKED | fizikai Nothing nélkül nincs igazolt megoldás; safe fallback marad |
| Fizikai iPhone és régebbi Android | BLOCKED | nincs eszköz; a megőrzött forrás és modellteszt nem eszközbizonyíték |

A statikus Python gate exit0: API guard, opaque task háttér, eredeti appidentitás,
csak debugba kerülő probe, összes debug XML parse. A célzott `git diff --check`
exit0. Ezek nem natív fordítási vagy launcher-render bizonyítékok.

A független review után a probe pixelszámlálója normalizált színkülönbséget
használ, nem exact RGB-t: a launcher fekete/fehér scrimje így nem tünteti el
sem az A/B/C azonosítást, sem a D szintetikus tartalom jelét. Szürke/fekete
nem számít színes bizonyítéknak. A natív teszt minden próbaszínt 1,0×/0,8×/0,6×
fényerővel önellenőriz; háttérforrás csak legalább a kép 1%-át fedő színből
jelölhető, a fejléc ikonja önmagában nem elég. Az ismeretlen rendszerkártya és
a nem látható task továbbra is elkülönítetlen eredmény, nem ikonhiba-állítás.

## Online kapu eredménye

A [49323767627](https://github.com/elizerpist/hajnal/actions/runs/49323767627)
futásban a production debug app lefordult, de a korábbi IME integration test
`Guarded function conflict` hibával elbukott. A privacy androidTest compile
és A/B/C mérés ezért **nem futott le**. Ez nem launcher- vagy ikoneredmény.
Nincs újrapróbált build-loop és nincs HUMAN dispatch. Pontos stack és állapot:
`native-ci-failure.txt`, `ci-verification.json`, pusholt V6 átvételi journal.


## Végső zöld eredmény

A [49345689100](https://github.com/elizerpist/hajnal/actions/runs/49345689100)
exact a7736a6e natív kontrollban az IME és mindkét privacy JUnit zöld.
A korábbi debug próba hiányzó inactive C-takarása és az overview/PID mérési
feltételei javítva; a production LockGate/capture állapotgép változatlan.
A képek közvetlenül átnézve: közvetlenül C live takaró; másik app felől és
processz nélkül A task háttér. B arany háttér=0, D=0, a 37 eye-árnyalatú pixel
a fejléc eredeti appikonja. A billentyűzetes képen a korábbi task A-ja és az
aktuális C egyszerre szerepel, ezt nem nevezzük egyetlen kártya forrásának.
A cached képen nincs középre tett szem. Runtime AppTask háttér ff00c8e8,
label Hajnal; a task fejlécikonját a screenshot is őrzi. Fizikai Nothing
nélkül itt nincs pozitív centered-eye támogatás, safe fallback marad.

A [HUMAN 49348080286](https://github.com/elizerpist/hajnal/actions/runs/49348080286)
SUCCESS; teljes 1573-as suite és normál main.dart v145. A helyi APK aláírása,
csomagja, verziója, full SHA-ja és allowBackup=false manifestje ellenőrizve;
a probe hiányzik a HUMAN-ból. Végső fájlazonosság: `delivery.json`.
