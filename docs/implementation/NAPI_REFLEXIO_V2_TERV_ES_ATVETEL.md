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
| Memó egyéni kijelzett címe | VoiceStore / VoiceRepository, engedélyezett tárolás esetén | hangfájl/id nem változik; nincs UI-beli I/O |
| Dísz, téma és SVG cache-kulcs | ReflectionVisual / ReflectionDawnColorMapper | közös háttér, szerepenkénti színcsere, alfa megőrzése |

Adatfolyam: UI szándék → meglévő controller/coordinator → repository → adapter.
Nincs új szerkesztő, hangmotor, draft- vagy jutalomút. A dísz a teljes
oldalsík mögött, a CTA alatt is folytonos; az írás dísz nélküli.

**Tárolási vizsgálat:** a v19 `voice_memos` tábla nem tartalmaz címet vagy
általános metaadatmezőt; a platform csak az azonosítóhoz kötött m4a-t tárolja.
Nem kerül cím a state mezőbe, stílusbeállításba vagy más feature adatába.
A felhasználónak benyújtott konkrét bővítés: v19→v20, egy nullable
`display_title` TEXT oszlop; meglévő rekord/id/fájl változatlan, null esetén
régi alapnév. A prompt külön engedélyt követel: az engedélyig ez nem készül el.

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
- [ ] T4 — `lib/core/voice/{application,data,presentation}` és
  `lib/features/reflection/presentation/voice_memos.dart`: kompakt kártya
  hárompontos menüvel, régi törlésvédelemmel és semleges SVG-dísszel.
  Címmentés csak a tárolási engedély után; explicit `renameFor(id, owner,
  title)` coordinator/repository út, tulajdonosellenőrzéssel és hibaállapottal.
- [ ] T5 — új/érintett widget-, controller-, adatmegőrzési és teljes
  architecture tesztek; célzott analyze. A
  `test/reflection/reflection_v2_session_test.dart` valódi, szintetikus SQLite
  munkamenettel ellenőrzi a lapváltást, mezőket, memóazonosságot, az explicit
  finish utáni egyetlen history elemet és a változatlan jutalom/készlet sorokat.
  Egy képi milestone: Hangulat,
  Írás/FAB, nyitott IME/paletta, memómenü, Gyakorlat és alternatív színű
  folyamatos CTA-háttér. A képeket megnyitni, eredményjegyzék, commit és push.
  **APK-workflow nem indul.** Fizikai Android IME/mikrofon csak készülékpróba.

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
| NR2-07 | prompt §2 / voice store | tartós kijelzett cím, régi alapnév, változatlan id/fájl/lejátszás | engedélyezett tárolás + újranyitás/adatmegőrzés | BLOCKED |
| NR2-08 | prompt §2 / voice UI | lejátszás, idő, semleges dísz és átnevezés/törlés menü; törlésvédelem megmarad | widget és menükép | PARTIAL |
| NR2-09 | prompt §3 / steps | 3 csík, ≥48dp cél, aktív/látogatott/üres különbözik, aktív no-op, tiltott gyakorlat jelölve | szemantika és 1→3→2→1→3 | DONE |
| NR2-10 | prompt §3 / session | ugyanaz a dátum/draft/editor/memó/válasz; gyors dupla tap, mentés/felvétel alatti őr | widget/controller és nem mai dátum | DONE |
| NR2-11 | prompt §3 / completion | lapváltás nem finish; explicit CTA jelentése, egy idővonali esemény és jutalomszabály marad | repository/history regresszió | DONE |
| NR2-12 | prompt / theme | szerepenkénti SVG csere, alfa megmarad; alternatív témában sincs CTA-törés | mapper teszt és appkép | DONE |
| NR2-13 | AGENTS / architecture | egy editor-, inset-, voice-, draft- és tokenút, UI nem végez I/O-t | határtesztek és diff | DONE |
| NR2-14 | prompt / delivery | célzott zöld tesztek/analyze, képek, ellenőrzött rész commit/push; teljes feature lezárása az NR2-07 után, APK nincs | eredményjegyzék és remote SHA | PARTIAL |

## Eredmény és nyitott engedély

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
