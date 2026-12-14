# V5-07 — natív appváltó-védelem

Forrás: `docs/implementation/HAJNAL_NAPI_REFLEXIO_V5_JAVITAS_PROMPT.md` §7;
`docs/implementation/NAPI_REFLEXIO_V5_ATVETEL.md`, P stream.

## Architektúrakapu és vizsgálat

A meglévő Android-témák tulajdonolják az OS által használható statikus
ablakhátteret; a `MainActivity` tulajdonolja a capture/lifecycle védelmet.
Flutterben a meglévő `LockController` → `LockGate` adja az élő takarást,
iOS-en a `SceneDelegate` teszi fel az ablakonkénti takarót és a
`lock_guard/reveal` csak aktív scene-en távolítja el. Nincs új állapot,
write path, adatkezelés, authentikáció vagy lifecycle-mechanizmus.

A két eddigi LaunchTheme `launch_background` drawable-t használ, a két
NormalTheme viszont `?android:colorBackground` színt. A `drawable-v21`
override is rendszer-színt adott. Ez forrásszinten igazolt hiány, de az eredeti
Nothing launcher üres kártyájának konkrét oka fizikai mérés nélkül nyitott.

Egyetlen natív `launch_background` drawable a launch/normal nappali és
éjszakai fallback; középen 48 dp áthúzott szem. A statikus natív
színerőforrások a `StyleDefinitions.defaults()` background/accent tokenjeihez
kötött platformértékek; ezt a boundary-teszt ellenőrzi. Az élő takaró továbbra
is az aktuális, felhasználó által választott témát követi. A statikus OS
fallback személyes adat nélkül, az alap Hajnal-arculatot használja, akár a
Dart engine elindulása nélkül is. Android 31+ külön splash-konfigurációt kap,
a régi fehér/szürke rendszerhátteret nem hagyjuk meg.

Közvetlenül átnézett források: MainActivity, mindkét styles.xml és launch
background, AndroidManifest, SceneDelegate, AppDelegate, LockGate,
LockController, lock_guard; V4 átadás és privacy/widgettesztek.
Referencia: `docs/references/source-of-truth/designnkovetelmenyek.png`
közvetlenül megnyitva; a V5 nem kér új alkalmazásképernyőt vagy HTML-t.

## Elfogadás

| ID | Forrás | Kód | Feltétel | Igazolás | Állapot |
|---|---|---|---|---|---|
| P-01 | V5 §7 | Android themes/drawables | Egy opaque Hajnal-háttér, középen áthúzott szem; launch/normal/night/API31 ugyanazt használja | source boundary és API35 resource-build GREEN; OEM render nem mért | DONE |
| P-02 | V5 §7 | MainActivity/manifest | Recents screenshot tiltott API33+, FLAG_SECURE pause előtt, reveal csak resumed; nincs Recents kizárás | lifecycle boundary GREEN | DONE |
| P-03 | V5 §7 | SceneDelegate/AppDelegate/LockGate | meglévő live és iOS takaró, feloldási sorrend változatlan | boundary + existing widget/controller 20/20 GREEN | DONE |
| P-04 | V5 §7 | OS/device | közvetlen és cache-elt kártya, régi processz, billentyűzet, visszalépés/feloldás; Android33+, régebbi és iOS | nincs csatlakozott Android / elérhető iOS cél | BLOCKED |

## Platformforrások és korlátok

Az [Android Activity API](https://developer.android.com/reference/android/app/Activity#setRecentsScreenshotEnabled(boolean))
2026-12-14-én közvetlenül ellenőrizve: a `false` tiltja a Recentshez készített
Activity-screenshotot; a rendszer a nem futó ablak helyén a téma
ablakhátterét használhatja. Ez lehetőség, nem OEM-garancia. A FLAG_SECURE-t
nem helyettesíti, mert más screenshot-környezeteket nem tilt.
Az [Android splash dokumentáció](https://developer.android.com/develop/ui/views/launch/splash-screen)
szerint Android 12+ a rendszer saját splash-ablakot használ; explicit opaque
háttérszín és statikus vektor biztosítja a biztonságos indítási arculatot.

A Nothing launcher szemikon-támogatása nem igazolt. Ha az OEM kizárólag
színhelyettesítőt rajzol, az adatvédelmi fallback marad, az ikon elfogadása
külön nyitott. Forrás- vagy emulátortesztből nem következtetünk az eredeti
telefon egyetlen képkockájára sem.

Az [AOSP AbsAppSnapshotController](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/services/core/java/com/android/server/wm/AbsAppSnapshotController.java)
`drawAppThemeSnapshot` ága a TaskDescription háttérszínét tölti ki, nem a
szemvektort rajzolja. Az [AOSP Activity](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/core/java/android/app/Activity.java)
`onApplyThemeResource` az `android:colorBackground` attribútumból állítja ezt.
Ezért a `windowBackground` mellett minden témában a `colorBackground` is a
közös biztonságos színt kapja. Az ikon a drawable-t tisztelő OS-utakhoz adott
jelölt; a színalapú AOSP helyettesítőn nem ígérjük a megjelenését. Ez a
konkrét Nothing-viselkedés mérését nem helyettesíti.

## Fizikai ellenőrzési mátrix

Minden sorban csak szintetikus jegyzet/hang használható. Feljegyzés: OS/API,
launcher, képernyőfelvétel vagy frame-ek; személyes tartalom egyetlen frame-ben
sem jelenhet meg. A közvetlen és a cache-elt út külön eredmény.

| Eset | Android 33+ | régebbi támogatott Android | iOS |
|---|---|---|---|
| Hajnal → appváltó | nincs mérés | nincs mérés | nincs mérés |
| Hajnal → Home/másik app → appváltó → Hajnalhoz gördítés | nincs mérés | nincs mérés | nincs mérés |
| Másik app alól korábbi cache-elt Hajnal-kártya | nincs mérés | nincs mérés | nincs mérés |
| Háttérben megszűnt processz, újraindítás | nincs mérés | nincs mérés | nincs mérés |
| Nyitott billentyűs próbajegyzet, visszalépés és feloldás | nincs mérés | nincs mérés | nincs mérés |
| Hideg indítás és jogosultságkérés (day/night) | nincs mérés | nincs mérés | nincs mérés |

## Futtatott ellenőrzés

Az SDK tesztsávra várás közben az alábbi közvetlen XML-szerződés futott
**a natív production módosítás előtt**, exit **1**, a várt hiányon:
`AssertionError: ('values', 'LaunchTheme', 'safe background missing')`.
Ez natív forrás RED, nem Flutter-futtatás és nem telefonos reprodukció.

```sh
python3 - <<'PYTHON'
from pathlib import Path
import xml.etree.ElementTree as ET
for directory in ('values', 'values-night'):
    for style in ET.parse(Path('android/app/src/main/res') / directory / 'styles.xml').getroot().findall('style'):
        attrs = {item.attrib['name']: item.text for item in style.findall('item')}
        assert attrs.get('android:colorBackground') == '@color/privacy_background', (directory, style.attrib['name'], 'safe background missing')
        assert attrs.get('android:windowBackground') == '@drawable/launch_background', (directory, style.attrib['name'], 'safe drawable missing')
PYTHON
```

A módosítás utáni kibővített ElementTree ellenőrzés exit **0**: mind a hat
(4 launch + 2 normal) témadeklaráció közös window/colorBackground-ot használ;
a két API31 splash az explicit biztonságos színt/ikont; pontosan egy
`launch_background.xml`, opaque háttér és középre tett 48 dp szem;
az összes Android resource XML szintaktikailag olvasható.
`git diff --check -- android test/app_lock/privacy_lifecycle_boundary_test.dart`
exit **0**. Helyi APK-build nem indult.

Engedélyezett Flutter tesztsáv parancsa:

```sh
proot-distro login ubuntu -- bash -lc 'cd /data/data/com.termux/files/home/ubuntu/flutteruser/flutterapps/hajnal/.worktrees/idovonal-nezetek && /home/flutteruser/flutter/bin/dart format test/app_lock/privacy_lifecycle_boundary_test.dart && /home/flutteruser/flutter/bin/flutter test --no-pub test/app_lock/privacy_lifecycle_boundary_test.dart test/app_lock/lock_widget_test.dart test/app_lock/lock_controller_test.dart'
```

2026-12-14: az `adb devices` listája üres; nincs csatlakozott Android cél. iOS készülék/szimulátor nem elérhető ebben a Termux környezetben.

A fenti parancs exit **0**, **20/20 teszt zöld** (3 natív boundary + meglévő
LockGate/widget/LockController próbák). A Dart formázás elkészült. Meglévő
környezeti üzenetek: proot `/proc/self/fd` sanitizing, Flutter root user,
`Svg loader` sodipodi elem figyelmeztetés; teszthiba nem volt.
A közös Flutter tesztsáv a futás vége után felszabadítva.

A P-01 implementáció forrásszinten kész; natív resource-link és készülékes
render/képkocka-bizonyíték még nincs, ezért **PARTIAL**. P-04 **BLOCKED** az
elérhető készülékek hiánya miatt; ez nem állítás az adatvédelmi hibáról és
nem bizonyított Nothing-ikonjavítás. A gyökér végzi a teljes boundary/CI és
APK-átadási kaput. MainActivity, manifest, SceneDelegate, AppDelegate,
LockGate, lock_guard és minden auth/backup/schema/map forrás változatlan.
Nem indult helyi APK-build, commit, push vagy CI-dispatch.

Végső natív build-ellenőrzés BLOCKED: Actions [49267843252](https://github.com/elizerpist/hajnal/actions/runs/49267843252), Kotlin 2.0.21 Maven HTTP429 miatt assembleDebug exit1. Nem jutott el resource-buildhez vagy OS-méréshez; P-01 PARTIAL, P-04 BLOCKED marad. Teljes helyi boundary 83/83 PASS; nincs új HUMAN build vagy retry.


A folytatásban a 49294535230 API35 natív build és teszt zöld, az összes
Android resource fordult. P-01 DONE a natív erőforrás/szerződés hatókörére.
P-04 fizikai/OEM mátrix továbbra is BLOCKED/elérhetetlen; a cache-elt szemikon
megjelenését nem következtetjük ki a buildből. Capture-védelem érintetlen.
