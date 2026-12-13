# Napi reflexió v2 — terv, architektúra és átvétel

## Jóváhagyott forrás és határ

A felhasználó végrehajtásra jóváhagyott terve:
`docs/implementation/HAJNAL_NAPI_REFLEXIO_V2_JAVITAS_PROMPT.md`, teljes szöveg.
Feature-alap: `8df7a6b77fdf436b2875baceca757df9eeb8482a`,
`design/hajnal-napi-reflexio-v2`; implementált appalap:
`f82d738f2eb478a9fca5553800119003e2c8e736`.
Feature ág: `feat/hajnal-napi-reflexio-v2`.

Mind az öt jóváhagyott PNG közvetlenül megnyitva:
`docs/prototypes/napi-reflexio/v2/Hajnal-Reflexio-01-hangulat.png`,
`Hajnal-Reflexio-02-iras.png`, `Hajnal-Reflexio-03-iras-paletta.png`,
`Hajnal-Reflexio-04-hangmemo-menu.png`, `Hajnal-Reflexio-05-gyakorlat.png`.
A `SVG_PALETTA.md` és mindkét új SVG a megvalósítás bemenete.
A PNG elrendezési referencia; nincs pixelpontos vagy ismételt golden-kör.

## Architektúrakártya

| Állapot / mechanizmus | Egyetlen gazda / írási út | Változtatás |
|---|---|---|
| Dátum, formázott szöveg, mood, gyakorlatválasz, jegyzet, completion | ReflectionStore / meglévő ReflectionRepository | mentés és explicit finish változatlan |
| Aktív és korábban látogatott lap; műveletzár | ReflectionController | közvetlen lépésváltás, felvétel/mentés alatti őr |
| Dokumentum, kijelölés, fókusz | meglévő HajnalEditorController példányok | lapváltáskor megőrzött editorok |
| IME-geometria, rail és palettacél | közös HajnalEditorHost / _EditorRail | opt-in billentyűzetes mód; más editorok alapmódja marad |
| Felvétel, lejátszás, hiba, törlés | meglévő VoiceCoordinator → VoiceStore / platform | külön FAB, ugyanaz a hangút |
| Memó egyéni kijelzett címe | VoiceStore / VoiceRepository, nullable display_title | hangfájl/id nem változik; nincs UI-beli I/O |
| Dísz, téma és SVG cache-kulcs | ReflectionVisual / ReflectionDawnColorMapper | közös háttér, szerepenkénti színcsere, alfa megőrzése |

Adatfolyam: UI szándék → meglévő controller/coordinator → repository → adapter.
Nincs új szerkesztő, hangmotor, draft- vagy jutalomút. A dísz a teljes
oldalsík mögött, a CTA alatt is folytonos; az írás dísz nélküli.

**Tárolási vizsgálat:** a v19 `voice_memos` tábla nem tartalmaz címet vagy
általános metaadatmezőt; a platform csak az azonosítóhoz kötött m4a-t tárolja.
Nem kerül cím a state mezőbe, stílusbeállításba vagy más feature adatába.
A felhasználónak benyújtott konkrét bővítés: v19→v20, egy nullable
`display_title` TEXT oszlop; meglévő rekord/id/fájl változatlan, null esetén
régi alapnév. A prompt szerinti külön engedélyt a felhasználó `y` válasza megadta;
a jóváhagyott bővítés a folytatási terv része.

## Végrehajtási terv

- [x] T1 — `test/architecture/reflection_layout_boundary_test.dart` és
  új `test/reflection/reflection_v2_test.dart`: v2 elrendezés, 48dp csíktap,
  közös tulajdonosok és tiltott függőségek regressziója; először piros futás.
- [x] T2 — `lib/core/editor/presentation/hajnal_editor.dart`,
  `test/editor/reflection_rail_test.dart`: `HajnalEditorHost(keyboardOnlyRail:
  true)` opt-in. IME nélkül nincs rail; IME-vel közvetlen ikonok és külön,
  felette nyíló vízszintesen görgethető palettasor. Meglévő formázás és
  Quill-controller marad; más fogyasztók default viselkedését teszt védi.
- [x] T3 — `lib/features/reflection/application/reflection_controller.dart`,
  `presentation/reflection_page.dart`, `lib/core/artwork/reflection_dawn.dart`,
  `lib/core/theme/reflection_visual.dart`: őrzött `move(delta)` és látogatott
  lapok; 3 elérhető/címkézett szegmens, aktív tap no-op; megtartott editorok;
  alul CTA, külön FAB; közös teljes síkú háttér és témázott alfa. Szűk,
  IME-vel csökkentett magasságban a teljes oldal görgethető; a paletta/rail
  helye kötött. A legalább `440 × textScaler.scale(1)` magas alsó panel
  olvasható editort és elérhető teljes gombokat tart meg, nincs levágás vagy
  betűskála-csökkentés. Normál magasságban kitölti a fennmaradó nézetet.
- [x] T4 — `lib/core/voice/{application,data,presentation}` és
  `lib/features/reflection/presentation/voice_memos.dart`: kompakt kártya
  hárompontos menüvel, régi törlésvédelemmel és semleges SVG-dísszel.
  Címmentés csak a tárolási engedély után; explicit `renameFor(id, owner,
  title)` coordinator/repository út, tulajdonosellenőrzéssel és hibaállapottal.
- [x] T5 — új/érintett widget-, controller-, adatmegőrzési és teljes
  architecture tesztek; célzott analyze. A
  `test/reflection/reflection_v2_session_test.dart` valódi, szintetikus SQLite
  munkamenettel ellenőrzi a lapváltást, mezőket, memóazonosságot, az explicit
  finish utáni egyetlen history elemet és a változatlan jutalom/készlet sorokat.
  Egy képi milestone: Hangulat,
  Írás/FAB, nyitott IME/paletta, memómenü, Gyakorlat és alternatív színű
  folyamatos CTA-háttér. A képeket megnyitni, eredményjegyzék, commit és push.
  A későbbi kifejezett APK-kérés alapján a HUMAN útvonal is része az átadásnak.
  Fizikai Android IME/mikrofon csak készülékpróba.

T2 és T3 többnyire független, pontos fájlhatárral; T2 delegálható, az
integráció egy gazdánál marad. Egy időben csak egy Ubuntu Flutter/Dart művelet
futhat; a fő agent koordinálja a piros/zöld futásokat. T4 tárolási része az
engedélytől függ. A térkép, appzár, onboarding és személyes mentés kívül esik.

## Elfogadási checklist

| ID | Forrás / terület | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| NR2-01 | user / git | pontos 8df7a6b7 alap, új feature ág, öt PNG megnyitva | git és közvetlen képmegtekintés | DONE |
| NR2-02 | prompt §1 / backdrop | ugyanaz az SVG Hangulat/Gyakorlat mögött, CTA mögé folytonos, nincs fehér alsó panel | szerkezeti/widget és appkép | DONE |
| NR2-03 | prompt §1 / CTA | íróoldal keret/dísz nélkül, dátum felül, CTA és kihagyás alul | geometria, normál/keskeny appkép | DONE |
| NR2-04 | prompt §2 / editor | rail csak IME mellett, közvetlen ikonok, nincs Aa/mikrofon | widget; más editorok regressziója | DONE |
| NR2-05 | prompt §2 / palette | rail feletti szín/kiemelés paletta, kb. 10 négyzet, aktív és elérhető címkék, vízszintes scroll | fókusz/kijelölés, geometria, IME-close | DONE |
| NR2-06 | prompt §1–2 / FAB | külön akadálymentes mikrofon/Stop; nem fedi a kurzort, kártyát vagy vezérlőt | 320×640/150%/IME, hosszú szöveg, hanghiba | DONE |
| NR2-07 | prompt §2 / voice store | tartós kijelzett cím, régi alapnév, változatlan id/fájl/lejátszás | engedélyezett tárolás + újranyitás/adatmegőrzés | DONE |
| NR2-08 | prompt §2 / voice UI | lejátszás, idő, semleges dísz és átnevezés/törlés menü; törlésvédelem megmarad | widget és menükép | DONE |
| NR2-09 | prompt §3 / steps | 3 csík, ≥48dp cél, aktív/látogatott/üres különbözik, aktív no-op, tiltott gyakorlat jelölve | szemantika és 1→3→2→1→3 | DONE |
| NR2-10 | prompt §3 / session | ugyanaz a dátum/draft/editor/memó/válasz; gyors dupla tap, mentés/felvétel alatti őr | widget/controller és nem mai dátum | DONE |
| NR2-11 | prompt §3 / completion | lapváltás nem finish; explicit CTA jelentése, egy idővonali esemény és jutalomszabály marad | repository/history regresszió | DONE |
| NR2-12 | prompt / theme | szerepenkénti SVG csere, alfa megmarad; alternatív témában sincs CTA-törés | mapper teszt és appkép | DONE |
| NR2-13 | AGENTS / architecture | egy editor-, inset-, voice-, draft- és tokenút, UI nem végez I/O-t | határtesztek és diff | DONE |
| NR2-14 | prompt + későbbi APK-kérés / delivery | célzott zöld tesztek/analyze, képek, commit/push és HUMAN átadás | eredményjegyzék, remote SHA és kiadási bizonylat | DONE |

## Korábbi részátadás — 72431c0b (történeti állapot)

- A releváns reflexió/editor/hang regresszió, két témateszt és a teljes
  architecture könyvtár: **199/199 zöld**, normál CI-beállításokkal,
  képrögzítési környezeti változó nélkül (2 perc 43 másodperc).
- A célzott analyze 13 fájl/könyvtár célponton: **No issues found**.
  A két kapcsos zárójel és a konkrét fejléc-context `mounted` ellenőrzésének
  javítása után az érintett három reflexió-tesztfájl: **17/17 zöld**.
- A végső alkalmazáskódon a teljes `test/architecture` külön is
  **74/74 zöld** (1 perc 39 másodperc).
- A képrögzítő teszt az alsó kihagyási műveletig görgetett palettás állapotban
  is hit-testeli a CTA-t, FAB-ot és kihagyást, és őrzi a fókuszt/kijelölést.
  Ugyanez a teszt normál CI-ben képrögzítés nélkül is **1/1 zöld**.
- A hét reprezentatív widgetképet a megadott öt PNG-vel összevetettük.
  A tesztrenderelő alapértelmezett `debugDisableShadows` fekete elevációs
  kontúrja a Flutter forrásában azonosítva; a képrögzítési mód valódi árnyékot
  rajzol, majd visszaállítja a tesztalapbeállítást. Ez nem app-layout javítás
  vagy pixelhangolás. A végleges hét képet is közvetlenül megnyitottuk: nincs
  fekete debug-kontúr, mindkét témában folytonos a CTA-háttér, a palettás
  állapotban a teljes alsó műveletsor elérhető. A képrögzítés **1/1 zöld**,
  a végső képrögzítő teszt külön analyze-ja is tiszta. A rövid jegyzék:
  `evidence/napi-reflexio-v2/README.md`.

**NR2-07 BLOCKED; NR2-08 és NR2-14 PARTIAL.** A v19 táblában nincs címmező.
A hárompontos menü/törlés működik, de az éles reflexióadapterben az
Átnevezés tiltott, amíg nincs engedélyezett tartós címírás. A megosztott
átnevező dialógus callback-tesztje nem teljesíti a tartós átnevezés/újranyitás
követelményét. Az engedélykérésre nincs válasz; a várakozás nem engedély.

A feature teljes átvétele a cím tárolásának engedélyét vagy kifejezett
felhasználói halasztását várja. Az elkészült és ellenőrzött, önálló felületi és
navigációs rész külön feature-commitba kerül, a nyitott követelménnyel együtt;
ez nem minősül a tartós átnevezés felhasználó által jóváhagyott elhagyásának.
A push csak a `feat/hajnal-napi-reflexio-v2` ágat érinti, a HUMAN refet nem.
**APK-workflow nem indul; a teljes v2 funkció nem kész.**
Személyes mentéshez nem történt hozzáférés; a megőrzési próbák szintetikus
mentéseket használnak. Fizikai Android IME- és mikrofoneredmény nincs.

## Folytatási engedély és terv — 2026-12-13

A felhasználó a konkrét `voice_memos.display_title` nullable TEXT mezőre,
v19→v20 adatmegőrző migrációra adott kérdésre igennel válaszolt (`y`), és
külön kérte: addig folytassuk, amíg nincs APK. Ez feloldja az NR2-07
engedélyblokkját és engedélyezi a meglévő HUMAN útvonal egyetlen teszt-APK-ját.
A korábbi BLOCKED/PARTIAL megállapítások a 72431c0b állapotára vonatkoznak.

A meglévő architektúrakártya érvényes: címírás csak
ReflectionController → VoiceCoordinator → VoiceStore → VoiceRepository →
Drift útvonalon. A nullable cím része a meglévő immutable VoiceMemo modellnek;
a kártya ugyanabból a figyelt memófolyamból renderel. Nincs fájlátnevezés,
UI-beli I/O, másodlagos címtár vagy új hangmotor. A repository tulajdonost,
kész állapotot és nem üres, trimelt címet ellenőriz; a meglévő műveletzár
sorosítja az átnevezést, a hibát a coordinator/controller jelzi.

- [x] T6 — root: a meglévő voice store/model/coordinator, reflection adapter és
  Drift v20 kiegészítése; előbb boundary- és viselkedési tesztek. Szintetikus,
  nem üres v19 snapshotból az összes régi sor/rowid/kapcsolat megőrzése,
  null címek, átnevezés utáni újranyitás, rossz tulajdonos/üres cím elutasítása,
  rollback; nincs személyes mentés. A jelenlegi sémát ellenőrző tesztvárakozások
  és a CI dump-kapu v20-ra követése, a történeti v19 fixture-ek megőrzésével.
- [x] T7 — független, csak olvasó kiadási audit: engedélyezett ref, aktuális
  foglalások/futások, legutóbbi versionCode és a pontos SHA draftfeltételei.
  Külön agent végezheti, forrásmódosítás, SDK vagy workflow-indítás nélkül.
- [x] T8 — root: célzott teszt/analyze és az érintett menü/cím végállapot képe;
  checklist és eredményjegyzék, commit/push. A végleges pontos jelöltön a
  jóváhagyott GitHub HUMAN workflow teljes ellenőrzése egyszer, utána aláírás.
  Ugyanaz a csomag/aláíró, az utolsónál nagyobb versionCode. Letölthető APK
  azonosság/aláírás/csomag/verzió/build SHA és SHA-256 ellenőrzése, mentés
  `/storage/emulated/0/Download/fluvi` alá, közvetlen linkkel átadás.

T6 kód/adatútja szorosan összefügg, inline marad. T7 független, csak olvasó
vizsgálata párhuzamosítható. Egyszerre egy Ubuntu Flutter/Dart művelet fut.
A teljes helyi CI-t nem duplázzuk: a végső teljes kaput a HUMAN workflow futtatja.

| ID | Forrás / terület | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| NR2-15 | legutóbbi user / migráció | kizárólag nullable cím + v20, régi adat/id/fájl megmarad | v19 szintetikus upgrade/rollback és diff | DONE |
| NR2-16 | legutóbbi user / HUMAN | pontos végleges SHA, kötelező teljes kapu, egy aláírt rátelepíthető normál lib/main.dart APK | jóváhagyott workflow és letöltött bájtok | DONE |
| NR2-17 | AGENTS / átadás | helyi Download/fluvi APK, közvetlen link, build SHA és APK SHA-256 | letöltés/hash/aláíró/csomag/versionCode | DONE |

## Engedélyezett címmentés — végső helyi ellenőrzés

Az NR2-07/08/15 teljesült. A szintetikus, nem üres v19 mentés a változatlan
`drift_schema_v19.json` eredeti sémájával készült, nem személyes mentés.
Frissítéskor minden régi tábla minden eredeti oszlopa, rowid-ja és sora,
a kapcsolatok, triggerek és indexek megmaradnak. Csak a nullable TEXT cím
adódik hozzá. Az előidézett migrációs hiba a v19 verziót és adatokat hagyja
meg. A v20 séma összehasonlítása és a generált Dart diffje csak a címmezőt
mutatja; a történeti v19 fájl nem változott.

A repository-újranyitás tartós címet, azonos memó-id/tulajdonost/időtartamot
és változatlan szintetikus m4a-bájtokat igazol. Hibás tulajdonos, függő memó
és üres cím elutasítva; törlés továbbra is a régi cleanup-utat használja.
A controller draftot flushol, nem fejez be; mentés/felvétel közben nincs
párhuzamos átnevezés/lapváltás. A sikeres és hibás írás felszabadítja a
műveletzárat; a bezárás megvárja a folyamatban lévő címírást. A kártya és a
dialógus az aktuális címet mutatja, null esetén a régi számozott alapnevet.

A 259 próbás célzott regressziós csomagból 258 elsőre zöld volt. Az egyetlen
bukás az AST-határteszt volt: a helyi `rename` callback nevét fájlműveletnek
vette. A callback `onRename` nevet kapott, a határteszt változatlan maradt.
Ezután a teljes architecture-csomag és a memómenü **80/80 zöld**.
Az integrált, valódi SQLite-os menüpróba 320×640/150% mellett átnevez,
remountol, újranyit és ugyanazt a memót játssza le. A widgetteszt a Drift
stream-cache takarítását is lefuttatja a mesterséges órán DB-close előtt.
A hibajelzés külön widgetpróbában ellenőrzött. Célzott analyze 14 célponton:
**No issues found**. A teljes helyi CI nem futott újra; a teljes végső kapu
az új pontos SHA HUMAN workflow-jának feladata.

A kiadási audit az engedélyezett `feat/osveny-render-refactor` refet,
a korábbi f82d738f v139 foglalását és a következő biztonságos v140 verziót
ellenőrizte. Új jelölt kell; a régi SHA nem indul újra. NR2-14/16/17 csak a
push és a ténylegesen letöltött, aláírás/csomag/verzió/SHA szerint ellenőrzött
APK után zárható le. Fizikai mikrofon/billentyűzet próbát a felhasználó végez.

A végső képrögzítés **1/1 zöld**; mind a hét appkép közvetlenül megnyitva
az öt jóváhagyott referenciával együtt. A 02/03/04 képen saját memócím és
aktív Átnevezés látszik; a 03-as képen az IME helye szimulált, a teljes alsó
művelet elérhető. Mindkét témában folytonos a CTA mögötti háttér. Nincs új
pixelhangolási kör. Az implementációs tételek (NR2-01…13 és 15) DONE;
csak a push/build/letöltés átadási bizonyítéka vár a HUMAN folyamatra.

## Lezárt HUMAN átadás — 2026-12-13

Minden NR2 tétel DONE. Alkalmazáscommit: `5387bcb48b7d8f0d941b2d12cbaec375441365e0`.
A [49112384167 futás](https://github.com/elizerpist/hajnal/actions/runs/49112384167) attempt1:
a teljes kötelező kapu (1429 zöld Flutter-teszt, analyze, formázás, export,
release/DST, codegen és v20 sémadiff), majd az aláírás/azonosság/stage sikeres.
Egyetlen új HUMAN APK készült, versionCode140, azonos csomag és aláíró.
A telefon Download/fluvi mappájába ténylegesen letöltött fájl 428787084
bájt; SHA-256: `a51e3499b6a8d643b876048357ad40268709f816d4fb9e38458155197abe5f86`.
Az apksigner, az aapt csomag/verzió és manifest-buildSHA ellenőrzése sikeres;
a hash a GitHub asset és mindkét buildmetaadat értékével egyezik.
[Átadási jegyzék](../../evidence/napi-reflexio-v2/HUMAN_V140_RECEIPT.md).
A korábbi PARTIAL/BLOCKED sorok kizárólag a megjelölt korábbi állapot története.
A telefonos mikrofon/IME elfogadás továbbra is a tulajdonos feladata.
