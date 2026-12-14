# Napi reflexió V6 – terv és átvétel

**Átadás: HUMAN v145, letöltve és bájtonként ellenőrizve.**
Build/source SHA: `a7736a6eb43fae3f744fc5526710fdeb5d0584c2`.
APK SHA-256: `7569fa0e279b0a473923849446347953ec6d6aa4b7cc19c3f1106e315793cbe4`.
[Zöld HUMAN futás](https://github.com/elizerpist/hajnal/actions/runs/49348080286)
– 1573 teszt PASS, teljes lint/analyze/codegen/v22 séma kapu, egy aláírt build.
A fizikai Nothing/iPhone elfogadás még az owner próbája; a cached kártya
középre tett szemének támogatását Nothingon nem állítjuk igazoltnak.

Előírás: `bdf7660ccaa5117c866fa5d2296143f6cec9fa5d` commit
`HAJNAL_NAPI_REFLEXIO_V6_JAVITAS_PROMPT.md`, mindhárom pont együtt.
Alap: V5 HUMAN v144, `1383347547d9b94feb62482cfd45f02c10cebfb1`.
Az alap őse a munkának; a V5 dokumentációs lezárását is megtartjuk.
Munkaág: `feat/hajnal-reflexio-v6`, meglévő linked worktree.

## Architektúrakártya

A felhasználó konkrét végrehajtási terve a jóváhagyott terv; nincs új design.
AGENTS, teljes részletes specifikáció (kiemelten §§7,12,15,20,25), Flutter
specifikáció §§2,6,8.3,10–14,16, V5 átvétel áttekintve. Mind a hét kötelező
`docs/references/source-of-truth/` PNG közvetlenül megnyitva: `logo.png`,
`onboarding.png`, `designnkovetelmenyek.png`, `checkin_visszaeses_panik.png`,
`haladas_naptar_stat.png`, `eszkozok_12lepes_naplo.png`,
`sponzor_profil_beallitasok.png`. A megőrzendő V5 képekből közvetlenül
átnézve `evidence/napi-reflexio-v5/focus/mode-3-closing.png` és
`mode-2-open.png`. A legfrissebb telefonkép közvetlenül megnyitva:
`/storage/emulated/0/Pictures/Screenshots/Screenshot_20261214-154106.png`:
a felvételi csík valóban csak a jobb oldali rövid szakaszt használja.

| Állapot / mechanizmus | Egyetlen tulajdonos és írási út | Változás |
|---|---|---|
| IME fázis, forrás, generáció, inset/progress | natív adapter → közös EditorHost/tracker → örökölt snapshot | teljes utazásra normalizált nyitás; natív prepare/start/end tulajdonlás |
| fejléc/cím geometriája | ReflectionPage a közös snapshotból | 1/3 nyitás azonos fázis; 2 és a jó zárás megőrzése |
| dokumentum/fókusz/scroll | meglévő editor és scroll controller | nincs csere, újramount vagy tárolási módosítás |
| felvételi szint és idő | meglévő VoiceCoordinator/VoiceRecordingLevels | nincs új puffer vagy ticker; renderer kapja a rendelkezésre álló szélességet |
| Recents szín / live cover | Android task metadata / meglévő app lock | publikus TaskDescription, védelmek változatlanul; launcher korlát külön mérve |
| perzisztencia | meglévő controller → store/repository | változatlan séma, mentés, backup, unlock |

A ReflectionPage nagy, de itt prezentációt komponál; az IME állapotgép nem
kerül bele. A platformadatot a közös adapter dolgozza fel, a waveform a már
meglévő renderer marad. A nyomkövetés opt-in, korlátos, csak szintetikus
geometria/állapot; nincs jegyzetszöveg.

## Végrehajtás és fájltulajdon

Három többnyire független feladat van, világos fájlhatárokkal; párhuzamos
vizsgálat/implementáció indokolt. A git, CI és az egyetlen Flutter SDK tesztsáv
a gyökér koordinációjában marad. Egyik rész sem készít külön APK-t.

1. Gyökér: közös IME adapter/tracker/EditorHost, ReflectionPage és kapcsolódó
   tesztek, Android MainActivity integráció. Először boundary és RED köztes
   geometria/forrásverseny, majd a minimális közös javítás és trace.
2. Waveform: `voice_recording_waveform.dart`, `voice_memos.dart`, voice
   tesztek/boundary; a root módosítja a ReflectionPage szükséges külső margóját.
   Két szélesség, csend/kifutás/stop és változatlan mikrofonhely ellenőrzése.
3. Privacy: natív task metadata/probe külön helperben és privacy tesztek;
   MainActivity hookját a root illeszti. Egy A/B/C szintetikus kontroll két
   útvonallal; fizikai Nothing hozzáférés hiányát nem minősítjük passnak.
4. Integrált review, célzott és teljes kapuk, egy exact-SHA signed HUMAN v145+.
   Letöltés a Download/fluvi helyre, teljes hash/cert/pkg/verzió/source
   ellenőrzés, pusholt journal. CI-blokknál pontos ok és link, nincs build-loop.

## Elfogadási lista

| ID | Forrás | Kód | Elfogadási feltétel | Igazolás | Állapot |
|---|---|---|---|---|---|
| V6-01 | prompt 1 | IME/Reflection trace | bounded opt-in baseline és javított köztes frame; valódi telefonos ok külön | baseline + 9 widget JSON + 369 natív frame; fizikai Nothing ok továbbra sem mért | DONE |
| V6-02 | prompt 1 | közös IME modell/native/host | teljes 280dp nyitás, 100dp még nem végpont; korai Flutter/native handoff, generáció/end/reversal helyes | unit/widget/boundary + érvényes natív négy nyitás és zárás PASS; egyszeri DPR, generáció/end/reversal | DONE |
| V6-03 | prompt 1 | ReflectionPage | 1 morph, 3 közös header–cím; 2 fix; zárás, rail/artwork/CTA/Quill megmarad | 49/49 helyi PASS + képek + natív 1/3 geometria PASS; fix2 és V5 zárás regresszió zöld | DONE |
| V6-04 | prompt 2 | natív task metadata/probe | külön live/cached útvonal, A/B/C bizonyíték; ikon támogatás vagy őszinte platformkorlát + biztonságos fallback | API35: live C, cached A, process-gone A, B háttér=0; Nothing unverified, safe fallback megőrizve | DONE |
| V6-05 | prompt 2 | app lock/platformok | FLAG_SECURE/Recents tiltás/takaró/unlock ép; nincs privát frame | meglévő lock/privacy regresszió + natív D=0 a 18 route/locked és process-gone mintán; fizikai próba külön | DONE |
| V6-06 | prompt 3 | waveform/reflection row | bal tartalmi margótól stop előtti résig; két szélesség, valós szint, folyamatos csend/kifutás, változatlan gomb | 320/412dp: bal24, szélesség224/316, stop56 jobb16; 3/3 célzott PASS, képek | DONE |
| V6-07 | user/AGENTS | teljes diff | nincs séma/backup/auth változás; közös tulajdonlás és összes regressziós kapu | exact-SHA HUMAN CI SUCCESS: 1573 PASS, analyze/format/codegen/v22 séma zöld; védett fájlok változatlanok | DONE |
| V6-08 | átadás | CI/APK/journal | egy aláírt rátelepíthető HUMAN, exact SHA/hash/link, helyi fájl, pusholt journal | HUMAN v145, exact SHA, helyi fájl/hash/cert/pkg/verzió/manifest ellenőrizve, pusholt journal | DONE |

Fizikai Nothing és iPhone mérés csak valódi eszközbizonyítékkal lehet DONE;
emulátor vagy modellteszt nem helyettesíti. A szoftveres és eszközös hatókör
eredményét külön rögzítjük, a nem mért részeket az átadás előtt megnevezzük.

## RED és tervezési pontosítás

A köztes képkockás RED teszt az 1-es és 3-as módban elbukott: 20dp IME
mellett a 100dp fejléc festett magassága 80dp volt, az arányos 92,857dp
helyett. A közös snapshot eközben helyesen 20/280 progresszt tartalmazott.
Ez elkülöníti a forrásból igazolt korai geometriai telítődést a telefonos
forrássorrend még nem mért kérdésétől. A baseline JSON az `ime/baseline/`
könyvtárban van; nincs felhasználói szöveg.

A független review felhívta a figyelmet az Android prepare utáni, start nélküli
megszakításra. A natív adapter az első valódi preDraw után generációvédetten
feloldja ezt a foglalást; API31+ start nélküli end ugyanígy cancel. Nincs
fix időzítő. Dokumentált callback-sorrend:
https://developer.android.com/reference/androidx/core/view/WindowInsetsAnimationCompat.Callback
A teljes nyitás utáni jó V5 zárási geometria megmarad; részleges nyitás és
visszafordítás az utoljára festett progresszből folytatódik.

iOS első nyitásán a Flutter-metrika önmagában nem ad előre végpontot. Ezért a
meglévő UIKit WILL jel a tényleges ablakkoordinátára konvertált célátfedést
adja ugyanazon csatornán; a festett inset továbbra is kizárólag a Flutteré.
Az Apple UIWindow.convert(_:from:) dokumentáció szerint a nil screen
koordinátát jelent; egyszeri scale/DPR konverzió. Fizikai iOS próba nyitott.

A régi statikus képernyőtesztekhez közös `test/editor/ime_fixture.dart` adja
az ismert fizikai célmagasságot a Flutter minták elé, ahogyan a platform WILL
jel teszi. Célmagasság nélküli első köztes mintából nem találunk ki végpontot.
A fejléc folyamatosan mountolva marad, a clip igazolja eltűnését; a régi
`findsNothing` elvárás a nem kattintható/ki nem festett végpontra módosul,
a szöveg és szerkesztő megőrzését az új geometriai teszt külön ellenőrzi.

## Helyi ellenőrzés, CI előtt

Minden Flutter teszt/elemzés Ubuntu prootban futott; helyi APK-build nem volt.
A széles célzott kör 263 PASS / 13 FAIL eredményt adott: hét régi tesztből
hiányzott az új WILL célérték fixture, hat új geometriai mérés pedig az
eltűnt slivert az alapértelmezett offstage-szűrés miatt nem találta. Ezek
javítása után az érintett teljes kör **49/49 PASS**, exit0 (`recheck.log`).
Az első körben az összes architecture és privacy/lock teszt is átment.
A waveform külön célzott köre **3/3 PASS**, exit0 (`voice-green-geometry.log`).
Nem nevezzük a korábbi teljes célzott futást zöldnek.

Az `ime/mode-{1,2,3}-{first,long,scroll}.json` kilenc szintetikus nyomvonala
köztes geometriát és zárást is mér. Az 1/3 fejléc 100dp insetnél még
35,714% úton jár, nem végállapotban. A `focus/` köztes és végállapotok
közvetlenül átnézve, a V5 megőrzendő állapotokhoz visszahasonlítva.
A waveform két képe geometriai bizonyíték; az Ahem tesztbetű nem termékdesign.

A read-only független review hibáit javítottuk: a natív tap valódi Quill
belépési pontot használ, az első frame-től mintáz, minden első/második nyitás
saját köztes natív mintákat és end-et igényel. Sikertelen teszt is kiírja a
korlátos szintetikus trace-t; nem keletkezik személyes adat. A végső review
nem talált új determinisztikus hibát. Natív SDK-fordítást nem helyettesít.

A következő kapu egy exact-SHA natív IME + privacy kontroll és a teljes
`ci_verify.sh`. HUMAN build csak ezek sikere után indul. CI-blokknál a pontos
hiba és futáslink kerül ide, ismételt build-loop nélkül.

A végső helyi `flutter analyze --no-pub` **No issues found**, exit0
(121,7s, `evidence/napi-reflexio-v6/analyze-final.log`). A statikus shell/XML
ellenőrzések és a diff whitespace kapu zöld. A prompt tartalma byte-pontosan
megegyezik a megadott bdf7660c commit fájljával. A védett adatbázis/séma,
függőség, Android manifest és iOS SceneDelegate diffje üres a V5 HUMAN-hoz.
A teljes formázásellenőrzés 642 fájlon 0 változást talált, exit0
(`format-check.log`).

## Push és online kapuk

Alkalmazáscommit: `0f1245a7c6cb48a599a0beffe4f64837cc051cc9`,
`feat/hajnal-reflexio-v6`, push ellenőrizve. Mindkét indított futás headSha-ja
pontosan ez a commit; nincs második próbálkozás vagy külön rész-APK.

- [Natív IME + privacy kontroll, 49323767627](https://github.com/elizerpist/hajnal/actions/runs/49323767627)
- [Teljes repo-kapu, 49323777242](https://github.com/elizerpist/hajnal/actions/runs/49323777242)

A natív kapu FAIL. A teljes repo-kapu SUCCESS (1572 PASS). HUMAN build nem indult.

### Natív kapu: BLOCKED, mérőteszt-hiba

A [49323767627 / known-audio](https://github.com/elizerpist/hajnal/actions/runs/49323767627/job/151773884833)
2026-12-14 15:45 UTC-kor FAIL eredménnyel lezárult, első próbálkozás.
A production Android debug fordítás és telepítés sikeres (362,2s compile),
de ez nem HUMAN és nem átadási APK. A build eleji Kotlin daemon startup
figyelmeztetések után a fordítás befejeződött; nem ezek blokkoltak.

Pontos első hiba: **`Guarded function conflict`**. A natív live binding
postFrame callbackjében a `sampleFrame` hívja a `tester.element`-et
(`integration_test/reflection_v6_ime_test.dart:67`), miközben a `frames`
`WidgetTester.pump` hívása (`:152`) még guard alatt fut. Ez a mérőteszt
hibája; 45 ilyen scheduler kivétel után az `inset > 0` ellenőrzés is
elbukott (`:183`, actual `0.0`). A trace marker és FAIL megmaradt, **0 használható
geometriai sorral**. Ebből nem szabad a fejléc javulását vagy telefonos okot
igazoltnak tekinteni. `violations=[]` üres mintázás mellett nem PASS.

A privacy JUnit fordítása/mérése az előtte elbukó IME-kapu miatt nem indult;
A/B/C útvonal-, cached ikon- vagy process-gone eredmény nincs. Az AOSP
forrás alapján a rendezett opaque témaszín biztonságos fallback; Nothing
középre tett szem továbbra sincs igazolva. Capture-védelmet nem oldottunk fel.

Bizonyíték: Actions `native-audio-v6` artifact, ID `16773474039`, eredeti
`ime-native/run.log`; a pontos első stack és végső eredmény kivonata:
`evidence/napi-reflexio-v6/native-ci-failure.txt`. Összesítő:
`evidence/napi-reflexio-v6/ci-verification.json`.

A felhasználó „CI-blokknál pontos ok és Actions-link; ne indíts build-loopot”
utasítása alapján nincs ismételt dispatch, újabb build vagy sikertelen
kaput megkerülő HUMAN. A mérőteszt javítását és egy új érvényes natív futást
igényel a folytatás; enélkül ez a csomag nem teljes és V6 APK nincs.

### Teljes repo-kapu: SUCCESS

A [49323777242 / verify](https://github.com/elizerpist/hajnal/actions/runs/49323777242/job/151773936917)
2026-12-14 15:50 UTC-kor SUCCESS, ugyanazon exact app SHA első próbálkozása:
642 fájl formázása 0 változás, `No issues found`, **1572 teszt PASS**,
build_runner sikeres, generált adatbáziskód diff üres, drift v22 dump diff
üres. Kivonat: `evidence/napi-reflexio-v6/full-ci-result.txt`.
A workflow build/publish jobjai a manual verify eseményen szabályosan skipped;
nem készítettek HUMAN APK-t.

Első kör lezárása, a későbbi folytatás előtt: **a csomag BLOCKED, nem teljes**. A waveform helyi és teljes
regressziós kapuja zöld; a fejléc és privacy natív elfogadása a mérőteszt miatt
hiányzik. Nincs V6 HUMAN build-SHA, APK-hash vagy letöltési link, mert HUMAN
buildet nem indítottunk. A vizsgált/pusholt alkalmazás-SHA:
`0f1245a7c6cb48a599a0beffe4f64837cc051cc9`. V5 APK-t nem nevezünk V6-nak.
Ez a lezárás csak dokumentáció/bizonyíték; nem indít új APK-kört.

## Folytatás a felhasználó kifejezett utasítására

A felhasználó az első blokkolt kör után újra kérte: „addig ne állj le még
nincs apk”. Ez felhatalmaz a bizonyított mérőteszt-hiba javítására és a
kapuk új exact-SHA futtatására; a korábbi hiba és eredmény megmarad fent.
Nem ismétlünk változatlan hibás futást. A feladat kis, egymásra épülő
harnessjavítás, inline végrehajtással.

Kompakt szerkezeti kapu: a módosított tulajdonos a szintetikus V6 mérőteszt;
a production IME/privacy állapotgazdák változatlanok. A callback a meglévő
Element/RenderBox adatokból olvas, a WidgetTester async guardját nem némítja.
Célzott regressziós teszt külső zone-ból futó postFrame olvasással. Az online
script a softkeyboard környezeti beállítását és a hiba esetén releváns OS
állapotot rögzíti; a két független natív ellenőrzés eredményét együtt kapuzza.
A nulla IME-inset okát a guard-hiba önmagában nem magyarázza meg; külön
mérjük a fókuszt, a platformüzeneteket és az emulátor IME-állapotát.

A célzott `reflection_frame_probe_test.dart` PASS, exit0. A teszt a callback
külső zone-jából, folyamatban lévő pump közben olvas Element/RenderBox
geometriát; nincs guard-ütközés és a várt 120×40-es középre tett rectet kapja.
A két érintett Dart fájl elemzése `No issues found`, exit0; formázás és
mindkét shell script `bash -n` zöld. A Quill valódi tap fókuszát külön
asserteli a natív teszt, majd a Quill meglévő `requestKeyboard()` API-ját
használja. A `show_ime_with_hard_keyboard=1` dedikált emulátorbeállítás,
nem production módosítás; a korábbi nulla inset okát csak a futás dönti el.
A production `lib/`, `android/`, `ios/` diffje üres az előző zöld teljes
repo-kapu SHA-jához képest. Új végső teljes kapu a HUMAN workflow buildet
megelőző `ci_verify.sh` lépése lesz, a natív siker után, egy builddel.

### Javított natív mérés, c0f7ea42

[49333491828](https://github.com/elizerpist/hajnal/actions/runs/49333491828),
exact SHA `c0f7ea4231006181fe2109c10124c337c634bf19`:
**IME PASS**, minden mód saját első/második nyitási köztes mintákkal és enddel,
üres geometriai violations listával, érvényes frame-trace-szel. A guard-hiba
megszűnt; a valódi Quill-fókusz és softkeyboard-kontroll sikeres. Ez emulátoros
bizonyíték, nem a korábbi Nothing baseline fizikai reprodukciója.

A következő kapu `:app:compileDebugAndroidTestKotlin` fordításán elbukott:
`RecentsPrivacyProbeTest.kt:102/103/106/107` nullable
`ActivityManager.TaskDescription?` receiver. Egyetlen javítás: az effektív
metaadatot `requireNotNull` ellenőrzi, hiánya továbbra is hiba. Nem állítunk
appváltó-eredményt a le nem futott JUnit alapján. Az éles kód változatlan.

### Appváltó-próba állapotbelépésének pontosítása

[49335827052](https://github.com/elizerpist/hajnal/actions/runs/49335827052),
`d35d11983598883e44406d0a7354558c286ae218`: IME ismét PASS,
androidTest Kotlin compile PASS. A legelső pixelszám-assert D-t talált.
A tényleges `direct-normal-0.png` közvetlenül megnyitva: a teljes képernyős
szintetikus Activity, normál navigációs sávval, **még nem appváltókártya**.
A `pressRecentApps()` utáni azonnali screenshot a bemeneti esemény előtt
készült; ebből nem állítható privát Recents-frame. Ezt a képet
`privacy-control-before-overview.png` őrzi. Az éles védelem változatlan.

A kontroll most az elfogadott Recents-bemenet után az aktuális launcher
`overview_panel` elemét várja (feltétel, nem fix késleltetés), és UI XML-t
ment. Sikertelen belépés külön hibakép; a D=0 pixelszabály minden tényleges
Recents-mintára változatlan. Az Android15 AOSP `overview_panel.xml` és a TAPL
forrás alapján ez a dedikált AOSP emulátor overview azonosítója:
https://android.googlesource.com/platform/packages/apps/Launcher3/+/refs/tags/android-15.0.0_r1/quickstep/res/layout/overview_panel.xml
A billentyűzetes eset a valódi IME-csomag láthatóságát is megköveteli.
A process-gone út `am start -W` és külön shell UI-dump segítségével várja
az elindult Activityt/overview-t; a screenshot előtt nem indítjuk újra az
alkalmazás processzét. Nincs production változás vagy capture-engedmény.

### A debug live kontroll és a többablakos overview olvasása

[49338278208](https://github.com/elizerpist/hajnal/actions/runs/49338278208),
`5d502fb5fe6d9f17007ac2a50b12dedfd4b5abea`: IME ismét PASS. A mentett XML-ben
és képen tényleges `com.android.launcher3:id/overview_panel`/Hajnal task van,
de a UiDevice selector nem jelezte; az XML egyszerre taskbar, launcher és
SystemUI ablakgyökereket tartalmaz. A kontroll ezért az általa már mentett
nyilvános UI-hierarchia tényleges látható overview node-ját ellenőrzi,
nem a lekérdezett default launcher csomagnévből következtet a belépésre.

A screenshoton a szintetikus D a Recents élő csempéjén maradt. Ez a debug
kontroll hiányossága: a plain Activity csak pause-nál tett C takarót, miközben
Android overview-ban az ablak már fókuszt vesztett, de az Activity még élhet.
A production app ezzel szemben Flutter inactive-nál már elrejti a tartalmat:
`hajnal_app.dart` → `LockController.inactive()` → `LockGate` Offstage + cover.
A használt Flutter SDK `LifecycleChannel.java` közvetlenül olvasva igazolja:
Resumed + window focus false → inactive. A kontroll ezt a meglévő live cover
viselkedést tükrözi `onWindowFocusChanged(false)` C-takarással; a FLAG_SECURE
pause-védelme és a screenshot-tiltás változatlan. Az éles kódhoz nem nyúltunk.
Az előző kör nem tekinthető adatvédelmi PASS-nak. Az új boundary teszt a debug
kontroll korai C-takarását is megköveteli; a D=0 kapu megmarad.
A frissített privacy boundary suite **2/2 PASS**, exit0; `bash -n` és
whitespace gate zöld. A production `lib/`, main Android, iOS és adatbázis
változatlan az első teljes zöld kapuhoz képest. A debug kontroll módosítása
nem kerül a profile HUMAN variánsba.

### Két útvonal zöld; processz nélküli kontroll pontosítása

[49341408569](https://github.com/elizerpist/hajnal/actions/runs/49341408569),
`d1e5510df90677d0fabb42d36f0e0c14330289ca`: IME PASS, native androidTest
compile PASS, **twoRoutesAndLockedReturn OK (1 test)**. A tényleges képek
közvetlenül átnézve: közvetlenül C live magenta takaró; másik app felől a
cache-elt kártyák A opaque cián háttérrel. Mind a 16 közvetlen mintán, a
másik app felőli és a zárolt képen D=0; zárolt visszatéréskor C szemantika
igazolt, a screenshot secure fekete. Az effektív háttér `ff00c8e8`, label
Hajnal, eredeti appikon. B arany háttér pixelszáma minden képen 0: a header
ikonját nem tekintjük középre tett szemnek. A billentyűzetes képen a korábbi
és új task miatt A és C egyszerre jelen van; a nyers pixelszámok megőrzik ezt,
a prioritásos source labelt nem értelmezzük egyetlen kártya eredményeként.

A kapu a shell process-gone lépésen állt meg: `am kill` után a PID nem tűnt
el, ezért nem készült hamis „processz nélkül” bizonyíték. A dedikált emulátor
(`ro.kernel.qemu=1` kötelező) ellenőrzött, egyetlen numerikus PID-jét és
`/proc/PID/cmdline` csomagnevét vizsgálva, saját debug UID-val zárjuk le a
szintetikus processzt. Ez megtartja a taskot és fájlokat, nem töröl adatot,
nem állít stopped package állapotot. Utána továbbra is üres PID kell a
screenshot előtt. Személyes telefonon a script a qemu guardon megáll.
A production védelem és alkalmazáskód továbbra is változatlan.

### Külső Maven 429, változatlan source egyszeri újrafuttatása

[49344039899](https://github.com/elizerpist/hajnal/actions/runs/49344039899),
`a7736a6eb43fae3f744fc5526710fdeb5d0584c2`: a kör a mérés előtt elbukott,
Maven Central HTTP429 a Kotlin 2.0.21 stdlib/plugin API/BOM POM-letöltésein.
Ez külső dependency transport hiba, nem új alkalmazás- vagy próbaviselkedési
regresszió. Helyi hálózatról a canonical repo.maven.apache.org, repo1.maven.org
és Google Central mirror ugyanarra a stdlib POM-ra mind HTTP200/2322 bájt,
azonos SHA-256: `fcbada4cd2e9f39658293570ef613752331db69fd1dad1cabaa60548403e17da`.
Ez nem bizonyítja a következő Actions runner hálózatát; egyszer új,
változatlan source futás indul a friss elérhetőségi kontroll után. Nincs
verzió-, repository-, aláírási vagy alkalmazáskód-változtatás, nincs automatikus
újraindítási ciklus. A felhasználó folytatási utasítása szerint az APK-ig
visszük a munkát.

## Natív GREEN – a7736a6e

[49345689100](https://github.com/elizerpist/hajnal/actions/runs/49345689100),
exact source `a7736a6eb43fae3f744fc5526710fdeb5d0584c2`: mindkét funkcionális
kapu exit0 (`ime_status=0`, `privacy_status=0`), eredményartifact feltöltve.
369 érvényes IME-frame, üres violations. Első/második nyitás saját natív
köztes magasságainak száma: mód1 2/4, mód3 3/4; mind a négy saját end és
progress1 végponttal, zárások inset0-val. Az emulátor nem fizikai baseline.

Két privacy JUnit külön **OK (1 test)**. A 16 közvetlen frame, a másik app
felőli kép és zárolt visszatérés mind D=0. Az `am kill` után ellenőrzött saját
PID lezárása sikeres, a screenshot előtt PID ténylegesen hiányzik; a külön
utólagos osztályozás `process_was_absent=true`, D=0, A=87599, B=0.
A végső négy route-kép közvetlenül átnézve: közvetlen C takaró, billentyűzetes
C középen korábbi A-kártyával, másik app felől és processz nélkül A cián
kártya. Nincs B statikus szem. A 37 „eye” árnyalatú pixel a task fejlécikonja,
nem középre tett szem; a screenshoton is ez látszik. Az effektív AppTask
háttér `ff00c8e8`, label Hajnal; a megőrzött eredeti fejlécikon vizuálisan is
látszik. Az instrumentation utáni dumpsys már csak Settings taskot tartalmaz;
a runtime háttér/label bizonyítéka a tesztben kiolvasott AppTask és assert,
nem ez az utólagos dump.

Ezen az API35 AOSP launcheren a cache-elt kártya színt támogat, B szem nincs
igazolva. A production helper a meglévő Hajnal-témaszínt adja, a szem a live
takarón marad. Fizikai Nothing/iPhone nélkül nincs telefonos ikon- vagy
frame-garancia; ezt az APK átadásánál is kimondjuk. A szoftveres átvételi
lista elérhető ellenőrzései zöldek, a fizikai elfogadás az owner APK utáni
próbája. A következő kapu a HUMAN workflow teljes exact-SHA ellenőrzése.


## HUMAN v145 átadás és tényleges fájlellenőrzés

[49348080286](https://github.com/elizerpist/hajnal/actions/runs/49348080286),
source `a7736a6eb43fae3f744fc5526710fdeb5d0584c2`, **attempt1 SUCCESS**.
A teljes `ci_verify.sh` a build előtt befejeződött: 643 fájl 0 formázási
eltéréssel, No issues found, **1573/1573 PASS**, codegen és drift v22 diff
üres. A jóváhagyott workflow egyetlen normál `--target lib/main.dart`
profile HUMAN APK-t épített/aláírt, versionCode 145. A kiadási vezérlőág
fast-forwarddal jutott az exact SHA-ra; force push és második HUMAN nem volt.

Ténylegesen letöltött fájl:
`/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_a7736a6eb43f.apk`
(**429365432 bájt**). A teljes helyi bájtsor SHA-256:
`7569fa0e279b0a473923849446347953ec6d6aa4b7cc19c3f1106e315793cbe4`.
Egyezik a candidate/artifact JSON-nal és a GitHub release-asset digesttel.
A fájl nem a natív debug/harness APK.

Ubuntu proot `aapt` és `apksigner verify --verbose --print-certs` exit0:
csomag `hu.elizerpist.hajnal`, versionCode **145 > V5 144**, ARM64 támogatás;
ugyanaz a Hajnal aláíró, certificate SHA-256
`1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383`.
A tényleges manifest BUILD_COMMIT értéke a teljes a7736a6e source SHA,
allowBackup=false, a debug RecentsPrivacyProbeActivity nincs benne.
A foglalás, exact draft, run/attempt, candidate/artifact hash, aláíró és
build előtti teljes verify sorrend külön összevetve; minden assert PASS.
Metaadatok és nyers aapt/apksigner bizonyíték: `human-metadata/`.
Összesítők: `delivery.json`, `ci-verification.json`, `human-ci-result.txt`.

Az elérhető szoftveres átvételi feltételek DONE. Fizikai Nothing/iOS próba és
a Nothing cached középső szemének pozitív támogatása nincs mérve; az AOSP
kontroll szín-fallbackjét nem általánosítjuk telefonos bizonyítékká. A valódi
app capture-védelme, feloldása, mentése, backupja és adatbázissémája megmaradt.
Az APK-t az agent nem telepítette és személyes alkalmazásadatot nem törölt.
Ez a lezáró commit kizárólag journal/bizonyíték; nem indít új APK-kört.
