# 15 perces túlélőcsomag 2 – terv és átvétel

Forrás: `eaaefe4508f3235c34187b190db5d6067a11f280`, a vele byte-azonosan átemelt
`HAJNAL_TULELOCSOMAG_2_IMPLEMENTACIOS_PROMPT.md`, négy SVG és három PNG + paletta.
Alap: aktuális integráció `a7736a6eb43fae3f744fc5526710fdeb5d0584c2` (HUMAN145),
V6 lezáró naplóval `784b14995fe42973b1102e94468eeca53ee73ee5`. Nincs frissebb
runtime az origin/feat/osveny-render-refactor ágon. Új ág a meglévő elkülönített
munkafában: feat/hajnal-tulelocsomag-v2. A felhasználó által megadott konkrét
implementációs prompt a jóváhagyott design/terv; nem kérünk új jóváhagyást rá.

## Források és architektúrakártya

AGENTS, structuring-apps és checklist, Ponytail, Flutter specifikáció teljesen
(kiemelten §§2,6–7,9–14,16,20–21), részletes specifikáció teljesen (kiemelten
§§12,15,17–18,25), V6 átadás. Mind a hét kötelező source-of-truth PNG megnyitva:
logo, onboarding, designnkovetelmenyek, checkin_visszaeses_panik,
haladas_naptar_stat, eszkozok_12lepes_naplo, sponzor_profil_beallitasok.
Közvetlenül átnézett új referenciák: docs/prototypes/panik-v2/{Hajnal-panik-flow,
Hajnal-panik-inline-editor,Paletta-proba}.png, OLVASS-EL.md, palettak.json.
A screenshot nem pixelpontos előírás; a működő Napi reflexió a geometriai mérce.
A hárommódú kapcsoló a prompt szerinti kötelező kiegészítés.

| Állapot | Egyetlen tulajdonos / írási út | Élettartam és határ |
|---|---|---|
| folyamat, kezdés, állomás, piszkozat | SurvivalController → PanicStore → PanicRepository | legacy kulcs1, V2 kulcs2; ugyanaz a saver/lifecycle, 7/4 konfiguráció |
| publikált pánikjegyzet | PanicRepository tranzakció | meglévő survival_notes/panic történet, ugyanaz az ID frissül, skip nem publikál |
| dokumentum, fókusz, kijelölés | HajnalEditorController | stabil tree, nincs remount módváltáskor |
| IME, header/scroll/layout | közös EditorHost/tracker + kis kiemelt full-page shell | ReflectionPage és V2 ugyanazt használja |
| fókuszmód beállítása | közös editor preferenciamodell | nincs panic-specifikus preferencia; ugyanaz a ciklikus gomb |
| hangfájl/metadat | VoiceCoordinator → VoiceStore → VoiceRepository/platform | panic owner; nincs második recorder |
| artwork paletta | globális HajnalStyle → immutable SVG paletta | csak stílusváltáskor parse, nincs ticker/IME parse |
| másodperces óra | meglévő SurvivalController külön listenable időjele | csak órafelirat újraépül, abszolút kezdés |
| capture/Recents | meglévő native/app lock | változatlan védelem |

A meglévő voice tárolás csak napi reflexió/meeting tulajdonost enged; pániknak
nincs voice FK-ja. Az új prompt kifejezetten kéri az additív sémaigény ellenőrzését.
A legkisebb megőrző bővítés szükséges a panic hanghoz és nem publikált audio-only
piszkozathoz; legacy rekord és azonosító helyben marad, migrációs fixture-rel.
Nem írunk napi reflexiót pánik tulajdon helyett. A schema pontos változását a
repository/voice szerződés tesztje előtt rögzítjük, generált kód/schema együtt.

A másolat és egy ReflectionPage-be rejtett második feature helyett a meglévő
full-page geometriát/írás-kompozíciót közösítjük. A feature csak címet, fejlécadatot,
artworköt, voice ownert és mentési intentet ad. Reflection wizard/swipe megmarad;
V2 négy lépése ugyanazon survival motor verziózott konfigurációja.

## Végrehajtási terv és tulajdonhatárok

Három többnyire független feladat indokolja a párhuzamos munkát. A gyökér kezeli
az egyetlen Flutter SDK tesztsávot, git/CI/build integrációt; agent nem épít APK-t.

1. Tárolás/folyamat agent: panic domain/application/data, közös voice tárolási
   szerződés, szükséges adatbázis additív migráció, history olvasás/törlés,
   célzott unit/repository/boundary tesztek. Először RED izoláció/save/update/
   skip/failure/voice ownership, majd minimális implementáció. Root végzi a
   codegen/schema parancsot. UI és bootstrap nem agent tulajdon.
2. Artwork agent: core/artwork új vektor render, központi palettaszerepek,
   pubspec asset bejegyzés, legacy SurvivalPage csak háttérhatár javítása,
   artwork boundary/render teszt. RED data-role és full-viewport szerződés,
   majd cache-elt megosztott előfeldolgozás. Nincs új stílusprofil.
3. Gyökér: közös full-page shell, íráskompozíció és fókuszgomb kiemelése a
   ReflectionPage-ből, közös preferenciamodell; V2 oldal/menu/bootstrap,
   editor paritás és flow/widget integrációs/visual tesztek. Először boundary
   és paritás RED, aztán implementáció. Régi reflexió összes tesztje regresszió.
4. Review, minden célzott/full kapu; vizuális kép és IME frame-sorozat,
   Android natív kontroll (iOS, ha elérhető). Egy exact-SHA signed HUMAN,
   Download/fluvi letöltés/hash/cert/pkg/verzió/source ellenőrzés, pusholt napló.

## Elfogadási lista

| ID | Forrás | Kódterület | Elfogadási feltétel | Igazolás | Állapot |
|---|---|---|---|---|---|
| P2-01 | prompt1 | PanicPage, PanicController | két egymást követő azonos komponensű belépés, 7/4, rapid tap guard | valós menü widget teszt | DONE |
| P2-02 | prompt2 | SurvivalController, V2 page | négy állomás, opcionális légzés/javaslatok, három külön ág, restart explicit | unit + widget | DONE |
| P2-03 | prompt1–2 | session/store/saver | külön kulcs, abszolút idő/draft/ID, expiry nem léptet, save/update/skip/failure/idempotencia | unit/repository + menüből váltott újranyitás | DONE |
| P2-04 | prompt3 | közös editor shell + voice + panic repo | azonos inline teljes oldal/title/prompt/rail/FAB/memo, panic owner, audio-only, nincs modal/daily write | boundary/widget/repository/migration | DONE |
| P2-05 | prompt3 | shared shell/IME/preference/button | ugyanott 1→2→3→1, köztes nyitás/zárás/reversal, stabil dokumentum/fókusz/kurzor/kompozíció/recording | régi V6 és új paritás/frame teszt | DONE |
| P2-06 | prompt4 | teljes viewport background/legacy5 | négy V2 + legacy5, nincs saját opaque footer/sáv, CTA safe area, theme system fallback | vágatlan képek 2 szélesség, gesture/3button/iOS inset, IME fel/le | DONE |
| P2-07 | prompt4 | SVG loader/theme/assets | négy valódi SVG, data-role remap, két paletta, cache nincs frame parse/hittest | unit/boundary és natív Flutter renderképek | DONE |
| P2-08 | prompt2,5 | help, lock/history/style/reflection | segítség1/4 és írás shell, modulok/személyes emlék, reduced motion/nagybetű, capture/Recents és teljes regresszió ép | widget/boundary/full CI, natív kontroll | DONE |
| P2-09 | prompt5/user | release/journal | egy aláírt normál HUMAN, exact source/hash/cert, tényleges letöltés + pusholt napló | Actions + APK bájt/metaadat | DONE |

A fizikai Nothing elfogadást Gergely végzi. Az agent nem távolítja el az appot,
nem töröl személyes adatot; minden próba szintetikus tárolással fut.

## Közös átadás bővítése – 2026-12-16

A felhasználó folytatási utasítása szerint ugyanazon munkaágon és munkamenetben
visszük végig a `265aa3f663d133365d02c471a0489c0271172df3` commit teljes
`HAJNAL_GYAKORLAS_IDOVONAL_IMPLEMENTACIOS_PROMPT.md` tartalmát is. Az eredeti
feladat minden P2 kapuja megmarad. Nincs köztes APK. HEAD változatlan:
784b14995fe42973b1102e94468eeca53ee73ee5; a munkafa a P2 implementáció és
bizonyítékok módosításait tartalmazza (23-as, generált sémával). Sem reset,
sem dokumentációs ágra váltás nem történt. A régi 371 PASS/14 FAIL kör nem
közös átadási kapu; a hiányos kapukat javítjuk és újrafuttatjuk.

### Kiegészített architektúra és végrehajtási terv

A felhasználói prompt az elfogadott terv. A Gyakorlat bejegyzés külön tartós
entitás, saját ID/időszak/dátum/snapshot/válasz/jegyzet/cím tulajdonossal; nem
kártyadefiníció és nem reflexió gyermek. Schema24 előrelépés őrzi a 22-es éles
és a folyamatban lévő 23-as adatokat. Egyetlen repository tranzakció végzi a
wizard két független kimenetének mentését, jutalomszabály-módosítás nélkül.
Régi válaszok történeti értékei nem válnak igazolt sikerré. A közös editor
címforrása a típus saját rekordja; reader/rename/editor csak ugyanarra az ID-ra
hivatkozik. A PracticeManager kiválasztási módja egyetlen meglévő dialog,
aktiválás és második lista nélkül. A calendar day megjelenés az onboarding
közösíthető kör kijelölését használja.

Többnyire független ownership szerinti munka:

1. Storage agent: új practice-entry szerződés/repository/controller, schema24
   migráció22/23-ról, ReflectionStore/Controller választás és két kimenet,
   history típusos readmodel/repository/deletion/rename szerződés; unit/boundary
   és megőrzési tesztek RED→GREEN. Nem módosít UI/app wiring fájlokat.
2. History agent: history presentation reader/contextmenu/filter/stats/calendar,
   közös calendar selected/today primitív; reader meglévő voicepanellel,
   explicit típusos edit intenttel. Widget/boundary RED→GREEN; root kapcsolja a
   main app callbackeket. Nem módosít storage/schema/reflection presentation.
3. Root: ReflectionPage Gyakorlás UI és közös editor/pref/title integráció,
   meglévő PracticeManager selection mód, történeti direkt editorok és app
   wiring, eredeti P2 hiányok/paritás/visual/native kapuk. Egyetlen SDK lane,
   codegen/schema, közös CI és végül egyetlen signed HUMAN.
4. Független read-only P2 review a meglévő diffen; nincs párhuzamos újratervezés.

| ID | Forrás | Kódhely | Elfogadás | Ellenőrzés | Állapot |
|---|---|---|---|---|---|
| G1 | újpromptG1 | ReflectionController/Page | Gyakorlás cím/kérdés, aktív csak kezdőérték, választék/üres/historikus saját választás | unit/widget | DONE |
| G2 | újpromptG2 | PracticeManager, controller | explicit egytapos selection, nincs aktiválás/editor; külön kártyadraft | widget/repository | DONE |
| G3 | újpromptG3 | practice artwork + ReflectionPage | világos kártya, ugyanaz az ID dekor .decoration | kép/widget | DONE |
| G4 | újpromptG4 | practice entry/model/UI | két explicit válasz, nincs default; pozitív opcionális szöveg, negatívnál nincs láthatatlan publikált szöveg, draft megmarad | unit/widget | DONE |
| G5 | újpromptG5 | shared shell/ReflectionPage | teljes oldalas háttéren editor, ugyanaz3IME/rail/CTA/wizardswipe, nincs statevesztés | paritás/frame/widget | DONE |
| D1 | újpromptD1 | practice entry repo/schema | független ID/snapshot/cím, kétirányú törlésizoláció, időszaktörlés és hordozás | repository/migráció/snapshot | DONE |
| D2 | újpromptD2 | ReflectionRepository | két független atomikus kimenet, nincs üres/dupla event vagy új jutalom | kombinációs tesztek | DONE |
| D3 | újpromptD3 | migration24 | éles22 és branch23 megőrzése, régi válaszok/címek igazolt szemantika nélkül, voice megmarad | mentett fixture/fresh/upgrade/portable snapshot | DONE |
| T1 | újpromptT1 | typed history mapper/UI | Gyakorlat típus/szűrő/statikon+név, két külön esemény ugyanazon napon | unit/widget | DONE |
| T2 | újpromptT2 | shared reader/app editor routes | egytap reader, scroll/playback/close/edit exactID+type, lista pozíció/szűrő megmarad | widget/integráció | DONE |
| T3 | újpromptT3 | rename repository+reader+editors | három típus saját egyetlen címe, menü rename/delete, whitespace fallback | repo/widget | DONE |
| N1 | újpromptN1 | history calendar | felsőváltó megmarad, calendar belsőSáv törölve, nap/hónap/filter/otherlist megmarad | widget | DONE |
| N2 | újpromptN2 | shared day style | körselected/today, normál nap keret nélkül, semantics/tapméret | widget/kép | DONE |
| B1 | újpromptB1 | összes tárolás | kombinációk/törlés/migráció/title/export/reward regresszió | célzott/full suite | DONE |
| B2 | újpromptB2 | összes UI | kiválasztó/3mód/reader→rename→editor/kalendár, kiskijelző+nagyfont, reprezentatív képek | widget/native + őszinte platformhatár | DONE |
| B3 | újpromptB3–4/user | közös release | P2+G/D/T/N együtt exactSHA signedHUMAN, elérhető letöltés/hash/signer/ver, Actions és napló | teljesCI+APK bájt/metaadat | DONE |

### Közös ellenőrzés közbeni döntések

- A négy SVG, az összes design referencia és mindkét prompt byte-azonosságát
  közvetlenül a megadott commitokhoz ellenőriztük; egyik forrás sem lett átírva.
- Schema24 egyesíti a P2 hang-owner bővítését és a független Gyakorlatot.
  A 22-es és 23-as szintetikus mentésből előrelépés külön fixture. A régi,
  forrás-ID nélküli gyakorlatsnapshotot nem rendeljük mai kártyához: önálló,
  null forrás-ID-jú történeti rekordba kerül, eredeti jelentéssel. Az eredeti
  reflexió gyakorlatszövegének rejtett másolata megszűnik, hangulata, napi
  írása, saját címe, hangja és dátuma helyben marad.
- Az appban nincs külön kézi export/import felület vagy saját hordozható
  mentésformátum. Új backup funkció nem készül. A meglévő ismert SQLite-formátum
  szintetikus, bezárt adatbázisának másolata és újranyitása igazolja a hordozást;
  ez nem Android titkosított backup vagy fizikai rátelepítési próba.
- A review által talált hibákhoz célzott kontroll tartozik: publikált pánik
  utáni újabb privát draft megőrzése; törölt Gyakorlat pontos privát cache-ének
  eltávolítása; gyűlés occurrence-ID és memory-ID szétválasztása a hang-ownerben;
  a közvetlen történeti editor teljes útvonalának életciklus-kivárása.
- A 896 soros ReflectionPage továbbra is egyetlen wizard prezentációs egysége:
  lapozás/gesztus-intent, stabil lap- és editorvezérlők, fejléc és kérdések.
  Nincs benne repository vagy többlépéses I/O koordinátor. A megosztott IME,
  méretezés és íráskompozíció külön, 321/282 soros semleges core komponens;
  nem készül másolat a P2 vagy Gyakorlat számára. A 609 soros P2 oldal ugyanezen
  shell feature adaptere, a mentés/óra/voice workflow a controller tulajdona.

A közös geometriai kontroll mindhárom módban, a nyitási/zárási és visszafordítási
mintákon átment. Független JSON-összevetés: 0,0 px legnagyobb eltérés, az eredeti
1 px kapu változatlan. Az összes V2/legacy/artwork és reprezentatív G/reader/
naptár kép közvetlenül átnézve; a részletes vizuális napló külön fájlban van.

A végső review további két hibát igazolt és javíttatott: a harmadik lap
Kihagyom gombja már a meglévő reflexió-only mentési utat használja, a gyakorlási
draft publikálása nélkül; a survival close megvárja a hangmemó-feliratkozás
leállását, és sikertelen végső flush után megőrzi az újrapróbálható draftot.
A Kihagyom valódi SQLite-os, tényleges kártyaválasztón és Quill-bevitelen át
futó gombtesztje mindkét válaszra átment. A close/cancellation/retry és valódi
record/stop FAB-utasítás célzott köre 6/6 PASS. A FAB widgetteszt a meglévő
memóriaportokat használja; a valódi adatbázisos hang-owner/publikálás kapu
külön repository-teszt maradt. Személyes adatot egyik próba sem érintett.

Bizonyítékok megfeleltetése: P2-01–03 a survival_v2_resume_menu/page/navigation/
storage tesztek; P2-04–05 a közös editor, voice_button és visual/IME tesztek;
P2-06–07 a survival_legacy_background, survival_artwork és system_surface
tesztek és képeik; G1–5 a practice_selection, practice_writing_page és
practice_entry_visual; D1–3 a practice_entry_storage/migration, legacy_move
és lifecycle; T1–3/N1–2 a history_reader/state/meeting_voice_owner/calendar_v2
és history_layouts tesztek. A határszerződések a normál test/architecture
csomag részei, nem külön kihagyható CI-parancsok.

Az ismételt, széles körű helyi ellenőrzés egy valódi adatmegőrzési regressziót
is jelzett: egy elavult piszkozat felülírhatott egy befejezett reflexiót.
A repository eredeti completed-állapotfeltétele visszakerült a piszkozat írási
útjába; az explicit befejezés tranzakciója és ismételhetősége megmaradt.
Az eredeti regressziós és az ismételt mentési teszt is átment. A közvetlen
történeti Gyakorlat Mentés gombjának szélességét a közös CTA-ban javítottuk,
valódi 24 px bal és jobb margót ellenőrző RED→GREEN teszttel.

A vizuális tesztek aszinkron vezérlőnyitása és lezárása callbacken át, a
Flutter runAsync határán belül hozza létre és várja ki a műveletet, valódi
ötmásodperces hibahatárral. Az állomáskép/FAB fixture a route-hoz hasonlóan még
az oldal lebontása előtt zárja le a vezérlőt. Így nem ad át egy FakeAsync
körben már elindított lezárási Future-t a valós órás várakozásnak. A pánik
paritáspróba nem nyit meg egy fel sem épített második reflexióvezérlőt.
A három mód és mindkét valódi renderer szigorú geometriai/state ellenőrzése
változatlan; mindhárom paritáspróba átment, a friss JSON-ok legnagyobb eltérése
ismét 0,0 px. A friss statikus elemzés hibamentes.

Az utolsó helyi P2 képernyő/paritás/record-stop kör 7/7 PASS, a Gyakorlás
öt vizuális próbája is átment. A teljes közös online regresszió, Android
natív kontroll és HUMAN APK még hátravan. A táblázatot csak a tényleges
kapueredményekkel zárjuk.

Az első közös online CI (`49771643300`, forrás `ef8dbe258360b834906ba12a26eb9fdc71a1c7c1`)
1673 PASS / 4 FAIL eredménye négy régi migrációs fixture összehasonlítását
jelölte. Az eltérés kizárólag az új, üres practice_entries tábla SQLite által
létrehozott nulla AUTOINCREMENT számlálója volt; a régi sorok, rowid-k és
számlálók egyeztek. Közös, tesztoldali projekció csak ezt az egy, igazoltan
üres/seq=0 sort veszi ki a régi snapshotból. Negatív kontroll ellenőrzi,
hogy régi számláló változása megmarad az összehasonlításban, új nemnulla
számláló vagy új tartalom pedig hibát dob. A régi rollback-ellenőrzés
változatlanul minden sort vizsgál. Egy később elért cím-séma elvárás a cím
név szerinti oszlopát ellenőrzi az utolsó oszlop feltételezése helyett.
Az alkalmazáskód e korrekcióban változatlan. Képfájlmentés nélkül, a CI
beállításával futtatva is 7/7 PASS a P2 célzott köre.
A javított migrációs fixture-k és a két negatív kontroll közös újrafuttatása
10/10 PASS; a teljes online ellenőrzés az új commiton ismét szükséges.

A második közös CI (`49775635994`, `91ac49b52543dcca6ab2b08e0f6fed2b65c3e309`)
statikus elemzése hibamentes, teljes tesztköre **1679/1679 PASS**. A kaput
két index SQL-szóköze miatt eltérő schema24 pillanatkép állította meg.
A hivatalos `drift_dev schema dump` helyben újragenerálta a fájlt; kizárólag
a két jelzett szóköz változott, runtime séma vagy migráció nem.

Az első natív futás (`49771652945`, korábbi `ef8dbe2…` forrás) résznaplója
igazolta a mérőeszköz hibáját: a GitHub reporter csak a teszt végén írta ki
a képkéréseket, miközben a teszt a gyűjtő ACK-jára várt. A gyűjtő ezért már
előtér nélküli appot talált. A régi V6 IME-kontroll PASS, az új P2/G kapu
ebből a futásból nem igazolt. A beragadt futást megszakítottuk. A javítás
élő expanded riportert, továbbdobott runAsync-hibát, véges teszt/folyamat
várakozást és mounted editoron végzett tesztvégi kompozíciólezárást használ.
Minden geometriai, előtér- és adatvédelmi állítás változatlan. Az új közös
forrás teljes CI- és natív ellenőrzése még szükséges; HUMAN build nem indult.

A javított natív teszt célzott elemzése hibamentes. Két SDK/emulátor nélküli
shell-regresszió igazolja az élő ACK-folyamatot, a régi bizonyíték törlését
és a gyűjtőhiba miatti korai hibaleállást; 2/2 PASS. Ez a kis kontroll a
normál ci_verify.sh része. Nem helyettesíti a valódi Android-mérést.

A `ed3257b5903daf82df652371f0e76d6fce551121` közös forrás teljes CI-je
(`49780014933`) **zöld**: 1679 Flutter-teszt, statikus elemzés, codegen és
schema24 egyezés. A natív `49780021722` futás Kotlin 2.0.21 plugin-portálos
letöltési hibánál megállt, teszt nem indult. A hivatalos URL újra HTTP200
válasza után egyetlen tudatos újraindítás következett (`49781725945`).
Ebben a régi V6 kontroll első nyitásánál csak egy festett köztes minta volt;
P2/G a fail-fast miatt nem indult. Privacy-kontroll: PASS. Nem elfogadott mérés.

A nyers native gen1 események három köztes insetet adtak (12,287,290), a
festett napló csak 12-t; a következő callback 228631 µs múlva már end volt.
A Flutter 3.41.4 Live binding alapértelmezett `fadePointers` szabálya a
natív-only frame-eket kihagyja; a pump(16ms) külön valós Timer után vár
vsyncet. A mérés medián mintatávolsága ezért 33,3 ms. A teszt közös bindingja
most explicit `fullyLive`, az apphoz hasonló natív frame-engedéllyel. Nem
változik Android animációidő, appkód, pumpciklus vagy geometriai küszöb;
nincs bemelegítő nyitás vagy automatikus ismétlés. A konfiguráció egyetlen
tulajdonosát a normál Python harness-kör külön ellenőrzi. Az új forráson
új teljes CI és natív kontroll szükséges a HUMAN előtt.

A végső fedettségi audit külön hiányt azonosított: a négy állomás mindkét
Android navigációval kapott képet, de valódi IME fel/le pár csak gesztusos
nézetből készült volna. A háromgombos írásállomás ezért saját, név szerint
elkülönített 3-as módú nyitott/zárt Flutter- és rendszerképet is kér.
Mindkét átmenet új natív generationt és end állapotot, pozitív/majd nulla
insetet, változatlan editort/dokumentumot/kijelölést/címet követel. Ez a
meglévő mérési és capture/ACK segédet használja, új motor nélkül. A négy
Python harness-kontroll és a célzott Dart-elemzés zöld; a friss képi
bizonyítékot a kiegészített forrás natív futása adja.

A `637f07a1beffb9daacc4fe0f76da8bba55feea37` teljes CI-je is zöld
(`49784725540`, 1679 teszt, elemzés/codegen/schema egyezés). A natív körben
(`49784730957`) a V6 kontroll PASS volt; a P2 első navigációs kérését a
gyűjtő ACK-olta, majd nem érkezett kép vagy további Dart-jelzés. Közvetlenül
a futó app alatti rendszer-overlay váltás után az emulátor `bad color buffer
handle 89` hibát adott. A pontos Dart-várakozás nem igazolt; a navigateTo(0)
viszont kód szerint azonnal visszatér, nem lép a mentési útba. A régebbi,
háromgombos IME-pár nélküli futást résznaplóért megszakítottuk. P2/G kapuk
ebből sem elfogadottak. A két OS-navigációt most külön, egymás utáni appindítás
előtt állítja be a szintetikus teszt; a futó app mellett a gyűjtő csak
ellenőrzi a navigációt. Fázisjelölők és külső watchdog mentik az esetleges
következő elakadás rendszerállapotát. Appkód és minden elfogadási küszöb ép.

A kétindításos mérőcsomag célzott Dart-elemzése hibamentes. Hat Python
regresszió (6/6 PASS) tényleges fake adb/Flutter folyamatokon igazolja a
prelaunch sorrendet, az aszinkron OS-beállítás kivárását, a CR-normalizálást,
a foreground-hiba korai leállítását/diagnosztikáját, a háromgombos PASS
hiányának elutasítását és a régi bizonyíték törlését. A watchdog 120 s-os
határát szintetikus időbélyeggel, külön függvényen ellenőrzi. Az eredeti
11 design input újra byte-azonos; az alkalmazás- és Android-kód változatlan.
A végső teljes CI és mindkét natív profil még hátravan a HUMAN előtt.

A `fd0236f9f9f8854e3902d085ee267edc8c631f79` natív futásban
(`49790266156`) a V6 ismét PASS. A P2 első navigációs kérését a gyűjtő
előtérellenőrzése tévesen elutasította: az Android35 `dumpsys window windows`
kimenete nem tartalmaz `mCurrentFocus` mezőt. Az ugyanakkor mentett
`dumpsys activity activities` az app MainActivity-jét mutatja topResumed és
currentFocus állapotban, a PID él, a közvetlen rendszerképen a V2 első
állomása látszik. A javítás ezt a tényleges fókuszmezőt tartalmazó lekérdezést
használja, változatlan exact-package előtérkövetelménnyel és határidővel.
A fake adb már reprodukálja a mező nélküli window-dumpot, amelyben a puszta
app-ablak jelenléte nem előtérbizonyíték; az aktivitás külön launcher-fókuszt
is ad a negatív kontrollhoz. A happy-path az egysoros javítás előtt RED.
Alkalmazáskód és adatvédelmi feltétel nem változik. Új közös forrásellenőrzés
és mindkét natív profil szükséges; ebből a futásból P2/G még nem elfogadott.

A fókuszlekérdezés javítása után a teljes hatos harness-kör 6/6 PASS
(31,486 s); a valóban háttérben lévő app változatlanul elutasítva.

A `76da2a73127b9a6c72d1df92b432256fba6161ad` natív körben
(`49792210333`) az előtér és ACK már működik; a V6 PASS, a P2 első három
állomásának képpárja elkészült. Az első nyitás két köztes insetje 202/260,
végállapota 270; a geometriai hibajegyzék üres. A teszt ezután a változatlan
107-es kurzor upstream→downstream affinity-eltérésén állt meg. Az exact
Flutter3.41.4 Android TextInputChannel kódja nem küld affinity mezőt, a Dart
fromJSON downstreamot használ, a Quill11.5.0 ezt adja át a vezérlőnek.
A középre tap ezért a tesztben sorvégi upstream-pillanatképet hozott létre,
amelyet az első valódi platform-visszaüzenet normalizált. Apphiba ebből nem
igazolt. A fixture egyszer, fókusz és IME nélkül seedel egy 2..6 downstream,
nem irányított tartományt, az SDK meglévő skipRequestKeyboard kapcsolójával;
a flag felhasználását és a nulla insetet külön ellenőrzi. Ezután valós
requestFocus/requestKeyboard nyit, újraseedelés és bemelegítő nyitás nélkül.
A végig elvárt kijelölés maga az eredeti seed; minden végponton a teljes
TextSelection mellett külön affinity és isDirectional egyezés is kötelező.
A bezárás és megszakítás kijelöléskapuja is szigorodott. Dokumentum/title/
kompozíció/state, geometria és köztesmintaszám nem lazult. A valódi tapból
nyitást a változatlan V6 kontroll továbbra is méri. Új teljes natív kapu
szükséges; a félbemaradt P2/G mérés nem elfogadott.

A kijelölés-fixture javítása után az editor widget-kör 14/14 PASS, a
hatos harness-kör 6/6 PASS (29,534 s), a két érintett Dart-fájl statikus
elemzése hibamentes (31,6 s). A független review nem talált további
javítandó hibát. App/Android/runtime kód továbbra is változatlan.

A `76da2a73…` teljes CI-je (`49792788702`) zöld: 1679 teszt, elemzés,
codegen és schema24. Az `aa410332…` első natív kísérlete (`49795386510`)
a tesztek előtt Maven Central HTTP429 Kotlin2.0.21 hibán állt meg. A két
érintett hivatalos URL újra HTTP200 válasza után egyetlen változatlan
forrású újrapróba következett (`49796431664`). Ebben a V6 PASS, a seed
nem nyitott IME-t, az 1-es mód nyitás/zárás és a 2-es nyitás minden
kijelölés/state/title kapuja átment. Az első fókusz alatti 2→3 váltás is
megőrizte ezeket és a native generationt. A következő tesztbeli lookup
`No element` hibát adott: az alapértelmezett Finder a 0 magasra kicsúszott
fejlécet kihagyja. A megmaradó gombhoz a geometriai fixture-ben már használt
`skipOffstage:false` kell; kizárólag a teszt belső ciklushívása kapja ezt,
nem állítjuk rejtett gomb fizikai megnyomását. Az utolsó festett mintában
mode3, header0, inset270, focus=true, ugyanaz a generation12 látszik;
a geometriai hibajegyzék továbbra is üres. Appkód és küszöb nem változik.
A teljes P2/G és háromgombos mérés még nem elfogadott.

Az egysoros keresőjavítás statikus elemzése hibamentes (24,0 s), a meglévő
három közös P2/reflexió geometriai nyitás/zárás/megszakítás próba 3/3 PASS
(30 s), változatlan toleranciával. Az `aa410332…` közös teljes CI-je
(`49796437171`) is zöld: **1680/1680 teszt**, elemzés/codegen/schema24 egyezés.
Az ezt követő forrásban kizárólag a tesztbeli offstage-lookup és e mérési
napló változik. Új natív mérés kell; a végső teljes exact-SHA ci_verify kapu
az engedélyezett HUMAN workflow-ban, az aláírt build előtt fut majd le.

A végső `ff773889c9dd7c3b68126899ad1a9aaccd05ebdd` natív kontroll
(`49799295902`) **PASS**: V6, P2, Gyakorlat, háromgombos P2 és privacy kapu
mind zöld, minden geometriai hibajegyzék üres. A tényleges Android navmode
2/0, safe-bottom 24/48 dp, IME 270/294 dp. Elkészült 24 Flutter/rendszer képpár.
A külön vizuális review mind a 24 rendszerképet és 7 Flutter-párt közvetlenül
átnézte, érdemi hibát nem talált; a root további 6 rendszerképet ellenőrzött.
A saját 03-as tópart mindhárom módban megmarad, a CTA visszatér, normál
állapotban nincs külön footer-csík. Nyitott IME-nél a fekete navigációs
felület az Android billentyűzeté; bezárás után a rendszerkompozit témaszínű.
Mind a 8 normál állomásképen a safe-area határa két oldalán legfeljebb 1/255
csatornaeltérés mérhető; az alsó él is a téma színe, legfeljebb 1/255 eltéréssel.
A két teljes natív animációs MP4 dekódolása hibamentes: P2 17,124 s / 484 frame,
G 14,397 s / 417 frame. A festett geometriában P2 371, G 309, háromgombos 99 minta;
minden teljes nyitás/zárás legalább 2 különböző valós köztes insetet adott,
a megszakítás is PASS. Emulátor, nem fizikai Nothing és nem natív iOS.
A funkcionális/vizuális követelmények lezárhatók. P2-09/B3 csak a végső
exact-SHA HUMAN ci_verify, aláírás/hash és helyi/nyilvános letöltés után DONE.

### HUMAN előellenőrzés: képszolgáltató-kulcs javítása

A `49802799694` HUMAN futás a teljes ellenőrzés alatt állt meg
(`ff773889c9dd7c3b68126899ad1a9aaccd05ebdd`), **APK-építés előtt**.
1679 teszt átment; egy korábbi StationCardArt pixeltesztben a photo helyén
[182,41,215,255] jelent meg. Ez pontosan a félátlátszó kártyaárnyék és a
magenta őrháttér keveréke. A kártya 96×96-os `ResizeImage`-et rajzol, míg a
teszt egy külön kulcsú, sima `AssetImage`-re várt. A Flutter dokumentált
kulcsképzése alapján az utóbbi dekódolása nem igazolja az előbbi készültségét.

A meglévő közös képváró segéd most a tényleges `Image.image` providert várja,
és dekódolási hibánál kifejezetten elbukik. A V5 pixelteszt és a V6 két
kártyatesztje használja; minden pixelminta, tolerancia és az egy pixeles rést
előidéző negatív kontroll változatlan. Az alkalmazáskód nem változott.
A sikertelen, APK nélküli futást nem ismételjük meg ugyanazzal a foglalással.

A natív mérés valódi forrása továbbra is `ff773889c9dd7c3b68126899ad1a9aaccd05ebdd`,
futása `49799295902`. Az új build-forrással külön blob/tree-azonossági manifest
igazolja az összes production input, natív harness és annak tesztfixture-jei
azonosságát. Csak a három felsorolt milestone-teszt és dokumentáció/bizonyíték
változhat. Ez mérési tartalomazonosság, nem új SHA-n futott natív mérés és
nem APK-bájtazonosság. Az új HUMAN SHA teljes `ci_verify.sh` kapuja építés
előtt ismét lefut.

A pixel-provider javítás célzott, négy fájlos regressziója **15/15 PASS**
(52 s), a három módosított tesztfájl statikus elemzése **No issues found**
(19,4 s). A formátum és diff whitespace kapu zöld. A 2026-12-16-i felhasználói
folytatás szerint nem indítunk új natív vagy vizuális auditot: a zöld
`49799295902` valódi forrás-SHA-jával és bizonyított inputazonossággal marad
érvényben. A javított SHA-ra egyetlen HUMAN146 futás indul, változatlan teljes
CI-/pixel-/aláírási kapukkal; újabb hiba esetén nem következik vak újraindítás.

### Közös HUMAN146 átadás lezárása – 2026-12-16

Build SHA: `c026391ee0cf125225169e94327dd96c9a5d00f7`. Az egyetlen új
HUMAN futás `49808710971`, attempt1: **SUCCESS**. Teljes ci_verify: 1680/1680
PASS, statikus elemzés/codegen/schema24 zöld, építés előtt lezárva. A normál
lib/main.dart aláírt APK 430190678 bájt, helyben teljesen letöltve a
Download/fluvi mappába. SHA-256:
`a444b52f7d01fc0d35137d8b16cde2406a10aa7fc1b64f14f6b302658346ff24`.
Helyi apksigner/aapt: egyező csomag/signer, versionCode146>145, helyes beágyazott
SHA/ARM64, allowBackup=false, nincs privacy-probe. A public APK-link hitelesítés
nélkül azonos assetre/méretre/ZIP-prefixre ellenőrizve. A rövid átadási napló
a release-be feltöltve és teljes tartalmával bejelentkezés nélkül visszaolvasva.

A natív eredmény eredeti forrása ff773889… és futása 49799295902 maradt; a
buildhez mért inputazonosságot native-source-identity.json rögzíti. Új natív
vagy vizuális audit és újabb build nem indult. P2-01–09, G1–5, D1–3, T1–3,
N1–2, B1–3 **DONE**, a dokumentált fizikai Android/native iOS korlátokkal.
A záró push csak dokumentációt/bizonyítékot tartalmaz, új APK-t nem kér.
Rövid átadó: TULELOCSOMAG_2_ATADAS.md; gépi bizonyíték: evidence/tulelocsomag-v2/
delivery.json és human-metadata/.
