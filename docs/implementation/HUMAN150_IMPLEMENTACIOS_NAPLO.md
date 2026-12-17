# HUMAN149 utáni javítások és Mentés V1 – terv és elfogadás

**Aktuális állapot: átadva, HUMAN150 a telefonon, hash/aláírás ellenőrizve.**
A lentebbi bejegyzések időrendi előzmények; a végleges [átadás itt olvasható](HUMAN150_ATADAS.md).

Kezdés: 2026-12-17 13:29 UTC. Aktív/megtartott ág:
`feat/hajnal-tulelocsomag-v2`, helyi és távoli alap:
`91b9c3f7c602b8cb98485e66abbfd5278e568614`.
HUMAN149 csak összehasonlítás: `ac4f3fa23b132a3e1f03e0bf089521799a7926be`.
Nincs reset, dokumentációs ágra váltás vagy korábbi helyi evidence törlés.

Végrehajtásra jóváhagyott forrás: [rögzített teljes prompt](https://github.com/elizerpist/hajnal/blob/a2017cde51523a7c7bdfc0a1c854d94020dd623e/docs/implementation/HAJNAL_HUMAN149_MENTES_ES_FINOMITAS_IMPLEMENTACIOS_PROMPT.md).
A teljes csere termékdöntése jóváhagyott; az architektúrakártyán a még nyitott
biztonsági döntések külön szerepelnek. Új részleges/régi APK nem átadás.

## Referenciák és végrehajtási mód

AGENTS, Ponytail, structuring-apps és architecture-checklist átolvasva.
A részletes alkalmazásspecifikáció teljesen újraolvasva, Flutter-spec §13–13.2.
Közvetlenül megnyitva mind a hét PNG a `docs/references/source-of-truth/`
mappából: logo, onboarding, designnkovetelmenyek, checkin_visszaeses_panik,
haladas_naptar_stat, eszkozok_12lepes_naplo, sponzor_profil_beallitasok.
HTML: `html-prototypes/app-shell/index.html` history/calendar, practice,
reflection/survival és settings meglévő komponensei. A prompt felülírja a régi
navigációt és a négy kategóriagombos gyakorlat-editort; a vizuális tokenek maradnak.
A mentésnél a prompt teljes képernyősorrendje az önálló elfogadott referencia.

A writing-plans és subagent-driven-development munkamenete arányosan:
három többnyire független felületi tulajdonhatár párhuzamosan; root integráció,
mentés, közös SDK-ellenőrzés és commit. Nincs agentenkénti SDK/build/CI.
A közös fájloknak előre kijelölt egyetlen szerkesztője van. A mentés
adatfolyama összefüggő, rootnál marad; nem osztjuk szét ugyanazt a helyreállítást.

## Elfogadási mátrix

| ID | Forrás / fájl és közös mechanizmus | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| T1 | prompt / history_timeline, calendar scroll policy | egységes rugózás stretch és végső üres viewport nélkül, index fix | rövid/hosszú lista, két vég, jump/fling, állandó kártyaköz | DONE |
| T2 | prompt / history_page/calendar + közös month_navigation | valódi időszakhatár minden navigáción és napválasztáson, filterfüggetlen | decemberi aktív + többéves lezárt, időszakváltás | DONE |
| T3 | prompt / history_page stat surface/clip | a festett lekerekített alsó él is animálva csukódik | köztes/final frame + gyors vissza/reduce motion | DONE |
| T4 | prompt / history controller/module stream/deletion owner | inaktív stat tile rejtett; pontos DB rejtett darabszám törlés előtt, más adat megmarad | két valódi eldobható időszak, modul toggle, cancel/confirm | DONE |
| F1 | prompt / shared starter row + reflection page | egysoros középre, kétsoros és balra igazítás megmarad | fókuszált widget/geometria | DONE |
| F2 | prompt / practice_snapshot_surface + reflection page | hosszú szöveg saját függőleges scroll, utolsó sor elérhető, vízszintes pager szabad | rövid/hosszú widget + gesztus | DONE |
| F3 | prompt / reflection controller/rules/repository + page | nem alkalmaztam: nincs editor/publikált inaktív piszkozat; alkalmaztam: nem üres válasz kötelező minden save úton | controller/repo/widget, történeti ID és napi slot invariáns | DONE |
| F4 | prompt / dashboard practice preview | közös kis spacing cím és teljes idézet között | widget + reprezentatív kép | DONE |
| F5 | prompt / practice_manager top preview | tényleges tartalmi ellipszises kivonat, fix kártyamagasság | rövid/hosszú cím és tartalom widget | DONE |
| F6 | prompt / practice_editor + meglévő card/asset/shared starter | dokumentumcím, egy inline kérdés, következő/bezár, négy régi kérdés; input és identitás változatlan | két referenciaállapot, keskeny/IME, save és legacy regresszió | DONE |
| P1 | prompt / shared pager/editor gesture + reflection/survival controllers | ujj alatti szomszéd, közös drag/settle, nincs I/O-ra váró régi oldal/pending csík; editor swipe kivételekkel, döntés/piszkozat megőrzés | késleltetett írás, cancel/error, pozitív/negatív gesztus, rövid vizuális próba | DONE |
| B1 | prompt / backup controller/page + settings/onboarding/app lock | teljes export/import UX és üres készülék restore; cél zármódja és onboarding-választása megmarad, mentési PIN kötelező | widget + szintetikus áttekintő kép | DONE |
| B2 | prompt / BackupService + DB/media/settings/platform adapters | konzisztens hordozható snapshot, cache/fixture/secrets/staging kizárva, relatív fájlok | tényleges DB és médiainventár, szintetikus round-trip | DONE |
| B3 | prompt/spec13.1 / library crypto container | hitelesített titkosítás, korlátos KDF/erőforrás, teljes integritás, private staging/takarítás | könyvtári vektor, manipuláció/rossz PIN/csonkolás, KDF mérés | DONE |
| B4 | prompt/spec13.2 / RestoreCoordinator + startup recovery | ellenőrzött staging, device-key encrypted rollback, tartós idempotens váltás, ép régi vagy új állapot | helyhiány/write/open/kill pontok és újraindítás szintetikus gyökéren | DONE |
| B5 | prompt / backup native-independent fixture + platform adapter smoke | Android/iOS gyökerek, teljes csere kétszer, owner/byte/settings/lock invariánsok; hibasor | célzott unit/integration és rendelkezésre álló platform smoke | DONE |
| ARC | AGENTS / meglévő + backup boundary suite | egy állapotgazda/írási út, nincs UI workflow vagy duplikált swipe engine | boundary tesztek implementáció előtt, teljes suite a közös kapuban | DONE |
| R1 | user / jóváhagyott HUMAN workflow | végleges közös SHA, teljes CI, normál aláírt rátelepíthető egy APK, ellenőrzött letöltés | Actions, metadata, signer, teljes helyi hash/link/napló | DONE |

## Tulajdonosi és architektúrakártya – javítások

- History: HistoryController olvasási és kijelölési állapot; OnboardingStore a
  modulok forrása; HistoryDeletionCoordinator/Repository az egyetlen törlési út.
  A megerősítés DB-ből kap pontos időszakhoz kötött leírást, nem UI-számlálást.
  A CalendarMonthNavigation és meglévő calendar scroll behavior újrahasználat.
- Practice: PracticeController/Repository őrzi a kártya ID/cím/tartalom/motívumot.
  A starter kizárólag helyi támpont; a semleges sor komponens a reflexióval közös.
- Pager: a meglévő reflexiós PageView minimális közös prezentációs shellje;
  controller/repository ír, a drag/preview nem publikál. Egy élő editor és recorder.
- Reflexiós answer: ReflectionController és Repository a validált mentési út;
  a UI ugyanazt a szabályt jeleníti meg, nem egy második domain validátort hoz létre.

## Munkacsomagok és fájlhatárok

1. History T1–T4: `lib/features/history/**`, saját history és boundary tesztek.
   Az app wiringhoz szükséges szerződést rootnak adja; `hajnal_app.dart` rooté.
   Előbb regressziós/boundary esetek, majd gyökérok szerinti egy implementáció.
2. Practice F4–F6: `lib/features/practice/presentation/**`, dashboard practice
   preview, új semleges starter row `lib/core/editor/presentation/starter_question_row.dart`,
   saját practice/dashboard és boundary tesztek. A reflection page-et nem módosítja.
3. Pager P1: `reflection_page.dart` pager/gesture, `survival_v2_page.dart`,
   `survival_controller.dart`, szükséges közös editor/pager core és panic tesztek.
   A reflection F1–F3 bekötést root ezután végzi. Starter fájl a 2. csomagé.
4. Root: backup B1–B5 és nyitott biztonsági kártya; app/platform/dependencies
   egyetlen szerkesztő; F1–F3 a pager integráció után. Közös diff-review, egy
   összevont célzott ellenőrzés/vizuális kör, szükség esetén kötegelt korrekció.

- [x] Javítások integrációja és külön fix commit; nincs köztes APK.
- [x] Mentés adatcore/container/recovery külön reviewzható commitokban.
- [x] Mentés UI/platform/boot integráció és célzott adatbiztonsági bizonyítás.
- [x] Elfogadás újraolvasás, végleges HUMAN kiadási futás és ellenőrzött letöltés; a tényleges kapuhibák és javításaik lent szerepelnek.

A mentés B1–B4 konkrét csomag-, crypto-, tárolási/rollback és recovery döntései
az adatgazdák feltárása után, alkalmazáskód írása előtt kerülnek ide. A teljes
csere már jóváhagyott. A prompt által kért nyitott biztonsági döntést külön
jóváhagyási kérdés követi, közben az önálló javítások haladnak.

## Mentés V1 architektúrakártya – konkrét jóváhagyási alap

### Csomag és kriptográfia

V1 `.hajnalbak`: minimális, nem személyes nyílt fejléc (magic/formátum,
Argon2id1.3 algoritmusazonosító, 64 MiB memória, 3 művelet, 16 bájt véletlen só,
64 KiB streamblokk); ezt a titkosított tartalom elején azonos hitelesített
másolat követi. A személyes manifest és valamennyi fájlnév/bájt titkosított.
A fejlécet szigorú V1 fix paraméterkészlethez kötjük; drágább/idegen KDF-profilt
még kulcsszármaztatás előtt elutasítunk. Kulcs32 bájt, libsodium Argon2id
párhuzamosság1 a könyvtári API szerint (nem az RFC másik, p4 profiljának állítása).
Legalább6 számjegyes, vezető nullát is őrző mentési PIN; hosszabb PIN ajánlott.

Konkrét, a rögzített SDK-val ellenőrzött könyvtár: `sodium 4.0.2+1` (libsodium Dart-kötés,
Android/iOS/Linux native build hook, minimum Dart3.11). A 4.1.5+1 minimum
Dart3.14 követelménye miatt kizárt. A Flutter3.41.4/Dart3.11.1 alatti teljes
alkalmazás-függőségfeloldás és a natív végrehajtási elővizsgálat is sikeres
(részletek és korlátok lent). A csomag **könyvtári** XChaCha20-Poly1305
secretstream chunked API-ja kötelező final taggel. Nincs saját kriptográfia,
nonce-számítás vagy titkosítási chunk-protokoll. A nehéz műveletek worker
isolate-ban, secure key lifecycle-lel futnak; mobil ARM64 környezetben a
64 MiB-os tényleges KDF-mérést rögzítjük, Android/iOS APK-mérést nem színlelünk.
A könyvtári chunk wire formatot rögzített, szintetikus platformközi vektor védi.

A hitelesítés teljes sikeréig kizárólag private munkafájl keletkezhet; a
manifest/fájlok feldolgozása csak a teljes secretstream/final tag után indul.
A belső adatcsomag korlátos JSON manifest + sorrendben következő nyers fájlok,
mérettel és SHA-256-tal; nincs ZIP-dekóder vagy dekompressziós bomba.
Manifest legfeljebb2 MiB, legfeljebb10000 fájl, csomag legfeljebb4 GiB,
egy fájl legfeljebb1 GiB; a valós szabad hely külön, konzervatív kapu.
Kizárólag normalizált engedélyezett relatív út, pontos byte count/EOF és SHA;
dupla út, symlink, traversal, extra/hiányzó fájl mindig hiba.

Elsődleges könyvtári források:
[Secretstream](https://libsodium.gitbook.io/doc/secret-key_cryptography/secretstream),
[rögzített csomag és natív API](https://pub.dev/packages/sodium/versions/4.0.2%2B1),
[SDK-követelmények](https://pub.dev/packages/sodium/versions),
[Flutter kiadási jegyzék](https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json).
A 4.0.2+1 letöltött forrásának API-ja közvetlenül átolvasva; nem a latest
dokumentációból feltételezett metódushívásokra épül a próba.

### Adat- és fájlinventár, egyetlen írási út

`AppServices` az aktív DB/controller/media/lock/style tulajdonos.
`BackupController → BackupService/RestoreCoordinator → BackupSnapshotRepository,
BackupContainer, BackupFileAdapter, BackupKeyStore`; a UI csak állapot és szándék.
A platformadapteré a SAF/UIDocumentPicker, kapacitás, OS-backupból kizárt
private munkagyökér és tartós fájlszinkron; nincs hálózati adapter.
A jelenlegi DB a `getApplicationSupportDirectory()/hajnal.sqlite`, a tényleges
saját fájlok `voice/<memoId>.m4a` és hivatkozott `artwork/artwork-*.img`.
A hordozható beállítások a DB-ben vannak, nincs második settings-írási út.

Exportálható táblák: recovery_periods, artwork_overrides, onboarding_profiles,
sponsor_contacts/availability/backup_contacts/appointments/topics,
onboarding_drafts, style_settings, survival_sessions/notes, practice_cards,
daily_reflections, reflection_practice_answers, practice_entries, meetings,
meeting_occurrences/attendances/memories, ready voice_memos,
water_inventory/tiles/game/milestones/rewards. A saját fájlok kizárólag a
pillanatkép hivatkozásaiból, a média owner/FK és pontos méret szerint jönnek.

Kizárt: készülékes lock_settings credential slot/verifier/retry, secure-store,
artwork/platform cache, voice_staging, nem-ready/cleanup hangok, diagnostika,
.history-scroll-fixture marker és a -20250101 tesztidőszak függő rekordjai.
A hordozható snapshotban semleges off lock-sor van; törlés/redakció után új
VACUUM szünteti meg a felszabadult SQLite-oldalakon maradó régi slotot is.
A rollback ezzel szemben a teljes **eredeti helyi** generáció, lock-sorral együtt.

Snapshot: a root kiüríti a normál UI-t egy semleges folyamatnézetre, draineli a
tracked route teardownokat, bezárja AppServices összes adatíróját/rögzítőjét és
DB-kapcsolatát; csak ezután SQLite `VACUUM INTO` és immutable médiafájl-másolás.
Nem élő WAL-fájl másolása. Aktív rögzítés mellett nincs félkész export.
A munkafolyamat root-élettartamú, a normál HajnalApp/LockGate szolgáltatások
újranyitása után is ugyanazt az állapotot mutatja. Semleges csere közben nincs
jegyzettartalom; natív capture/Recents-védelem és a meglévő app lock megmarad.

### Csere, rollback és recovery állapotgép

V1 továbbra is egy aktív adatállomány, teljes csere. A staged új DB és média
integritás-, séma-, FK-, owner-, ready-file- és settings-ellenőrzése előzetes.
Régebbi támogatott sémát csak stagelt másolaton a meglévő migrátor nyithat meg;
ismeretlen újabb formátum/séma tiltott. A preview csak időpont és darabszám.

A megerősített commit előtt ismét quiesce és állapot-/helyellenőrzés. A jelenlegi
DB+fájl+settings generációból a fenti hitelesített stream ugyanazzal a készülékhez
kötött, SecureLockStore adapterben külön néven őrzött véletlen256bites kulccsal
készít egyetlen rollbacket. Nem a mentési PIN, és nem hordozható export.
Még csere előtt visszafejtjük/ellenőrizzük, hogy valóban olvasható; ennek vagy a
kapacitásnak a hibája esetén az aktív állományhoz nem nyúlunk.

Tartós, idempotens váltási napló (fájl+szülőkönyvtár sync):
`staged → rollback-verified → prepared → files-replaced → reopened-valid → complete`.
Hiba/újraindítás: `prepared/files-replaced → recovered → teljes AppServices-reopen → complete`;
a `recovered` fázis és az encrypted rollback a teljes újranyitásig megmarad.
Az első destruktív művelet előtt prepared napló és ellenőrzött encrypted rollback
már tartós. Bármely köztes fázisban az induláskori recovery előbb az ép régi
állapotot állítja vissza; csak utána nyithat a normál AppServices. A külön
DB/média-átnevezéseket nem nevezzük atominak. A visszagörgetés maga is
megismételhető megszakítás után. Hiányzó/hibás rollback vagy kulcs esetén
fail-closed hiba, nincs normál vegyes állapotú megnyitás és nincs bizonyítéktörlés.

Megőrzési döntés: **egyetlen ideiglenes előző generáció**, automatikus törlés
csak sikeres újranyitás + valamennyi invariáns után. Hiba esetén a rollbacket és
naplót megőrizzük a recovery befejezéséig. Siker/hiba/cancel/start után csak a
saját munkagyökér ismert átmeneti fájljai takaríthatók. Készülékes reset ezt az
új tulajdonosi állapotot is törli, így nem hozhat vissza szándékosan törölt adatot.

A felhasználó 2026-12-17-i pontosítása felülírja a korábbi kártya kötelező új
alkalmazás-PIN feltételezését. Meglévő készüléken a cél teljes beállított zármódja
és SecureStore slotja marad, az off mód is. Új telefonon a jelenlegi onboarding opcionális alkalmazászár-viselkedése marad
(alapból off, a meglévő Alkalmazászár beállításokban változtatható); nem kerül be
kötelező új PIN-lépés. Az import a cél off/PIN/biometrikus módját őrzi meg.
A mentési PIN mindig kötelező, de nem lesz alkalmazás-PIN; a forrás zár/PIN-verifier,
biometria vagy platformkulcs nem utazik a csomaggal. A hordozható modul- és
tartalmi beállítások importja nem írhatja felül a cél készülékbiztonsági döntését.

### Kötelező bizonyítás és commit-határok

A crypto/container és rollback döntések jóváhagyása után: előbb fail-closed
boundary + szintetikus adatbiztonsági tesztek, majd külön backup adatcore és
UI/platform/boot commitok. Root kezeli az app lifecycle és dependency módosítást.
A fő round-trip két fiktív platformgyökérrel: aktív+lezárt, draft/ready audio
bájtok+owner, kártya/aktív állapot, rejtett moduladatok, settings és céllock.
Teljes csere kétszer, régi céladat nem marad és nincs duplikáció. Hibapontok:
rossz PIN, manipuláció/csonkolás/verzió, hiányzó ready, kapacitás, cancel-before,
kill a csere minden naplófázisában és reopen hiba. Nem személyes adat és nem a
felhasználó valós DB-je a tesztanyag. Fizikai iOS picker, natív telefonköltözés
és Nothing érzet külön, őszintén jelzett platformkorlát marad, ha nincs futtató.


## Integrációs ellenőrzés – folyamatban

A felületi és swipe-csomag implementálva, még nem kiadott és nem kész átadás.
A fókuszált boundary/viselkedési tesztek az implementáció előtt készültek,
a futtatásuk szándékosan a közös ellenőrzési körben történik; külön megfigyelt
red/green TDD-futást nem állítunk.

Az első helyi `flutter analyze --no-pub` 215,5 másodperc után hét jelzést adott:
öt `use_of_void_result` a pager arrow-callback/cascade precedenciája miatt,
egy HistoryStore → HistoryPeriodSummaryReader típusillesztés, egy if-blokk lint.
Egy kötegben javítva: block callback, pontos capability cast, if-blokk.
A practice/reflection integráció csak olvasó review-ja emellett hosszú címnél
elfogyó kártyatörzs-területet talált; scrollText módban két sor + ellipszis és
hosszú címmel futó utolsó-sor/gesztus eset került be. A P1 külön forrásreview-ja
nem talált további fontos hibát; ez nem helyettesít futtatott tesztet.

Az összevont helyi tesztparancs Ubuntu/proot alatt: history, practice, panic,
reflection, dashboard, editor, teljes architecture és post148 onboarding calendar,
concurrency2. A meglévő opt-in capture hookok csak új `evidence/human150/`
célra írnak; nincs új harness és korábbi evidence felülírás. Az első kör és az összegyűjtött korrekció eredménye lent szerepel; a végállapotok képei közvetlenül ellenőrizve.

B1–B5 jelenlegi blokkja: a fenti konkrét crypto/container, rollback kulcs és
megőrzés/recovery architektúrakártyára feltett jóváhagyási kérdés még válaszra vár.
A prompt záró bekezdése a még nyitott biztonsági döntésre kéri a repó kapuját;
`.agents/skills/structuring-apps/SKILL.md`: “For a non-trivial feature, present
the card and obtain approval before implementation.” A teljes csere már
jóváhagyott termékdöntését nem kérdezzük újra. A mentéshez még nem írtunk
alkalmazáskódot. Nincs elindított CI/APK, részleges csomag nem kiadás.


### Az első összevont UI-kör eredménye

`ui-targeted.log`: 19:17 tesztidő, **527 pass / 12 fail**, exit1.
A teljes history/practice/panic/reflection/dashboard/editor + architecture és
célzott onboarding naptár együtt futott. A hibás esetek nem kerülnek megkerülésre:

- öt korábbi felületi elvárás még a prompt által lecserélt applied kérdésszöveget keresi;
- a naptárgomb finder RawTooltipot adott vissza az IconButton helyett;
- a belső scroll végén 0 helyett 2,27e-13 lebegőpontos maradék volt;
- a pager unit a szomszéd közepére igazított feliratát kereste a látható
  oldalszegély helyett (419,5 koordináta egy részben már látszó oldalon);
- a fix preview címkéje 220×320/3× szövegnél túl sok sorba törik: valódi regresszió;
- a bővebb törlési figyelmeztetés nem görgethető dialogtörzse túlcsordult;
  a korrekció app-fonttal és nagyított szöveggel is ellenőrzi;
- a késleltetett checkpoint melletti pánik visszalapozás oka még nyitott,
  egyetlen célzott diagnosztika méri a megtartott seek hitbox geometriáját;
- a dependency-graph elkapta a controllerből továbbexportált domain szabályt.
  A hibatípus az alkalmazási szerződésbe kerül, a domain implementáció nem jut
  a UI-ba; nincs allowlist-gyengítés.

A V1-adatcore-hoz nem készült kód, az architektúrakártya jóváhagyása még függőben.


### Egy kötegelt korrekció, mért P1 gyökérok

A külön `pager-diagnostic.log` ugyanazt a hibát reprodukálta, alkalmazáskód
változtatása nélkül. `P1_DIAG`: station=smallStep, page=2.0, blocked=false,
érintés(206,189), a megtartott seek mérete252×48, lokális pont(0,0), a globális
transzformáció determinánsa **0**. Így a képernyőn kívüli, megtartott RenderBox
minden érintést seeknek vett. Ez nem SVG-betöltési feltételezés.

A két feature korábbi azonos hitbox-algoritmusa most a közös WritingPager
geometriai ellenőrzésében él; nem invertálható transzformáció nem hitbox.
A feature-adapterek csak az aktuális íróoldal seekjét adják neki. Normál seek,
kijelölés és rendszerperem negatív kontrolljai megmaradnak, új rövid közös teszt
igazolja a belső/külső pontot és a nulla transzformációt. A diagnosztikai print
eltávolítva. A teszt teardown a feloldott blokkoló Future-öket pumpolja a zárás előtt.

Ugyanebben a korrekcióban: scrollable törlésdialog, app-fontos1×/1,8× teljes
figyelmeztetés/cancel; pontos IconButton finder; egysoros preview-felirat; a
lecserélt wizard kérdésszöveg elvárásai; a teljes festett szomszéd-oldal határa a
középre helyezett felirat helyett; lebegőpontos pontosságú scroll-vég ellenőrzés.
A PracticeAnswerRequired az alkalmazási store-szerződés része, nincs domain
reexport a controllerből. Egyetlen architektúra-engedélylista sem lett bővítve
a tiltás megkerülésére.

A meglévő practice capture két végállapota most valódi meglévő kártya szerkesztése
(Mentés/Mégsem), és a fixture előre betölti a tényleges saját motívum képét is;
a kérdés forgatása így nem keverhető össze képfájl-betöltési versennyel.
A célzott korrekciós kör csak a hibás/érintett teszteket, F3 adatbiztonsági
eseteket, reflexiós swipe-ot és a teljes boundary suite-ot ismétli; nem teljes
új UI-mátrix vagy új CI. Utána friss statikus elemzés következik.


### Lezárt UI-ellenőrzés és diff-review

Az egy kötegelt korrekció utáni friss teljes statikus elemzés: **No issues found**,
104,4 másodperc, exit0 (`evidence/human150/final-analyze.log`).
A célzott korrekciós tesztcsomag: **173/173 pass**, 5:18, exit0
(`evidence/human150/final-targeted.log`); benne a teljes architecture suite.
Az első összevont kör többi, nem módosult sikeres tesztjét nem futtattuk újra.
A korrekció első indítása egy hiányzó narrowed-import miatt fordításnál megállt;
a pontos hibát megőriztük `correction-compile-stop.log` alatt, javítva, nincs skip.

Közvetlenül megnyitott végállapotok: a festett statisztika-csukódás köztes képe,
idővonal/naptár/nyitott statisztika, dashboard idézet és manager-kivonat,
a meglévő gyakorlat szerkesztése kérdéssel és anélkül, valamint a P1 ujj alatti
szomszéd és késleltetett írás melletti végállapota. A fájlok csak a jelen csomag
`evidence/human150/{history,practice,pager}/` könyvtáraiban vannak.
Fizikai Nothing-gesztusérzetet és készülékes IME-futtatást nem állítunk.

A diffben ellenőrizve az összes production hívó és a módosított boundary-elvárás:
egy közös pager/hitbox, egy starter-sor, egy applied-completion szabály; nincs DB
sémaváltozás, FullPageWritingShell-, capture- vagy appváltó-védelem módosítás.
A history preview ugyanazt a meeting-időszak tulajdonosi feloldást olvassa, mint
a tényleges törlés. A completed gyakorlat érvényes szövegét üres autosave nem
írhatja felül. A régi legacy pánik-lépéskezelés változatlan.
A terminálnaplók bizonyítékmásolatában csak a sorvégi whitespace normalizált;
az eredeti nyers napló a munkamenet cache-ében marad.
`git diff --check` zöld. T1–T4/F1–F6/P1 a felsorolt bizonyítékokkal DONE;
a teljes kiadás továbbra sem kész: B1–B5 és a közös kiadási kapu hátravan.

### Felhasználói SDK- és zárpontosítás

A `3c1fe1c4` tervcommitban megadott `sodium 4.1.5+1` téves választás volt:
a csomag minimuma Dart3.14, a workflow rögzített Flutter3.41.4 SDK-ja Dart3.11.1.
A natív elővizsgálat külön cache-projektben, az alkalmazás teljes eredeti
pubspec/lock készletével történik, SDK-frissítés és production dependency-módosítás
nélkül. Nem készül emiatt külön aláírt build. Az app-zár fent javított döntése
közvetlen felhasználói előírás, nem további jóváhagyásra váró kérdés.


A felületi csomag commitja és pusholt forrása:
`7a1be5e1178ea4c7714f340dc0e700d1da46d6ca`
(`fix: refine history practice and shared writing navigation`).
A távoli napló visszaolvasva ugyanerről a teljes SHA-ról. A forráság maradt
`feat/hajnal-tulelocsomag-v2`; a buildet indító vezérlőágra nem történt push,
workflow dispatch sem történt. A prompt egyetlen végső közös APK-t kér,
ezért az önálló fix commit után nincs részleges APK.


### SDK/native elővizsgálat eredménye és a javított kártya

A sodium4.1.5+1 ténylegesen nem oldható fel a rögzített Dart3.11.1 SDK-val,
a csomag saját pubspecje minimum3.14-et ír. A **sodium4.0.2+1** az eredeti
alkalmazás összes dependency-jével feloldódott, `flutter pub get` exit0.
A saját csomag-build hookja által fordított **libsodium1.0.21** natív műveletei
is sikeresek (`dart run`,exit0), nem a telepített rendszerkönyvtárral helyettesítve.

Argon2id13:64MiB,3ops,p1,32B kulcs,16B só; független natív referencia egyezik;
**egy deriválás432ms** Ubuntu/proot ARM64 alatt. A200003 bájtos könyvtári
secretstream round-trip pontos. A vezető nullát elvesztő rossz PIN, manipuláció,
bájtcsonkolás és teljes final-tag blokk elhagyása mind elutasítva. Worker isolate
és secure-key disposal a próba része. Ez nem Android/iOS APK-futtatás és nem a
még meg nem írt teljes mentés konténerének vagy helyreállításának bizonyítása.

Bizonyíték és reprodukció: `evidence/human150/sdk-preflight/README.md`,
metaadatok, teljes lock-delta, feloldási/natív naplók és a szintetikus próba forrása.
Nincs SDK-frissítés, production dependency-módosítás vagy külön aláírt build.
A hooks/code_assets/objective_c szükséges korábbi verziói is látszanak a deltában;
az összes közös függőség kötelező végső CI-je továbbra is hátravan.

A korábbi jóváhagyási kérdés a 4.1.5+1 és kötelező friss app-PIN miatt már nem
érvényes kártyára mutatott. A javított kártya fent az SDK-val ténylegesen próbált
4.0.2+1 verziót és a felhasználó zárválasztást megőrző előírását tartalmazza.
A zárszabályt és SDK-rögzítést nem kérjük újra. Jóváhagyásra a még nyitott
crypto/container + készülékkulcsos egygenerációs rollback/recovery döntéscsomag
marad, a rögzített prompt és a repo kifejezett architektúrakapuja szerint.


## Folytatás a felhasználó APK-kérésére

A javított, pusholt kártya bemutatása után a felhasználó kifejezetten kérte a
folytatást a telefonra letöltött APK-ig. Ennek alapján a bemutatott javított
tervvel folytatjuk; a korábbi jóváhagyási várakozás lezárva, nincs új kérdés.
B1–B5 most NOT DONE, implementáció következik. A legújabb zár- és SDK-előírás
kötelező, nem változik. A már igazolt UI-commit megmarad.

A független mentési adat-/adapterrétegek előre rögzített határai:
- crypto: `data/backup_archive.dart` (+ saját format helpers, crypto tesztek),
  `SodiumBackupArchive implements BackupArchive`;
- snapshot: `data/backup_snapshot_repository.dart` (+ saját SQLite-validátor,
  tesztek), `SqliteBackupSnapshotRepository(Directory root) implements BackupSnapshots`;
- platform: `data/native_backup_files.dart` és saját Android/iOS backup adapter,
  `ChannelBackupFiles implements BackupFiles`; a capture-védelmet nem érinti;
- root: alkalmazási portok, BackupService tartós recovery/rollback, vezérlő és UI,
  app lifecycle/settings/onboarding bekötés, boundary, közös ellenőrzés és kiadás.
A fenti feladatok külön fájlokat birtokolnak, a szerződés a
`application/backup_ports.dart`; agentek nem indítanak saját SDK/CI/build kört.
A `backup_boundary_test.dart` a production szerződések előtt készült.


### Mentés V1 integráció és első közös statikus ellenőrzés

A felhasználó folytatási utasítása után a jóváhagyási várakozás lezárva;
az alkalmazáskód megvalósítása ugyanazon az ágon folytatódott. A mentés
adatcore/container, snapshot-validátor és natív dokumentumadapter fájlhatárok
szerint készültek; a root integrálta a helyreállítást és az alkalmazás életciklusát.

Az első statikus elemzés exit1, 107 jelzés: két gyökérokú fordítási hiba
(`SodiumSumoInit.init()` FutureOr eredményéből hiányzó await, két külön
SurvivalSession import névütközése), továbbá const/override/if-blokk lint.
Ezek javítása egy kötegben, nem a kapu gyengítésével történik.

A tesztfutás natív buildjét helyi toolchain-hiba miatt megállítottuk: a Flutter
Linux/arm64 hook input.json a Termux clang/llvm-ar/ld.lld útvonalát kapta,
a tényleges cc1 triple `aarch64-unknown-linux-android30` volt. Ez nem apphiba
és nem érvényes Linux natív teszteredmény. Ubuntu clang/llvm/lld telepítve,
a tesztparancs PATH-ja kizárólag Ubuntu útvonalakat tartalmaz; ellenőrzött
compiler target `aarch64-unknown-linux-gnu`. Flutter/Dart verzió nem változott,
helyi APK-fordítás nem történt.

A kódreview korrigálta a korai rollback-takarítást és a hiba utáni UI-visszaengedést.
A tartós újraindítási teszt valós SQLite-, média-, sodium- és fájlnaplóval
minden állapotból új service-példányt nyit. A cél külön secure-store kulcsa és
valós LockRepository olvasása is része a kétszeri teljes csere bizonyításának.
A reset az OS backupból kizárt munkagyökeret és a külön rollbackkulcsot is törli.


### V1 konténer pontos lemezformátum

Minden egész big-endian. A fix fejléc 48 bájt: offset0 `HAJNALB1` (8),
8: u16 verzió1; 10: u8 mód (1=PIN,2=készülékkulcs); 11: u8 KDF
(1=Argon2id13,0=készülék); 12: u32 ops3/0; 16: u32 memória67108864/0;
20: u32 párhuzamosság1/0; 24: u32 blokk65536; 28: véletlen só16;
44: u32 rezervált0. Pontosan a két fix profil engedélyezett, tágabb felső
paramétertartomány nincs. A PIN6..64 ASCII számjegy, a vezető nullák maradnak.

Ezután a sodium4.0.2+1 változatlan secretstream chunked wire formatja jön:
24 bájt könyvtári streamfejléc, 65536+17 bájtos teljes ciphertextblokkok és
kötelező final taggel záró rövid blokk (pontos oszthatóságnál üres+17).
A plaintext: fejléc hitelesített másolata48 + manifesthossz u32 + UTF-8 JSON
+ a manifest sorrendjében a nyers fájlok. A manifest pontos mezői:
version,createdAt(UTC),schemaVersion,counts,totalBytes,portable,files;
fájlmezők path,size,sha256. Korlát: manifest2MiB, fájlszám10000,
egy fájl1GiB, összes adat4GiB; a natív dokumentumhatár legfeljebb4GiB fájlt enged.
Teljes stream/final hitelesítés előtt nincs JSON-olvasás vagy kicsomagolás.
A könyvtári C wire-vektor és független Argon2id-vektor tesztben rögzített.

Az ADB-lista üres; nincs elérhető fizikai Android tesztkapcsolat és nincs iOS
futtató. Ezért natív fájlválasztó fizikai smoke nem állítható. A két natív adapter
forrás/boundary és MethodChannel szerződésvizsgálatot kap, Android-fordítás a
jóváhagyott végső HUMAN workflow része. A platformközi adatpróba külön
szintetikus Android/iOS gyökereken fut, nem valódi telefonköltöztetés állítása.


### Mentés: összevont kör, korrekció és végső forrásellenőrzés

Az első összevont backup + teljes architecture + app/reset/onboarding/dashboard
kör: **249 pass / 9 fail**, 09:57 tesztidő (a hideg natív build/asset-előkészítés
külön, a tesztidőn kívül). A piros eseteket nem hagytuk ki:

- egy tesztsegéd sync callbackjébe került await; async javítás;
- cancel után új job készül: az elvárás a régi job helyett a tényleges új journal ID-ját ellenőrzi;
- a 8 valódi DB-cserét, illetve a 2 titkosított teljes cserét végző összetett eset
  elérte a 30s alapidőt. Csak e két eset kapott 2 perces felső korlátot;
- az új natív csatorna és a konkrét adat/crypto adapterek pontos gazdalistája
  bekerült a meglévő boundary suite-ba. Nincs általános folder-kivétel;
- a typed kompozíciós factory és a SecretStore-port hívása különbözik a File
  létrehozásától/törlésétől; a teszt továbbra is elkapja a File műveleteit;
- a snapshot worker kizárólag VACUUM INTO másolatából redaktálhat, INSERT/UPDATE
  nem került át a rendes Gyakorlat-bejegyzés gazdájából;
- a közös immutable style_roles szerződés engedélyezett, UI adat/IO/domain-engine nem.

Három külön regresszió **megfigyelt piros** állapota:
`backup-correction-before.log` 0 pass/3 fail: ellenőrzés közbeni cancel még previewt
publikált volna; a helyi fixture-marker elveszett; a worker másolta a sémaállandókat.
Javítás: controllernél csak átmeneti megszakítási szándék, az aktuális read-only
művelet után service.cancel takarít; a folyamatjelzésnél is kérhető Mégsem.
PIN mezőnél IME személyre szabott tanulás tiltva. Újranyitáskor a backupoldal
ismét a két kezdőkártyával indul.

A cél lokális zárállapota **és a már létező fixture-suppression marker** a
normalizált stagingbe kerül (`keepTargetLocalState`). Ez nem tartalmi merge;
a teljes forrásadat cserélődik, és az export nem szállít mintafejezetet/markert.
Így a változatlan HUMAN buildflag nem hozza vissza import után a tesztfejezetet.
Az integrációs fixture cél-workspace-e az iOS valós topológiáját is modellezi:
az Application Support aktív gyökere alatt van, külön saját könyvtárban.

Közös metaadatgazda: hajnal_database.dart séma25 és voice-cleanup trigger;
HistoryScrollFixture periodId/markerName. Az SQL és verzió **értéke változatlan**,
csak közvetlen újrahasználat történt; nincs új migráció vagy táblamódosítás.

A korrigált backup + teljes architecture kör: **176 pass / 2 fail**, 08:17.
Az összes backupeset (köztük a két összetett csere) lefutott; a két piros régi
boundary szó szerint `schemaVersion => 25` szöveget keresett. A két szerződés
most a közös konstansra delegálást ellenőrzi, a külön backup boundary a konstans
25 értékét is. Az utána elindult statikus elemzést a következő ismert sémahiány
javítása miatt megszakítottuk; **nem számít zöld eredménynek**, az exitkódtól függetlenül.

További, ténylegesen pirossal igazolt adatbiztonsági eset:
`schema-normalization-before.log` 0/1: eltávolított one_active_period index
után a validálás még átengedte volna a fájlt, és második aktív időszak írható
lett volna. A meglévő, lemezen épülő canonical ellenőrzőmásolatot ezért a
validátor teljes, app által meghatározott sémával készíti elő (indexek,
CHECK/FK és saját trigger). A staging repository az összes sor-, típus-, FK-,
settings-, owner- és médiaellenőrzés után ezt másolja a **privát staging DB-re**.
Az aktív DB validateCurrent ága csak olvas; ezt külön boundary védi.
Az eredeti ID/reláció és sqlite_sequence high-water megmarad, így a következő
ID sem használhat fel korábban kiosztott számot. A DB-méretet a preview/export
manifest előtt az elkészült fájlból korrigáljuk, és a staged fájlt szinkronizáljuk.
Nincs új parser, mérőharness vagy élő adatokon végzett sémajavítás.

A végső célzott kör: teljes test/backup + érintett dependency/practice/backup
boundaryk + a két séma-getter szerződés; utána friss flutter analyze.
A korábban zöld, változatlan app/reset/onboarding/dashboard és többi boundary
bizonyítása megmarad, és a végső kötelező CI minden tesztet újra lefuttat.
B1–B5 addig PARTIAL, R1 NOT DONE. Köztes APK továbbra sincs.

## HUMAN150 kiadás előtti átvétel és egyetlen diff-review

2026-12-17: a már futó végső célzott kör **84/84 PASS, exit0, 03:29**;
a sorban utána futó statikus elemzés **No issues found, exit0, 162.5s**.
A változatlan kódon ezt a csomagot nem indítottuk újra. A green logok a
`evidence/human150/backup/backup-final-{targeted,analyze}.log` fájlokban vannak.
A workflow teljes kapuja előtt nincs külön teljes helyi regresszió.

Ponytail/structuring-apps szerinti összefüggő review: BackupService az egyetlen
folyamatgazda; az adatadapter a privát staginget írja. Az import véglegesítés
előtt teljes secretstream/final hitelesítés, manifest/path/hash/DB/FK/owner és
médiaolvashatóság-ellenőrzés történik. A staging canonical DB az app eredeti
séma25 indexeit/CHECK-jeit/triggereit és ID high-water értékét tartja.
Az aktív DB validateCurrent ága olvasási út. Az összes aktív író bezárása után
ellenőrzött, külön készülékkulccsal titkosított rollback készül; a tartós napló
és rollback csak teljes újranyitás után törlődik. A megszakítás read-only
ellenőrzés után takarít, nem cserél adatot. A ready média méret/owner és tényleges
bájtellenőrzést kap; nincs forrás-abszolút út a hordozható csomagban.
A cél lock_settings sora és secure-store titka megmarad, mode0 is megengedett;
a mentési PIN ettől függetlenül kötelező. Capture/Recents védelem nem gyengült.
A review nem talált további igazolt kiadási hibát, ezért nincs új kódjavítás
vagy új tesztkör.

B1–B5 és ARC a fent hivatkozott forrás/unit/widget/szintetikus bizonyítás szerint
DONE. A B5 platformkorlátja változatlan: fizikai Android/iOS picker és valódi
készülékes export/import nem futott. A felhasználó legújabb utasítása szerint
ezt külön jelezzük; ez nem állítható igazoltnak, és nem új kiadási előfeltétel.
Android natív fordítás, teljes CI, aláírás és letöltés R1-ben még NOT DONE.
Nincs jóváhagyási várakozás; a felhasználó kifejezetten kérte a közös HUMAN150
kiadását. Következő: a két mentési commit együttes push, a pontos végső SHA
engedélyezett manual HUMAN workflow-ja verzió150-nel, majd ellenőrzött letöltés.

### Első kiadási futás: kizárólag formátumhiba

[50108016978](https://github.com/elizerpist/hajnal/actions/runs/50108016978),
forrás `d7add88d3d8ff043c81f0d501098e293fe230a93`, job154497213967.
Az SDK/lockfile és a Python kiadási/export/natív szabálykontrollok zöldek.
A kötelező formatter egy fájlt jelölt: `test/architecture/backup_boundary_test.dart`.
A canonical-copy elvárás egyetlen sora nem kapta meg a Dart formatter sortörését;
a kapu exit1, 2026-12-17 17:03:13 UTC. Flutter tesztek és APK-fordítás még nem
indultak ebben a futásban. Helyi célzott javítás a rögzített SDK-val: egy fájl
formázva, második format-check **0 changed, exit0**. A diff csak sortörés és
ugyanazon expect hívás trailing commája; nincs tesztgyengítés vagy alkalmazás-,
natív-, függőség- vagy sémaváltozás. A 84/84 bizonyítás nem lett újrafuttatva.
A javított commit új exact-SHA futást kap, ugyanazzal a teljes kiadási kapuval.

### Második futás: zöld tesztek, schema CLI fájlnév-inferencia

[50109257431](https://github.com/elizerpist/hajnal/actions/runs/50109257431),
forrás `e6595424182f51827a6e0038602921c63ff78ef1`, job154501518030.
Formázás775 fájl/0 változás, statikus elemzés0jelzés/28.3s, **1887/1887 Flutter
PASS, 10:44**; build_runner lefutott, a generált DB-kódban nem volt eltérés.
A sémadump a könyvtárból automatikus fájlnév-képzésnél állt meg:
`Target is a directory and the schema version could not be read from the database class`.
A drift_dev2.30.0 DumpSchemaCommand a getter közös konstansra delegálását nem
oldja fel a verzió-inferenciánál. A kiadási script most a CLI által támogatott
explicit `drift_schema_v25.json` célfájlt adja. Az eredeti teljes schema writer
és v25 referencia-diff változatlan. A konstans25 és getter-delegálás szerződését
a meglévő backup/alkony/daily boundary tesztek is ellenőrzik; nincs séma- vagy
verzióellenőrzés kihagyása.

Kompakt tulajdonosi kapu: egyetlen gazda `scripts/ci_verify.sh`, a meglévő
Drift schema writer újrahasználata; nincs alkalmazás-, natív-, függőség-,
séma- vagy tesztfeltétel-változás. Célzott helyi bizonyítás a rögzített SDK-val:
explicit sémadump + v25 referenciával diff **exit0/eltérés nélkül**;
`WorkflowBoundaryTest.test_normal_gate_keeps_shared_build_and_draft_owners`
**1/1 PASS**, git diff --check zöld. Log: schema-filename-check.log.
Nincs új teljes helyi regresszió, tesztgyengítés vagy mérőharness. A változatlan
alkalmazáskód teljes teszteredményének eredeti SHA-ja fent szerepel; az új
pontos kiadási SHA a változatlan teljes workflow-kaput kapja.

### Harmadik futás: teljes kapu zöld, Android public API fordítási hiba

[50114457898](https://github.com/elizerpist/hajnal/actions/runs/50114457898),
forrás `d33fc58de161b17a53cc0dcd1fafebb37c6ee6e2`, job154519839943.
A teljes kapu PASS: statikus elemzés0jelzés/29.7s, **1887/1887 Flutter PASS,
09:47**, build_runner/generált DB-kód és teljes v25 sémadiff eltérés nélkül.
A sémadump javítása ténylegesen átment; aláírt fordítás17:45:54 UTC-től.
A Kotlin-fordító két `Unresolved reference O_DIRECTORY` hibát jelzett
BackupFiles.kt199/206 sorokon, `:app:compileProfileKotlin`, exit1, 17:48:03UTC.
Ez alkalmazáskód API-kompatibilitási hiba volt; kész APK még nincs.

Kompakt gazda: `BackupFiles.sync`, az egyetlen natív syncPath-adapter.
Az SDK36 tényleges android.jar OsConstants API-ja javap-pal ellenőrizve:
O_DIRECTORY nem publikus, O_NOFOLLOW/O_NONBLOCK/S_ISDIR/S_ISREG elérhető.
A megnyitás publikus O_RDONLY|O_NOFOLLOW|O_NONBLOCK flaget kap; a megnyitott
fájl vagy könyvtár típusellenőrzése és fsync-je megmarad. A parent descriptor
külön S_ISDIR ellenőrzést kap fsync előtt. Nincs symlink-, tartóssági vagy
capture-védelem gyengítés, nincs új numerikus platformkonstans.

Célzott helyi bizonyítás: a **teljes BackupFiles.kt külön Kotlin2.2.20 fordítása
az Android36 SDK és Flutter3.41.4 embedding ellenében exit0** (azonos Kotlin,
mint a repóban), kizárólag JVM osztály/JAR, nem helyi APK/Gradle-build.
Az érintett `platform_backup_boundary_test` kibővített feltételekkel **1/1PASS**,
a formátum0változás és git diff --check zöld. A feltételek szigorodtak: a
nem publikus konstans tiltott, a parent típusellenőrzés és symlinktiltás kötelező.
Bizonyítás: android-backupfiles-compile.json, android-directory-fix-test.log.
Nincs új teljes helyi regresszió, natív/vizuális audit vagy mérőharness.
A javított pontos SHA új attempt1 kiadási futást kap a teljes, változatlan kapukkal.

## Lezárt HUMAN150 átadás

Végleges forrás `a1aa445fe245a6d124eb2d6811ac434a7125b565`, verzió150,
[Actions50119176074 SUCCESS](https://github.com/elizerpist/hajnal/actions/runs/50119176074).
1887/1887 Flutter PASS10:30, statikus elemzés0/30.3s, generált DB-kód és v25
dump eltérés nélkül, teljes Android/aláírás/identitás/feltöltés PASS.
A teljes APK `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_a1aa445fe245.apk` fájlban, 433029473 bájt;
SHA-256 `98b45ca673f3a8a6da268bb21352e1659fb3cfc18d85356801a0606b75cfa823`.
A helyi apksigner v2PASS, a korábbi HUMAN149 aláírója egyezik; aapt package150,
ARM64 és beágyazott teljes build-SHA igazolt. Publikus link HEAD200 és a
letöltött teljes fájlhash egyezik a CI-vel és a GitHub asset digestjével.
Telefonos fájlellenőrzés18:30:38UTC. R1 DONE. Egyetlen kész HUMAN150 APK;
a három korábbi piros futás nem adott át APK-t. A hálózati letöltés lassúsága
miatt prefixmegőrzéssel és két publikus Range kapcsolattal folytattuk ugyanazt
az artifactot; teljes hash/aláírás után kapta meg a végleges .apk nevet.

Fizikai Android/iOS export/import és picker nem futott, tényleges telepítés
sem állítható. Szintetikus platformközi és restart/rollback bizonyítás, teljes
CI és aláírt Android-fordítás áll rendelkezésre. Részletek, direkt link és
bizonyítások a HUMAN150_ATADAS.md-ben. Az alkalmazásforrás azóta változatlan;
a végső napló/evidence dokumentációs push, új CI/APK nélkül.
