# HUMAN 148 – követelmények, terv és átadás

Forrás: `2711c0023730e8e6b504382bbd2ed2d9019048b3`,
`docs/implementation/HAJNAL_HUMAN147_FINOMITAS_IMPLEMENTACIOS_PROMPT.md`.
Aktív ág: `feat/hajnal-tulelocsomag-v2`, megőrzött alap:
`e216d5b72cbb215e448e24f4b91c2c9ad0f26e5e` (HUMAN147 forrás: `255e60b85d7f0f426422af2e26e3db739afc5fea`).
Kezdés: 2026-12-17 08:00:39 UTC; cél: kiadás és letöltés 10:30:39-ig.

## Elfogadott terv és architektúrakártya

A felhasználó által végrehajtásra rögzített prompt az elfogadott terv.
AGENTS, Ponytail, structuring-apps és checklist átnézve. Referenciák:
Flutter-spec §§4,6–10,12–14,19–21; részletes specifikáció teljesen újraolvasva;
a hét `docs/references/source-of-truth/` PNG közvetlenül megnyitva.
C referencia: `c3bcee875b2012f9e8c570fa222aaea95494583a`,
`docs/prototypes/HAJNAL_IDOVONAL_A_B_C_MINTA.png`, közvetlenül megnyitva.
HTML: `html-prototypes/app-shell/index.html` meglévő practice/survival részei.
A két új SVG ugyanazon dokumentációs commitból csak assetként kerül át;
nincs dokumentációs ágra váltás, reset, séma vagy backup-módosítás.

| Állapot | Egyetlen tulajdonos / írási út | Újrahasználat |
|---|---|---|
| történeti tartalom és időszaknév | HistoryController → meglévő repository, exact ID | közös HistoryEventTile, HistoryVisual, meglévő popup és rename út |
| gyakorlat és aktív állapot | PracticeController → PracticeRepository tranzakció | meglévő kezelő/választó, editor és semleges Hajnal popup |
| V2 állomás és navigáció | SurvivalController + egyetlen V2 állomástérkép | meglévő mentés/skip/CAS/daily owner; a legacy légzőkör közös magja |
| szponzorhívás | PanicController → meglévő rendszer-tárcsázó művelet | meglévő kontaktkiválasztás, nincs új modell/engedély |
| lock és privacy | LockController; natív secure/snapshot tulajdonos megmarad | vizuális szem külön a fókuszvesztéstől, azonnali valódi háttérvédelem |

UI csak megjelenít és szándékot ad át. A repository-k maradnak az egyetlen
adatírók; mentett snapshot/ID/hang és napi korlát megőrzendő. Új ismétlődő
animációs vagy navigációs motor másolata nem készül.

## Egy csomag, független tulajdonhatárok

A három alrendszer külön fájlokat birtokol, ezért a felhasználói AGENTS
engedélyével párhuzamos végrehajtás indokolt. Közös SDK, ellenőrzés és commit root.

1. History: T1–T4; history presentation, HistoryVisual és kapcsolódó tesztek.
2. Practice: G1–G3; practice feature, dashboard practice blokk és tesztek.
3. Panic: P1–P5; survival/panic feature, artwork/paletta és tesztek. A saját
   breath engine kiemelése a legacy publikus viselkedésének megtartásával.
4. Root: A1 lifecycle/lock; közös integráció, egy célzott teszt/elemzés/képi kör,
   szükség esetén egy kötegelt korrekció, diff-review, commit/push, egy HUMAN
   workflow exact SHA-ra, aláírás/hash/link/telefonos letöltés és zárónapló.

Nincs új harness, pixelvadászat, ismételt teljes CI vagy külön iOS-build.
A tesztek és boundary-szerződések a meglévő projektbeli tesztek bővítései.
A teljes regressziót egyszer az engedélyezett kiadási workflow futtatja.

## Elfogadási mátrix

| ID | Forrás | Kódhely | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|---|
| T1 | prompt T1 / C | history_event_tile, HistoryVisual | nagyobb korong/glif, elválasztó, két sor, közös felső menü, normál magasság és a11y | widget + kompakt kép | DONE |
| T2 | prompt T2 | közös kártya/naptár | dátum jobb alul külön jobb sávban, menü nélkül is, rács/dátum változatlan | widget + naptárkép | DONE |
| T3 | prompt T3 | history_page/stat token | levél és külön menü, külön tap, nagyobb belső ikonok, pontos cím/valós szám, filter/scroll megmarad | widget + kép | DONE |
| T4 | prompt T4 | period menu/controller | valódi lezárt exactID átnevezés újranyitva; fixture nem ír adatba; jogosultságok megmaradnak | widget/repository | DONE |
| G1 | prompt G1 | PracticeManager/controller/repo | aktív is a listában, előnézet/tap nem módosít; Play/Pause, közös menü; választó tap aktiválás nélkül | widget/controller/repo | DONE |
| G2 | prompt G2 | PracticeEditor/rules/repo | mindig látható kötelező trimelt cím; rename is validált; legacy fallback/snapshot megmarad | widget/repo | DONE |
| G3 | prompt G3 | Dashboard practice | cím + teljes magyar idézőjeles normál dőlt szöveg; biztonságos hossz, artwork/help megmarad | widget | DONE |
| A1 | prompt A1 | HajnalApp/LockController/LockGate | fókuszvesztés és háttér külön, szem nem villan inactivenál, lock és natív redakció nem gyengül | meglévő lifecycle/lock kontroll; Nothing fizikai korlát | DONE |
| P1 | prompt P1 | SurvivalController/session/V2 page | hat szemantikus állomás, explicit értékelési ág, közös térkép, régi indexek olvasása és írás megőrzése | controller/repo/widget | DONE |
| P2 | prompt P2 | közös légzőkör | legacy motor újrahasználva, pause/reduce-motion, csak az állomáson fut | widget | DONE |
| P3 | prompt P3 | V2/PanicController | meglévő név+szám és user tárcsázó; nincs üres gomb, exit/back/help külön | widget/controller | DONE |
| P4 | prompt P4 | közös V2 navigáció | gomb/swipe/back egy út, slide; értékelés explicit, kitöltött írás nem publikál/töröl swipe-ra, editor/rail/scrub megmarad | widget/controller | DONE |
| P5 | prompt P5 | két SVG/artwork mapper | eredeti assetek, palettaszerepek, safe-area folytonos, input nélkül, írás saját kép | parse/render + másik paletta + reprezentatív kép | DONE |
| ARC | AGENTS | meglévő boundary suite | irány, állapottulajdon, közös mechanizmus és token ellenőrzött | teljes architecture suite + review | DONE |
| R1 | kiadás / user | meglévő HUMAN workflow | egy normál aláírt exact-SHA APK, verzió >147, teljes CI, nyilvános link és telefonos hash | CI + apksigner/aapt + teljes letöltés | DONE |

Az előző kör T6 kézi titkosított export/import hiánya változatlanul ismert,
e javítási csomagon kívüli korlát. Nothing OS fizikai screenshot/Recents
elfogadást nem állítunk szimulált kontrollból.

## Megvalósítás és közös review

08:00–08:22 UTC: követelményleltár, közvetlen referenciaolvasás és párhuzamos,
egy munkafán integrált implementáció. Nincsenek összeadva az átfedő időszakok.
A közös diff-review az első helyi ellenőrzéssel részben átfedett.

Az idővonal és a naptár ugyanazt a kompakt kártyát használja: 40-es korong,
23-as glif, vékony elválasztó, külön jobb oldali menü/dátum; a normál minimum
64 marad. A levéljelvény és az időszakmenü külön érintési cél. A meglévő,
valódi időszaknév mentéshez nem kellett új repository vagy séma; a szintetikus
365 napos időszak továbbra sem írható valódi rekordként.

A gyakorlatok állapota a meglévő tranzakciós tulajdonosnál marad. A lista
létrehozási sorrendet használ, így aktiválás/átnevezés nem ugráltatja.
Az editor és az átnevezés kötelező címet validál; a legacy/import rekordok
olvashatósága és a történeti snapshotok nem változnak. A közös névdialogus a
korábbi HistoryRenameDialogból semleges HajnalRenameDialogba került, a
történeti wrapper és az üres időszaknév visszaállítása kompatibilis marad.
A főmenü teljes idézett szövege a meglévő, korlátos görgetőterületen marad.

V2 tárolt ID-k: `0=megállás,1=apró lépés,2=írás,3=értékelés`; ezek megmaradnak.
Az új lélegzés ID4, kapcsolódás ID5; a központi sorrend `0,4,1,2,3,5`.
Az értékelési előrelépés explicit választás; kitöltött írás swipe-ja külön
Mentés/Kihagyás szándékot kér, önmagában nem publikál vagy töröl.
Az editor/rail/hang-scrub saját gesztusát megtartja; írás közben a 48 magas
fejlécsáv fogadja az állomások közti swipe-ot. Gyors visszatéréskor csak az
aktuális pane él, így a horizontális belépő átmenet nem dupláz editor GlobalKey-t.
A legacy légzés egyetlen közös SurvivalBreathingCircle tulajdonosba került.
A két új SVG blobja a rögzített commitban és a munkafán azonos:
`53324bb32692ff79504f8fdffc42c47b14dfd30b`,
`89c09edb9b81eec4f89020816b615232ea10ae4a`.

Adatvédelem: az `obscured` marad a fókuszvesztési/navigációs jelző;
a vizuális szem és takarás a külön `backgrounded` állapothoz kötődik.
`hidden`, `paused`, `detached` azonnal háttérvédelem és lock-reset;
az `inactive` önmagában nem resetel és nem rajzol szemet. A PIN/biometrikus
szabályok és a natív secure/snapshot rétegek időzítése változatlan.
A meglévő teljes appos kontroll az `inactive→resumed`, illetve az
`inactive→hidden→paused→inactive→resumed` útvonalakat külön ellenőrzi.
Ez nem bizonyítja, hogy a Nothing OS hardveres screenshotja melyik eseménysort küldi.

Méretellenőrzés: HistoryPage576, SurvivalV2Page745, SurvivalController631 sor
az első integrációnál. Ezek egy-egy meglévő renderer/session-tulajdonos köré
szerveződnek; új tartós vagy több lépéses I/O-folyamat nem került UI-fájlba.
Nincs új schema, backup-, natív platform-, build- vagy aláírási kapumódosítás.
Az integrációs gyakorlat-fixture csak a bővült port szerződését követi.

## Közös célzott ellenőrzés és korrekció

Első statikus elemzés: 227,3 s, 14 jelzés: két tesztfájl hiányzó
SurvivalV2Station importja, a régi integrációs fixture két hiányzó portmetódusa,
egy formai lint. Első célzott kör: **469 PASS / 9 FAIL**, a tesztesetek futási
ideje 12:12; a Flutter előkészítésével együtt 08:26–08:43 UTC.

A javító köteg okai és változásai:

- Valódi layout-hiba: a szűk, 1,8-as betűméretű naptárkártyában a korlátlan
  dátumsáv túl nagy természetes szélességet kért. A közös kártya a tényleges
  rendelkezésre álló szélességhez korlátozza a sávot; a 48-as menücél és a
  sarok-/ütközésmentességi állítások megmaradnak. Nincs 1 px-es offsethangolás.
- Import és fixture: a hiányzó típusimportok, a meglévő kontakt-eredmény port
  pontos importregisztrációja, valamint a kizárólag olvasó natív vizuális
  fixture két explicit UnsupportedError metódusa bekerült.
- Tesztbeli érintés: hosszú kártya középpontja helyett a valóban látható
  görgetőterületi részre tapint; a kezelő tényleges megnyílása továbbra is kötelező.
- Tesztbeli frame: whitespace után a helyes cím megadásának új frame-je
  megvárandó a Mentés tap előtt; a pontos cím-/tartalom-/állapotállítás marad.
- Választóteszt: az aktív előnézet és az aktív listasor immár szándékosan
  azonos címet mutat. A teszt a stabil ID-jű listasort választja, és továbbra
  is ellenőrzi, hogy aktiválás nélkül a megfelelő korábbi piszkozat tér vissza.

08:44 UTC-től a köteg célzott visszaellenőrzése fut. A javított teljes statikus
elemzés hibamentes (221,6 s). A teljes alkalmazásregressziót az exact-SHA HUMAN
workflow futtatja majd; külön teljes CI, új harness vagy natív audit nem indult.

A visszaellenőrzés 132 PASS mellett egy megmaradó extrém viewport-hibát jelzett.
A látható téglalapra célzott tap önmagában nem volt elég: a nagy betűméretnél
megnövő összefoglalókártya a régi, fix 54-es tartalmi indulás fölé festett.
A meglévő DashboardLayout ezért az átfedésből számolja a görgető viewport
kezdetét. Normál 118-as kártyán ugyanaz az 54-es indulás marad, nagy kártyán a
tartalom a fedő kártya alá kerül; nem térünk vissza a szöveg csonkolásához.
A meglévő tiszta geometriai és widgetteszt fedi a biztonságos, ténylegesen
látható érintési területet. Ez a második diagnózis az első, pusztán tesztbeli
tap-eltérésre vonatkozó feltételezést pontosítja.

Az új kontaktteszt nem zárult le, ezért a kizárólag hozzá tartozó helyi
flutter_tester worker SIGTERM-et kapott; ez nem PASS. A kontakt és az utána
következő légzéses eset így befejezetlen maradt. A kontaktteszt a már meglévő
drainWritingOperation segédet és 45 másodperces saját időkorlátot kapott,
nem új harness-t vagy elnyelt hibát. A konkrét fókuszellenőrzés e két esettel
és a dashboard/practice/határtesztekkel 08:59 UTC-től fut. Az egymást átfedő
helyi tesztszámok nem összeadandók.

## Kiadásra kész forrás ellenőrzése

09:06 UTC-re a célzott lezárás **43/43 PASS**; a korábban beragadt kontakteset
és a légzés pause/reduced/dispose esete is befejeződött. A test cleanup a
projekt meglévő, valódi aszinkron Future/subscription drain segédjét használja;
egyik funkcionális állítás sem lett kihagyva vagy gyengítve.
A végső teljes statikus elemzés hibamentes (139,9 s).
A teljes forrásregresszió a kiadási workflow kötelező, build előtti kapuja.
Ezért a R1 átadási sor még NOT DONE, a megvalósítási sorok DONE állapotúak.

Az utolsó szűk visszaellenőrzés a tervezettnél egy további diagnosztikai lépés:
a valódi, megnőtt kártya mögötti viewport-hibát és a befejezetlen tesztlezárást
nem hagytuk pirosan. Nem indult ismételt teljes CI, mérőeszköz vagy pixelaudit.

Végleges képi bizonyíték, közvetlenül átnézve:

- [Kompakt idővonal](../../evidence/human148/history/C-december.png)
- [Naptár, külön jobb alsó dátumsáv](../../evidence/human148/history/calendar-december.png)
- [Keskeny, nagyított statisztika](../../evidence/human148/history/C-many-months-narrow-expanded.png)
- [Lélegezz, élő UI és szerepalapú SVG](../../evidence/human148/survival/breathe.png)
- [Kapcsolódás, külön kilépés/vissza/segítség](../../evidence/human148/survival/connect.png)

Ellenőrzési naplók: `evidence/human148/checks/`. A szöveges logok sorvégi
whitespace-e normalizált; a nyers példányok a helyi `.cache/hajnal-human148`
könyvtárban maradnak. A végleges célzott tesztparancs:

```text
flutter test --no-pub --reporter expanded --concurrency=2 test/dashboard test/practice/practice_widget_test.dart test/panic/survival_v2_page_test.dart test/architecture/boundary_test.dart test/architecture/card_layout_boundary_test.dart
```

A megelőző közös kör az összes érintett history/practice/panic/app_lock/app/
artwork/reflection területet és a teljes architektúracsomagot fedte. A csak
importjavítást igénylő V2 vizuális esetek és a választótesztek a visszaellenőrzésben
átmentek. A kiadási séma marad v25; a natív védelem és a kiadási scriptek,
workflow-k, függőségek nem változtak. Fizikai Nothing screenshot/Recents,
rátelepítés és külön iOS-build nincs igazolva; a prompt szerinti telefonos
végső elfogadást nem helyettesítjük widgeteredménnyel.


## Lezárt kiadás és telefonos átadás

Lezárás: 2026-12-17 09:33:51 UTC; a kezdéstől eddig 93.2 perc.
A teljes kért HUMAN148-csomag és az R1 kiadás DONE. A meglévő feature ág munkája
megmaradt; a dokumentációs referenciaágra nem váltottunk.

- **Build forrás-SHA:** `c12e8eeb3e778f53965aaabb2b8465d69524f799`.
- **HUMAN:** 1.0.0 (**versionCode 148**), normál
  `lib/main.dart`, csomag `hu.elizerpist.hajnal`. A repó engedélyezett HUMAN
  profilbuildje; nincs teszt-/natív harness entrypoint az APK-ban.
- **[Közvetlen APK-letöltés](https://github.com/elizerpist/hajnal/releases/download/hajnal-s0-c12e8eeb3e77/hajnal_S0_HUMAN_c12e8eeb3e77.apk)**, 430,554,418 bájt.
- **APK SHA-256:** `961ffd52a2baaaeb15218964561da73524248d8fcf747e0ec2d830c62295ddcb`.
- **[Actions, egyetlen futás, attempt 1](https://github.com/elizerpist/hajnal/actions/runs/50017414758)**, job `154181980209`:
  SUCCESS. Kötelező teljes CI 09:11:46–09:22:57 UTC, **1744 sikeres Flutter-teszt**,
  statikus elemzés 0 jelzés, formátum és release-/export-/harness-kontrollok zöldek;
  generált adatbáziskód és v25 sémadump eltérés nélkül. Nem volt újrafuttatás.
- Aláírt APK-fordítás: 09:22:57–09:24:55 UTC; identitás/aláírás/hash kapu
  09:24:56-ig, feltöltés 09:25:19-ig; teljes job vége 09:25:23 UTC.
- **Telefonon:** `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_c12e8eeb3e77.apk`. A teljes letöltés után a helyben számolt
  SHA-256 a CI-metaadattal és a GitHub asset digestjével egyezik. A letöltés
  214925312 bájtnál hálózati hibával megszakadt; HTTP206 `Range` folytatással
  ugyanaz a fájl fejeződött be, új build és új asset nélkül.
- A telefonra letöltött fájlon a helyi `apksigner` v2 aláírás-ellenőrzése PASS;
  aláíró SHA-256 `1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383`, a korábbi HUMAN aláíróval azonos.
  `aapt`: package/verzió, teljes beágyazott forrás-SHA, ARM64 támogatás,
  `allowBackup=false`; privacy probe nincs. A nagyobb verziókód és azonos
  aláíró alapján rátelepíthető csomag, fizikai telepítést nem állítunk.
- Nyilvános link bejelentkezés nélkül ellenőrizve: HTTP206,
  `Content-Range: bytes 0-1023/430554418`; az első 1024 bájt azonos a telefonon
  lévő fájléval, ZIP/APK fejléc helyes; a nyilvános `.sha256` sidecar is egyezik.
  A telefonra letöltött teljes fájl hashét külön ellenőriztük; a publikus URL-en
  tartományos linkellenőrzés történt, nem egy második teljes letöltés.

Géppel olvasható [átadási bizonyíték](../../evidence/human148/checks/phone-artifact-verification.json).
Az aláírás és build-metaadat a kiadás assetjei között is elérhető.
A naplólezárás csak dokumentáció/bizonyíték; nem változtatja az APK forrását,
és nem indít új HUMAN buildet.

**Korlátok:** Nothing OS fizikai screenshot és mindkét Recents-útvonal,
fizikai rátelepítés és külön iOS-build nem volt ellenőrizve. A prompt ezt
telefonos tulajdonosi elfogadásként hagyja meg; a widgetkontroll nem hardveres
mérés. A korábbi T6 kézi titkosított export/import hiánya továbbra is a csomagon
kívüli ismert korlát, nem új regresszió és nem javítottnak jelentett funkció.
