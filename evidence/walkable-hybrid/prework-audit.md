# Ösvény hibrid 36/37 – megvalósítás előtti, csak olvasó audit

Dátum: 2026-12-12. Auditált appalap: `b4a103e3b7dfd30413f4c417ad0b758736d2bf0c` (HUMAN v137). Munkafa: `.worktrees/idovonal-nezetek`, aktuális feature ág: `feat/hajnal-osveny-hibrid-36-37`. Ez a dokumentum forrásfeltárás; nem implementációs teszteredmény, nem készülékes elfogadás. Az audit nem módosított alkalmazást, nem futtatott tesztcsomagot, nem indított buildet, nem commitolt.

## Elolvasott források és közvetlen képi ellenőrzés

- `AGENTS.md` teljes 355 sora.
- `docs/implementation/merfoldkovek/TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md` teljes 787 sora, a hosszú eszközkimenetek csonkolt részei külön újraolvasva.
- `docs/HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO.md` teljes 1104 sora; közvetlenül érintett §2, §9 és §25. A napi check-in, felhő és reset régi szabályait az új Flutter-spec felülírja.
- `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md`: különösen §1–2 (elsőbbség, Android/iOS és offline), §14 (rétegek/tulajdon), §21 (közös témaszerepek, helyi fontok, rendszerbetűméret).
- A teljes `docs/implementation/HAJNAL_OSVENY_HIBRID_36_37_PROMPT.md`, a teljes `docs/implementation/bejarhato-osveny/HIBRID_TERV_ES_ATVETEL.md`, továbbá ugyanitt a teljes `TERV_ES_ATVETEL.md` és `VEKTOR_TERV_ES_ATVETEL.md`.
- A teljes `docs/implementation/HAJNAL_BEJARHATO_OSVENY_PROTOTIPUS_PROMPT.md` és `docs/prototypes/tarsaspalya/25-utjegyzek.md`; az új prompt a pályaváltás és render megváltozott részeit kifejezetten felülírja.
- A két tényleges SVG XML-je/azonosítói, `network-contract`, 36-os `rts-view-contract`, `numbered-road-review-contract`, a 37-es út-/step-/painted-road rétegek, actor és híd/viadukt szerkezete. A teljes `scripts/export_walkable_path.py`; a `scripts/walk_vector_artwork.py` képhelyettesítési, paletta-, panda- és mapping kódja.
- A tényleges `assets/walkable_path/network.json`, `map.svg`, `foreground.svg`, `panda.svg`; a hálózat mezői és geometriaforrása. `WalkAssets`, `BundleWalkAssets`, `WalkController`, `WalkScene`, `WalkPainting`/festők, `WalkPage`, `WalkTapSequence`, `WalkDiagnostics`, a `WalkNetwork`/`WalkSession` releváns állapot- és pozícióútja.
- A teljes `lib/core/raster_asset_cache.dart`, `raster_image.dart`, `async/serial_preparation.dart`; ezek jelenlegi hívóinak keresése. A v136 `WalkMapPainter`/viewport-előkészítés közvetlen `git show` olvasása a `67d4b6e…` revízióból; a forrásátfedés/exkluzív célterület mechanizmusa ténylegesen újrahasználható.
- A tényleges kiadási `.github/workflows/human-candidate.yml`, `hajnal-ci.yml` releváns refkapui; `prepare_human_draft.sh`, `validate_human_candidate.sh`, `build_signed_human.sh`, `inspect_human_candidate.sh`, `stage_human.sh`, `ci_verify.sh`, `hajnal_signer.sha256`.
- Közvetlenül megnyitott PNG-k: `docs/prototypes/tarsaspalya/38-alkony-palyavalaszto.png`; `evidence/walkable-vector/app-01-initial.png`, `app-06-bridge12.png`, `app-07-castle.png`, `app-10-road-zoom4.png`, `app-11-station-zoom4.png`; `docs/references/source-of-truth/designnkovetelmenyek.png`, `haladas_naptar_stat.png`. A v137 út-, híd-, kastély- és állomásrajz tartalmas, a panda valóban külön szereplő. Ezek szoftveres képek. Nem helyettesítik az új két pálya tényleges appképeit.

Az integráció másik tulajdonosa az audit alatt már írhat új fájlokat/teszteket. A lenti „jelenlegi” megállapítások a rögzített v137 alapra vonatkoznak; nem az időközben változó munkafa végső review-ja.

## Kötelező határok

1. A feladat a külön memóriabeli `walkable_path` feature. A bal Régi belépés, az építős játék, 16×16/v19, mentés, jutalom és személyes adatok változatlanok. Nem kerül át a 37 szerkesztési metadata időzára, gyorsutazása vagy jutalomszabálya a prototípusba.
2. Egyetlen `WalkSession`/gráf/egyenleg/útiterv/aktív óra és egyetlen `WalkController` írási út. A térképkulcs és kamera megjelenítési állapot; váltáskor tilos új session, BFS vagy új költés. A panda szegmensazonosítóból, irányból és időarányból vetül, nem pixelarányból.
3. Az új render mindkét pályán közös hibrid: csomagkészítéskor előállított többfelbontású statikus rétegek, vektoros eredeti járófelület és jelölés, egy közös panda. A teljes futásidejű SVG-térkép és a járófelület háttérbe égetése kizárt.
4. A H01–H10 friss checklist minden implementációs sora bizonyítékot kapjon. Fizikai mérés külön tulajdonosi fázis; az APK sikere vagy software teszt nem fizikai simaság.
5. Boundary-szerződés marad: tiszta domain, UI nem végez I/O-t/parse-t/workflow-t, controller nem importál widgetet, nincs adatbázis/hálózat/régi controller. A vektor-kizárólagossági régi teszteket konkrét hibrid követelményekkel kell leváltani, nem egyszerűen törölni. A közös cache/scheduler/decoder mechanizmust kell kiterjeszteni.

## Korábbi kísérletek és tényleges eredmények

| Korábbi változat | Mechanizmus / eredmény | Következmény erre a feladatra |
|---|---|---|
| R01 `5f9587f…` | Külső RepaintBoundary izolálta az álló térképet a HUD-tól; telefonon a lag megmaradt. | Újabb festési határ önmagában nem hipotézisváltás. |
| R02 `7c55d5f…` | Teljes DB-visszaolvasás megszűnt; helyi 4×4 blokkcsere forgatáskor is 111/122 ms szinkron geometriát végzett. Telefonon lag és útillesztési elcsúszás. | „0 teljes world build” nem zárja ki a drága lokális munkát; valódi útpixelt és kameraazonosságot kell vizsgálni. |
| R03 `3b499eb…` | Tulajdonosnak kevésbé akadt, de utak/állomások hiányoztak. Android SVG asset-bundle/izolátum-hiba és all-or-nothing jelenetkészültség; a számláló és a targetVisible nem bizonyított tartalmas rajzot. | Hiányos képpel mért gyorsulás érvénytelen. A bundle-t és az első teljes fedett képet ténylegesen ellenőrizni kell. |
| Alkony II | Külön SVG-k élsimított közös élei és fragmentumkitöltés sötét/vízszínű varratot okozott. | A csempék közös célhatára, valódi szomszédos forráspixel és alfa kötelező; külön screen rounding tilos. |
| Alkony III elutasított trial | Első húr normáljának újrahasználata gyorsított, de 14/33 oracle-esetben 772 normált megváltoztatott. Visszavonva. | Ne térjen vissza normal/contour rövidítés vagy rajzrészlet-elhagyás. |
| Általános scene-cache irány | Változatlan kamera-lefedettségnél a scene-mediánok <1 ms; a fő telefonos ok nem igazolódott. Több körben nincs megtartott optimalizálás. | Nem indokolt a régi terrain/scene-refaktor újranyitása. |
| v131/v132 | Konkrét preview→commit forrássorrendhiba egyszerűen javítva; a részszámítás nyert, teljes interakciós idők vegyesek, kamera raster továbbra is nyitott. | Részmunka- és végpontidők nem keverhetők; nested stage-idők nem összeadandók. |
| Alkony V4/v135 | 16×16-hoz külön jóváhagyott v19 migráció; software kamera A/B vegyes/romló, a tulajdonos egy HUMAN tesztet engedett. | A mentés/séma és a szüneteltetett régi lagmunka ezen a feladaton kívül marad. |
| v136 `67d4b6e…` | 25 átfedő rasztertile, 2 px/egység, 24 MiB cache. Software meleg kontrollok rendben, maximális zoomon a sűrűség nem elegendő. | Forrásátfedési mechanizmusa használható, egyetlen szintje nem elég. |
| v137 `b4a103e…` | Három előkészített `ui.Picture`, változatlan számszerű geometria, 4× részletek élesek. Meleg előkészítés/build/overlay számlálók nullák. | A forrásgrafika és domain regresszió bázisa. Kamerafestéskor teljes picture parancsfolyam fut: statikus LOD-csempére kell váltani. |

A mostani promptba foglalt tulajdonosi v137 profile mérés: 120 Hz, séta raster p50/p95 **200,33/525,35 ms, n=69**; húzás **224,43/410,75 ms, n=36**; 105/105 minta >8,33 ms. Warm vector preparation/page build/overlay újraszámítás 0. A statikus számláló két festőt összegez, az actor a kamerára is rajzol: a 94/47 és 32/16 arány önmagában nem bizonyít actor által kiváltott statikus festést. A műveletcímke kézi; az új eseményszámlálóknak kell igazolniuk a valódi műveletet és a kevert ablakot. Ez új, indokolt mechanizmusváltás a v136 felbontáshiánya és v137 magas rasterköltsége után.

## A tényleges források kockázatai

### Klasszikus 36

- Git blob közvetlen ellenőrzése: `fe3fd4443d720c975ae60051c86075f5ef184dac`. A nyers forrás **41 image elemet** tartalmaz; a jelenlegi export 30 látható képet saját vektoros helyettesítésre váltott, 11 donort elhagyott. A hibrid 36-os látvány a v137 export-előkészítésből származzon; a nyers bitmaprajz visszahozása eltérő grafika lenne.
- A tényleges bázis hálózata: 1219×1084,2, Kilátó `[379.672,987.48]`. Már vetített `nodes`/`samples`/`polygon`, a 12-es híd járópályája és 12 kastélymező külön korrekciójával. A `[1,0,-.078,.78,108.42,0]` transzformáció másodszori alkalmazása hibás.
- A jelenlegi `map.svg` még tartalmazza a járófelületet. Exportkor le kell választani az eredeti `layer-road-surface` clipjével, szegélyével és kopásával együtt. Nem elég az aktív kijelölést vektorként rajzolni egy beégetett alapút fölé.
- A négy közeli hídkorlát meglévő `FOREGROUND` indexei összesen 39 eredeti pathot jelölnek; a közös panda előtt kell maradniuk. Az eredeti `look36-panda-actor` statikus exportból kimarad.

### Hegyvidék 37

- Git blob közvetlen ellenőrzése: `f838721950722aa7b0bc9d5983ec4ff6245e8c79`; 70 szerkesztői réteg/alréteg, 0 image elem. Root `2000×4560` csak exportméret; kamera/csempe tér **640×1459,2**. A gráf **640×1920** és egyszeri `y*.76`; sok grafikai csoport önálló `.64` skálája már a rajz része.
- A 170 `step-NN-NN` nyitott cubic path. A 36-os `points` négycsúcsú polygonolvasó nem használható. A metadata `ends` listája útanként steps+1 határt tartalmaz; a 17-es első Fényszövő y koordinátája 1440,84210, a station 1440,84211: szükséges pontos közös végpontra normalizálás jól meghatározott tűréssel, nem a teljes út újraosztása.
- A `painted-road-NN` három, enyhén szabálytalan, részben áttetsző stroke: szélesség **14,6/12/9** a `.64` transzformáció előtt, saját színekkel/alfával. Ezek a tényleges alapút; a tiszta logikai Bézier nem vizuális helyettesítésük. A hit/kijelölés sávszélességét a valódi úthoz kell ellenőrizni.
- A `tracks` sorrendje: path-shadows → roads → path-stones → viaduct → timber-crossing → lanterns; utána az állomások és további rajzrétegek. Egyetlen „minden út a kész háttér fölé” festés épületekre/állomáslépcsőkre rajzolhat. A forrás takarási síkjait meg kell őrizni.
- `timber-crossing` és `viaduct` a deck mellett távoli/közeli korlátot, vízi árnyékot, támaszokat is tartalmaz. Az egész csoport egyben a panda elé vagy mögé mozgatása hibás. A járódeck és közeli takarás különválasztása forrásazonosítható legyen.
- A teljes `#actor` eltávolítandó: `#panda` első két, külön ID nélküli ellipse eleme két árnyék. Csak az egyik panda path kivágása két beégett árnyékot hagyna.
- A rejtett geometria, lépések, gifts és projected-centres `style="display:none"` alapján rejtettek. A 36-os sanitizer főleg attribútumos `display`/`visibility` tiltást használ; a 37-es adapternek saját explicit rétegszerződés kell. A rejtett rétegeket nem szabad runtime útrajzként véletlenül felhasználni.

Az útmegfeleltetés a 36-os explicit számszótárból jön. 10/16 azonos végpontú, külön kétirányú él; stationpárra vagy fájlsorrendre alapozott mapping összemossa őket. Kötelező 12 állomás /17 út /170 szegmens /165 teljes vertex; főút98, hosszabb befejezés100, legrövidebb gyalogút78.

## Cache, óra és jelenet – rejtett integrációs kockázatok

- A `RasterAssetCache.prepare` a teljes legújabb wanted halmazt védi, nem csak a festés alatt álló képeket. Az előtöltési perem nem lehet automatikusan örökre védett. Nincs külön aktív kép-handle/scene lease, LOD- vagy switch átmeneti védelem.
- A sor régi kéréseket láncol és csak egy job előtt ellenőrzi a revisiont. Az await után már elavult kép még bekerülhet és `changed()`-t hívhat. Egy ilyen eredmény új mapet nem publikálhat; az ugyanabban a jelenetben még kellő decode ugyanakkor ne vesszen el. Map- és kameraticket külön szükséges.
- Minden decode külön `changed()`-t hív; az új célkép, címke, kamera, hit és panda atomikus publikálását a controllernek képkockára összevonva kell irányítania. Hibára nincs féljelenet; az előző aktív képek az utolsó felhasználóig védettek.
- A jelenlegi budget24 MiB. Egy 412×892 viewport, DPR4, natív RGBA alsó réteg önmagában ~22,43 MiB; csemperáhagyás, illesztési többlet, következő LOD, overlay, régi/cél scene és panda ezen felül jön. A 24 MiB-t vagy „minden kért elem egyszerre védett” policy-t változatlanul átvenni nem reális. Dekódolt byte, peak és ismételt kapcsolás utáni állapot kell, a tömörített fájlméret nem memóriaigény.
- A `RasterImage` egyszerű `ui.Image` tulajdonos, bytes=width*height*4; a codec már try/finally alatt szabadul. Az új referenciakezelés ne vezessen dupla dispose-hoz vagy még festett kép felszabadításához. Az inflight átmeneti memória és GPU-feltöltés külön gyakorlati kockázat, a bytes számláló önmagában nem teljes processzmemória.
- A közös `prepareSerially` régi fogyasztói a mérföldkő-preparer és picture catalog is. Alapértelmezett egyjobos yielding/current-garanciájuk ne változzon meg. A prioritás/decode-coalescing közös cache-ben bővüljön, ne új feature scheduler másolatában.
- `WalkPage._geometry` jelenleg csak első alkalommal készül; azonos viewportméret mellett a layout korán visszatér. Új vetületnél geometry, bounds, hit és kamera együtt frissítendő; DPR-változás ma nem indít viewportmunkát.
- A jelenlegi óra a page `_active` lifecycle flagjére támaszkodik. Switch-pause és app-background külön ok legyen, különben háttérben befejezett váltás újraindíthatja a sétát. A váltás az utoljára renderelt logikai fázist tartsa, ne későbbi faliórát.
- A `_zoom.stop()` a saját gombzoomot állítja, a framework InteractiveViewer lendületét külön meg kell szakítani. A teljes függő pointer-sorozatot is érvényteleníteni kell; menü/back/outside/active tap után nincs útkattintás.
- A jelenlegi `usable`/`confirmFrame` nem többfelbontású teljességbizonyíték. A hibrid első használható/váltás végpontja csak az adott map+camera revízió minden szükséges síkjának tényleges fedése és első konzisztens paintje után igazolható.
- A régi számlálók közül `static_paint` két festőt összegez, `actor_paint` kamerára is nő; a diagnosztikai operation kézi címke. Az új kamera/mozgás/layer/quality események nélkül könnyű megismételni a téves ok-hozzárendelést. N=0 mintát ne jelöljön sikeres teljesítménynek.

## Export és minőség – ellenőrizendő pontok

Az 1/2/4/8/16 sűrűség közvetlenül a réteges eredetiből vagy jó minőségű nagyobb mintából jöjjön. 16-os virtuális kiterjedések: 36=19504×17348, 37=10240×23348. Egyetlen ilyen teljes RGBA-kép több százmillió pixel: sávos/blokkos export szükséges, teljes világkoordinátával; a tört utolsó sor miatt tilos visszaskálázni a kerekített egész képet.

512-es maggal a két teljes alapréteg összes szinten nagyjából 3024 magcsempét jelent (üres/szándékosan kihagyott mezők és overlayk előtt). A fájlmennyiség/bundle és teljes export ideje önálló tervezési kockázat. Az üres áttetsző overlayt el kell hagyni, a katalógusban megkülönböztetve a hiányzó fájltól. A meglévő v137 APK ellenőrzött mérete257948435 bájt; ehhez kell közölni a tényleges növekményt.

A v136 helyes elve: a teljes átfedő kép rajzolódik a core source/destination arányából számolt fullDest-re, majd exkluzív közös célhatár vágja. Legalább2 valódi szomszédpixeles ráhagyás, helyes alfa, tört zoom és átlátszó overlay kontroll kell. Külön csempe-snap vagy a 2×-es képek 16×-ra felnagyítása nem megoldás.

Max4 kamera×DPR4=16 mintasűrűség; nagyobb támogatott tényleges DPR-szorzatnak több export kell, nem mesterséges DPR/zoomlevágás. A folyamatos pinch közben szükségesnél kisebb LOD minőségi eltérés, akkor is, ha lyuk nincs. Mérendő az alulmintavételezett frame-ek száma/időtartama/leghosszabb sorozata. Az elengedés utáni élesítés nem teljesíti a kérést.

## Pontos kiadási út és verzióküszöb

Csak olvasó távoli ellenőrzés eredménye:

| Ref | Az auditkor tényleges SHA |
|---|---|
| `feat/hajnal-osveny-vector` | `b4a103e3b7dfd30413f4c417ad0b758736d2bf0c` |
| `feat/osveny-render-refactor` | ugyanaz a `b4a103e3…` |
| `design/hajnal-tarsaspalya-svg` | `1ad5935524adff5b594bb306c12d1bb00065d8c4` |
| `build/starter` | `cbe94db126ad7f4f45ae08dea9181193241b8a63` (régi, nem ehhez a jelölthöz) |

A meglévő jóváhagyott manual workflow neve **Hajnal manual HUMAN candidate**, fájl `human-candidate.yml`. Kizárólag `workflow_dispatch`, **`refs/heads/feat/osveny-render-refactor`**, `GITHUB_RUN_ATTEMPT=1`, 40 kisbetűs hex exact input SHA=workflow ref SHA=checkout HEAD engedélyezett. A feature push önmagában nem indít ilyen APK-t. Az implementáció/journal/evidence freeze után a végleges SHA-t a feature és a jóváhagyott HUMAN refre kell pusholni, aztán az exact forrásra egyszer dispatcholni.

Előre létrehozott és ellenőrzött privát draft: `hajnal-s0-<SHA első12>`, target/tag ugyanaz az exact SHA. A workflow csak meglévő draftot fogad el; a reservation az exact commit/run párt rögzíti. Más run foglalása vagy már meglévő HUMAN APK mellett nincs második futás. A korábbi `/tmp`-be írt notes miatti draft-előkészítési hiba valódi előzmény: a draft létrejöttét dispatch előtt ellenőrizni kell.

Sorrend: ref/SHA/version gate → draft+immutable reservation → Java17/Flutter3.41.4+lockfile → **teljes `ci_verify.sh`** → közös pinned signerrel **`lib/main.dart`/profile** → built package/version/manifest SHA/signer/hash vizsgálat → staging a privát draftba. A teljes CI a release/tooling teszteket, export unittestet, format/analyze, Budapest DST, összes Flutter teszt, build_runner változatlanság és v19 sémadump azonosságát kéri. Az új hybrid export tesztje is szerepeljen a normál CI-ben; egy külön nem futtatott tesztfájl nem kapu.

**Következő versionCode legalább138**, mert a tényleges utolsó átadott v137. A workflow input leírása/default131 és a script `>130` alsó korlátja történeti, nem friss verzióbizonyíték; nem szabad a defaultot használni. Ezt a remote release asset és a telefon Download/fluvi helyi artifact+verified receipt egyezően bizonyítja:

- exact SHA `b4a103e3b7dfd30413f4c417ad0b758736d2bf0c`;
- Actions run `48999494023`, attempt1;
- versionName1.0.0, versionCode137, package **`hu.elizerpist.hajnal`**;
- signer SHA-256 **`1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383`**;
- APK SHA-256 `d968dd3cefedb4e195948d73c5a35c5e1b4754722bb9cbfb68f6d6e2d662ba5d`;
- normál `lib/main.dart`, profile, candidateOnly=true, 257948435 bájt.

A normál `hajnal-ci.yml` build-human/human-apk/publish-reviewed útja `push`+`build/starter` kapun fut és más, publikálási/natív próbákat tartalmaz. Nem kell ezt megkerülni vagy átállítani; ehhez a feladathoz a jóváhagyott privát manual candidate út használatos. Publikus kiadás nincs a feladatban.

A buildscript kizárólag Maven Central429 mintára enged legfeljebb3 belső buildhívást30/60 mp várakozással; más hiba azonnal leáll. Ez nem engedély az exact-SHA workflow vak ismétlésére. Új hibánál okfeltárás és új, dokumentált forrásjelölt kell a megengedett kiadás előtti szakaszban.

Siker után a tényleges normál APK-t `/storage/emulated/0/Download/fluvi` alá kell tölteni. Letöltött bájtok SHA-256, signer, package, magasabb versionCode, manifest build SHA és artifactjegyzék egyezzen. A korábbi kiadási rend szerint build után csak artifact/letöltés-azonosság és átadás marad, nincs új app-tesztkör, emulátor, install vagy utólagos source/journal commit. A pre-build checklistben csak a kiadás maradhat PARTIAL; a helyi APK melletti végső receipt zárja le a buildrészt. Fizikai teszt: **PENDING, USER ONLY**.

## Integrációs javaslat és fennmaradó bizonytalanság

Először a közös graph/projection szerződés és a 36 exact regressziója záruljon; ezután a 37 valódi step-ívei, híd12, viadukt15, visszafelé16 és állomáslépcsők. A megosztott cache és az atomikus switch a következő kockázati pont, végül ugyanazzal a végleges asset-bundle-lel és kamerával az új appképek/minőségi és műveleti kontrollok. A kirajzolás és a bemenet ugyanazon scene revíziót használja.

Nem futott teszt, build vagy fizikai mérés ebben az auditban. A report a fenti forrásokra támaszkodik; a végső implementáció helyességét, a teljes export memória-/időigényét, a folyamatos élességet és a telefonos p95 célját még bizonyítani kell. A v137 magas rasterköltsége bizonyított tulajdonosi eredmény, a pontos GPU-részok és a hibrid jelölt fizikai teljesítménye jelenleg nyitott.
