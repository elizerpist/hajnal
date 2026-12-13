# Napi reflexió V4 – terv és átvétel

Forrás: `HAJNAL_NAPI_REFLEXIO_V4_JAVITAS_PROMPT.md`, design commit `0581747ef51758fadee01f05fdc36863064b9c0b`. Alap: HUMAN v142, `93da73ce11786512f6ccdfbddc6f9ab6ac11123e`. Külön ág: `feat/hajnal-reflexio-v4`. Referencia: `docs/prototypes/napi-reflexio/v2/`, különösen az írás és hangmemómenü PNG; V3 fókuszrajz/állapot: `evidence/napi-reflexio-v3/title-focus.png`. A V4 felülírja a V3 gradient kártyáját. Személyes adatot nem használunk.

## Architektúrakártya

- Mai gyakorlat: PracticeStore az élő forrás; ReflectionRepository csak olvasó nézetet készít, történeti snapshotot nem frissít. A ReflectionController birtokolja a megjelenített kártyát és a kártyaazonosítóhoz kötött szerkesztési intentet. Mentés egyetlen útja ReflectionStore → ReflectionRepository → tranzakció. A korábbi snapshot ismeretlen ID-ját nem következtetjük cím/szöveg alapján.
- Felhasználó által jóváhagyott v22: reflexióhoz tartozó válasz-tábla (reflexió ID, kártya ID, mentett cím/szöveg, observation, note és noteDocument). Nincs FK a törölhető kártyára; reflexió törlésekor a válasz is törlődik. A v21 rekordokat nem írjuk át; legacy megjelenítés egyszer. Kártyaváltás nem ment és nem teljesít.
- Lejátszás: a meglévő VoicePlatform és VoiceCoordinator tulajdona, forrás/session azonosítóval címkézett valódi player frame-ekkel és betöltött időtartammal. Seek ugyanebben a portban; UI csak előnézetet és intentet kezel. A progress csak a stabil tracket frissíti. A wizard indulási kivételt kap a track tényleges hitboxára, pointer-downkor, nem utólagos visszavonást.
- Fókusz: a v142 ReflectionPage és HajnalEditorHost marad az egyetlen layout/inset-tulajdonos; egy címmező és egy Quill-editor él mindhárom variáns alatt. Csak a fejléc térfoglalása/mozgatása különbözik. Meglévő UI-preferencia út felkutatása; ha nincs, az adott íráshoz a controllerben élő választás. Közös rail ikonok egyetlen témázott indikátorral.
- Határok: UI nem végez I/O-t; repository nem függ UI-tól; egy voice session/seek mechanizmus és egy editor. Boundary-tesztek a viselkedési tesztektől külön futnak. A 800 sor feletti ReflectionPage a meglévő három lap prezentációját, fókuszát és wizard-gesztusát komponálja; a tartós állapot és az I/O a controller/store mögött marad. A közös editor, voice és IME-mechanizmust nem másolja. A mai gyakorlat összetettebb V4 megjelenítője külön prezentációs fájlba kerülhet, a controller marad az egyetlen állapottulajdonos.

## Végrehajtás és fájltulajdon

1. Követelmények, források és referenciák; reprodukáló RED teszt v142 viselkedésére; schema engedély kérése. A terv meglévő, konkrét V4 tervet hajt végre, új termékdöntés nélkül.
2. Két független delegált rész: V) `lib/core/voice/**`, voice tesztek, voice mérési bizonyíték; E) `lib/core/editor/**`, editor tesztek és ikon-kép. V kibővíti a panelt opcionális `GlobalKey? seekTrackKey`-vel, amit a gyökér a wizard hitbox-kivételéhez beköt. A reflexió saját kártyafelületét csak a compact reflection-fogyasztó kapja.
3. Gyökér: `lib/features/reflection/**`, practice tesztek, fókuszmódok, seek–wizard integráció, célzott tesztkoordináció. S külön tulajdon: `hajnal_database.dart/.g.dart`, új v22 fixture/gate és migrációs tesztek, kizárólag sémaengedély után. Addig csak vizsgálat és tesztterv. A közös fájlokat a delegált részek nem szerkesztik. Egy Flutter SDK tesztsáv fut egyszerre Ubuntu/proot alatt.
4. Integrált review, célzott tesztek és reprezentatív vizuális bizonyíték. Journal és checklist tényszerű frissítése; commit és push. Teljes végső ellenőrzés egyszer az exact-SHA jóváhagyott HUMAN workflow-ban, azután aláírás. Letölthető APK bájtjain hash/aláírás/csomag/verzió/SHA ellenőrzés, helyi letöltés és átadás. Nincs helyi teljes kör vagy APK-build.

## Elfogadási lista

| ID | Forrás | Kód | Feltétel | Igazolás | Állapot |
|---|---|---|---|---|---|
| V4-01 | prompt 1 | compact VoiceMemosPanel, téma | fedő, normál hangulatkártya-felület; többi panel megmarad | téma/widget + kép | DONE |
| V4-02 | prompt 2 | VoicePlatform/Coordinator | címkézett player pozíció és valódi duration, késő frame/failure/completion kizárva, pause helyőrző | unit + ismert hang tisztított trace | DONE |
| V4-03 | prompt 2 | track és wizard recognizer | tap/drag seek, végső cél, paused marad, semantika/0 hossz; gesztus nem lapoz | widget/unit, A→B/lock/hiba/törlés/felvétel | DONE |
| V4-04 | prompt 3 | ReflectionPage/EditorHost | 1→2→3→1; átalakuló/fix/felcsúszó ugyanazzal editorral és állapottal | widget, inset/motion/Android+iOS szimuláció, képek | DONE |
| V4-05 | prompt 3 / telefonos teszt a felhasználóé | natív IME | a fizikai bizonyíték határa külön jelölt | Android/iPhone animáció nem fizikailag elfogadott; felhasználói teszt következik | DONE |
| V4-06 | prompt 4 | közös editor | külön egy színcsík, glyph sötét csík nélkül, paletta/kijelölés marad | widget és vizuális kivágás | DONE |
| V4-07 | prompt 5 | repository/controller/UI | ma completed/null snapshot mellett élő aktív; history nyitás egyezik; nincs mellékhatás | RED→GREEN valódi SQLite + Practice UI → Dashboard → 3. oldal | DONE |
| V4-08 | prompt 5 | válaszmodell/tárolás | A/B saját tartós válasz, régi válasz külön; gyors váltás nem párosít át, legacy egyszer | unit/SQLite/widget roundtrip | DONE |
| V4-09 | prompt 5 | schema/migráció | jóváhagyott additív v22; teljes v21 fixture és régi adatok/kapcsolatok megőrzése | szintetikus nem üres v21→v22, rollback, schema gate | DONE |
| V4-10 | prompt 5 | régi nap/lezárt időszak | múlt nem köt élő PracticeStore-hoz; hiba külön retry, null draft és üres állapot helyes | unit/SQLite/widget | DONE |
| V4-11 | prompt/AGENTS | határok és regresszió | nincs extra reward/timeline; backup tiltva, lock/Ösvény/archívum érintetlen | boundary + regressziós tesztek/forrásdiff | DONE |
| V4-12 | átadás | GitHub HUMAN | pusholt kód/journal, teljes zöld exact-SHA gate, egy aláírt updateable APK, tényleges hash és letöltés | Actions, signer/package/version/SHA/APK bájtok | DONE |

A DONE szoftveres tesztet vagy a prompt által kért ellenőrzési határ dokumentálását jelöl, nem fizikai telefonos elfogadást. V4-05 teljesítése a hiány őszinte jelölése; a fizikai Android/iPhone próba továbbra is nyitott, a telefonos tesztet a felhasználó végzi. Az alábbi korábbi állapotfelvételek a jóváhagyás előtti helyzetet őrzik.

## Ellenőrzési állapot

- V4-01/06: normál fedő témakártya widget-összehasonlítása zöld; editor 21/21, előtte–utána kivágások közvetlenül ellenőrizve.
- V4-04: 320×640, 150%, Android/iOS × normál/csökkentett mozgás, ugyanaz a Quill-state és címcontroller, kijelölés/kompozíció/piszkozat/scroll; körbeválasztás és új route-controller preferenciája zöld. Három kép megnyitva és ellenőrizve. A választás app-munkameneten belül marad meg.
- V4-02/03: a session, seek és gesztus elkülönítése helyileg tesztelt; a közös voice/editor, teljes boundary és érintett reflexiós widgetregresszió 232/232 zöld. A fókusz képrögzítés nélkül is zöld. Az ismert 90 s szintetikus hang natív v142/V4 kontrollja sikerült; a telefonos ok nyitott.
- V4-07/10: v142 valós SQLite + Practice UI → Dashboard → harmadik lap RED rögzítve. Az új olvasási API 2/2 SQLite-próbája zöld és adatot nem ír; teljes UI és válasz-mentési út még nincs kész.
- V4-08/09/12: a külön kért v22-jóváhagyásra vár. Nincs production séma-/gate-módosítás vagy HUMAN foglalás/futás. A natív méréshez külön, WIP feature-commit készül; ez nem a teljes öt pont kiadási jelöltje. A v142 régi foglalását nem használjuk újra.
- V4-05: valódi Android/iPhone IME és lejátszás nem tesztelt. A prompt ezt őszintén jelölendő telefonos elfogadási határként engedi; a szoftveres képkocka nem fizikai bizonyíték.

## A kért szűk sémaengedély tárgya

Új `reflection_practice_answers` tábla: `reflection_id`, stabil `card_id`,
mentett `title`, `card_text`, `observation`, `note`, `note_document`;
összetett elsődleges kulcs `(reflection_id, card_id)`. Kizárólag a reflexióra
mutató cascade FK, nincs FK a törölhető gyakorlatkártyára. A 21→22 migráció
tranzakcióban csak ezt az üres táblát hozza létre; semmilyen régi oszlopot,
rekordot, ID-t vagy kapcsolatot nem ír át. Nem következtet régi kártya-ID-ra.
A v21 szintetikus fixture minden régi sorát/rowid-ját és a rollbacket ellenőrző
`test/reflection/reflection_practice_answer_migration_test.dart` előkészítve;
engedély nélkül a v22-re vonatkozó teszt szükségszerűen piros.

### Célzott végső helyi regresszió (schema nélkül)

Ubuntu/proot, `flutter test --no-pub --reporter expanded`: `test/voice`,
`test/editor`, a teljes `test/architecture`, valamint
`reflection_widget_test`, `reflection_swipe_test`, `reflection_v3_layout_test`,
`reflection_v2_session_test`, `reflection_v4_focus_test`,
`reflection_v4_seek_test`, `reflection_practice_view_v4_test` és
`app_lock/backup_configuration_test`: **232/232 zöld**, exit 0.
A fókuszpróbához nincs capture környezeti változó; a hangkártya két képe
betöltött valódi fonttal, külön capture opcióval készült és megnyitva ellenőrzött.
A production v21 séma/gate érintetlen. A teljes alkalmazásos kör nem zöldként
jelentett: a kötelező point-5 reprodukció és a még nem engedélyezett v22-tesztek
nem részei ennek a szűk, önálló regressziós csomagnak.

A 232-es kör utáni review külön RED próbája az A-n kezdett pointert a közös
GlobalKey-jal B-re vitte, ahol 72000 ms-os téves seek történt. A hitbox alatt
session-azonosságú subtree megszakítja a korábbi recognizert. Az ezt követő
seek/semantika, interrupt/close, reflexiós gesztushatár, history-deletion és
voice-boundary célzott kör **15/15 zöld**, exit 0. Új B-tap továbbra is működik.

A fenti javítások utáni teljes `flutter analyze --no-pub` hibamentes, exit 0.

Natív WIP-kontroll: `07cdf308b3b62c31b566a2e4fd7e8b2f57d7b78b`,
[49168278034](https://github.com/elizerpist/hajnal/actions/runs/49168278034).
A v142 jobja sikeres (16× egyező player/coordinator/render, 349→8189 ms,
90 s szintetikus hang). A candidate harness enum-`.name` hívása hibás volt;
statikus `Enum` cast javítja, appkód változtatása nélkül. A konzoltrace
kinyerése exact-SHA/header/pass feltételekkel ellenőrzött; a nemüres fájlnak
látszó `run-as` hibaszöveg nem bizonyíték. A valid/hiányzó pass/eltérő SHA/üres
napló négy önellenőrzése zöld. Ezt a harnesshibát a következő kontroll lezárta; az alkalmazáskód változatlan.

### A sémafüggetlen kör lezárása

A [49169869877 candidate kontroll](https://github.com/elizerpist/hajnal/actions/runs/49169869877)
**zöld** a `8f4c7a3dbae315f0ad828de7050ebda86724060a` forráson. A letöltött,
ellenőrzött trace 16 mintában 349→8189 ms: player/coordinator/render eltérés
0 ms, visszaugrás nincs. Szüneteltetett seek 27000 ms, nem indít lejátszást;
resume 27573 ms. A v142 kontroll már korábban ugyancsak zöld volt. Ezek
Android API35/x86_64 emulátoros eredmények; a telefonos ok nyitott.

V4-01/02/03/04/06 szoftveresen DONE. V4-07/10/11 PARTIAL, V4-08/09/12
BLOCKED: az 5. pont A/B tartós válaszait, teljes UI-ját, migrációját és az
APK-t a külön v22-jóváhagyás nélkül nem tekintjük késznek. A mai tiszta
olvasás 2/2 SQLite-próbája már zöld; a kötelező valódi appút RED→GREEN
lezárása még hátravan. A v21 schema/gate és minden régi adat változatlan.
Fizikai Android/iPhone IME és lejátszás nem tesztelt; ez nem állított elfogadás.

## V22 jóváhagyás és folytatás

A felhasználó a külön feltett sémaengedély-kérésre „y, addig ne állj meg még nincs apk” választ adott. Ez engedélyezi a fent részletezett szűk, additív v21→v22 migrációt. V4-08/09 engedélyezése lezárt; implementáció és ellenőrzés folyamatban. A korábbi BLOCKED státuszok a jóváhagyás előtti állapotot dokumentálják.

Az ötödik pont hatóköre: ReflectionStore modell/port, repository, controller és harmadik lap; a meglévő DraftSaver a kártyához kötött válaszok egyetlen rendezett mentési mechanizmusa is. A repo finish és afterVoiceDeletion tartalomvizsgálata az új válaszokat is számolja; a History továbbra is egy befejezett reflexióeseményt nyit ugyanarra a wizardra. Új jutalmazási út nem készül. A régi snapshot-frissítést elváró próbák új, tiszta élő olvasást és változatlan legacy sort ellenőriznek. A sémaág és a tesztek független fájltulajdonnal párhuzamosak; a runtime/UI bekötést a gyökér végzi.

### Jóváhagyott migráció ellenőrzése

A v22 migráció és módosított fixture-/verziópróbák **61/61 zöldek** (Ubuntu/proot, exit 0). Ebből az új v21→v22 csomag 3/3: minden régi tábla minden sora/rowid-ja és sémaobjektuma változatlan, A/B válasz tartós roundtrip és törlési kapcsolatok, létrehozás utáni hiba teljes rollbackkel. A v21 fixture és pubspec/lock érintetlen. A generált kód nagyobb diffjét a Drift osztály-átrendezése és az új reverse relation magyarázza: 184 korábbi osztályból 179 byte-azonos, 5 a szükséges adatbázis-/manager-/kapcsolatfrissítés, nincs eltűnő osztály; 7 új válasz-osztály. A 37 régi SQL-sémamondat byte-azonos, pontosan egy új CREATE TABLE.

Az új A/B SQLite-adattárolási és reflection-boundary próbák első futása **6/6 zöld**. A hiányzó írási út előtti assert RED és a korábban rögzített v142 valódi appút RED megmarad a reprodukció bizonyítékaként; a `hajnal-v4-answer-red.log` elnevezésű későbbi log már az elkészült API zöld futását tartalmazza.

### Point-5 integráció lezárása

- A kötelező v142 RED valódi appút javítva GREEN: Practice UI → Dashboard → harmadik oldal, első/draft/completed-null-snapshot állapotban. A mai ID-s előzménynyitás és a történeti sor teljes változatlansága is ellenőrzött.
- A teljes érintett reflexiós + architekturális + history-deletion + backup-csomag első integrált köre 164 zöldet és két tesztbeállítási hibát adott. A mai üres próbában explicit élő, üres fixture kellett. Az új szerkesztési tesztben a lapozási animációt tévesen `tester.runAsync` zónában indítottuk; a meglévő SQLite-widgetpróbák szerinti widget-zónás indítás + külön I/O-várás és a tényleges PageView-oldal ellenőrzése javítja. A tartalmi állítások és a viewport megmaradtak.
- Az érintett widget-/állapotpróbák utóköre 12 zöld; az editor A→B→A formázott megjegyzése és az újranyitott SQLite-ba mentett pontos kártyakötés további 1/1 zöld. A próbát nem skipeltük, a tap hit-test feltételt nem gyengítettük. Az új query-hiba/újrapróbálás, valódi üres és legacy-egyszer megjelenítés is zöld.
- A két `evidence/napi-reflexio-v4/practice/` nézetkép közvetlenül megnyitva ellenőrizve. Nem fizikai telefonos kép és nem személyes mentés. A felső három fókuszvariáns, hangkártya és glyph-kivágás korábbi bizonyítékai változatlanul érvényesek.
- V4-01–11 szoftveres teljesítése/telefonos határjelölése kész. V4-12 a kiadás természetes, commit utáni lépése: teljes végső exact-SHA HUMAN gate, majd egy aláírt APK és a letöltött bájtok ellenőrzése. Implementációs pontot a build nem helyettesít.

A végső teljes `flutter analyze --no-pub` hibamentes, exit 0 (58,9 s); a formázás és a diff whitespace-ellenőrzése tiszta. A korábbi három zárójelezési lint és egy felesleges tesztimport javítása működést nem módosít. A végleges alkalmazáscommit és ez a journal a HUMAN teljes ellenőrzése/aláírása előtt kerül pushra.

## HUMAN v143 átadás lezárva

Alkalmazáscommit: `6867e394ae2876dc176b9f26981b2ffa19af6f09`. Az egyetlen
[49174625801 HUMAN futás](https://github.com/elizerpist/hajnal/actions/runs/49174625801)
teljesen zöld; teljes elemzés, **1510/1510 teszt**, codegen és v22 schema gate
az aláírás előtt. Foglalás: ugyanez a SHA és run, attempt 1.

Az exact-SHA APK a `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_6867e394ae28.apk`
fájlba letöltve, 429180592 bájt. A tényleges bájtok SHA-256-a
`244e316d1dbd8f2ddb615c650828bc1c8c8370f3315bbb0af2523451221e9dd4`,
egyezik mindkét kiadási jegyzékkel. APK Signature Scheme v2 hiteles, egyetlen
4096 bites RSA aláíró, azonos a v142-vel; `hu.elizerpist.hajnal`, versionCode
143, manifestben a teljes source SHA és `allowBackup=false`. A közvetlen
aláírt letöltés HTTP 200 és pontosan egyező bájthossz. Részletes, nem titkos
ellenőrzési jegyzék: `evidence/napi-reflexio-v4/delivery.json`.

A build után csak artifact-azonosságot/letölthetőséget ellenőriztünk és az
átadási tényeket rögzítettük. Ez a lezáró commit kizárólag dokumentáció és
átadási bizonyíték; alkalmazáskódot nem változtat, új APK-kört nem indít.
Minden V4 szoftveres és átadási pont DONE. A fizikai Android/iPhone IME és
telefonos hangteszt továbbra sem végzett; az eredeti telefonos visszaugrás
oka nyitott. A telefonos elfogadást a felhasználó végzi.
