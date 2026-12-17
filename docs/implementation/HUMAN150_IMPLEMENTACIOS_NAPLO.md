# HUMAN149 utáni javítások és Mentés V1 – terv és elfogadás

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
| T1 | prompt / history_timeline, calendar scroll policy | egységes rugózás stretch és végső üres viewport nélkül, index fix | rövid/hosszú lista, két vég, jump/fling, állandó kártyaköz | NOT DONE |
| T2 | prompt / history_page/calendar + közös month_navigation | valódi időszakhatár minden navigáción és napválasztáson, filterfüggetlen | decemberi aktív + többéves lezárt, időszakváltás | NOT DONE |
| T3 | prompt / history_page stat surface/clip | a festett lekerekített alsó él is animálva csukódik | köztes/final frame + gyors vissza/reduce motion | NOT DONE |
| T4 | prompt / history controller/module stream/deletion owner | inaktív stat tile rejtett; pontos DB rejtett darabszám törlés előtt, más adat megmarad | két valódi eldobható időszak, modul toggle, cancel/confirm | NOT DONE |
| F1 | prompt / shared starter row + reflection page | egysoros középre, kétsoros és balra igazítás megmarad | fókuszált widget/geometria | NOT DONE |
| F2 | prompt / practice_snapshot_surface + reflection page | hosszú szöveg saját függőleges scroll, utolsó sor elérhető, vízszintes pager szabad | rövid/hosszú widget + gesztus | NOT DONE |
| F3 | prompt / reflection controller/rules/repository + page | nem alkalmaztam: nincs editor/publikált inaktív piszkozat; alkalmaztam: nem üres válasz kötelező minden save úton | controller/repo/widget, történeti ID és napi slot invariáns | NOT DONE |
| F4 | prompt / dashboard practice preview | közös kis spacing cím és teljes idézet között | widget + reprezentatív kép | NOT DONE |
| F5 | prompt / practice_manager top preview | tényleges tartalmi ellipszises kivonat, fix kártyamagasság | rövid/hosszú cím és tartalom widget | NOT DONE |
| F6 | prompt / practice_editor + meglévő card/asset/shared starter | dokumentumcím, egy inline kérdés, következő/bezár, négy régi kérdés; input és identitás változatlan | két referenciaállapot, keskeny/IME, save és legacy regresszió | NOT DONE |
| P1 | prompt / shared pager/editor gesture + reflection/survival controllers | ujj alatti szomszéd, közös drag/settle, nincs I/O-ra váró régi oldal/pending csík; editor swipe kivételekkel, döntés/piszkozat megőrzés | késleltetett írás, cancel/error, pozitív/negatív gesztus, rövid vizuális próba | NOT DONE |
| B1 | prompt / backup controller/page + settings/onboarding/app lock | teljes export/import UX és üres készülék restore, tartalom zárbeállításig nem látszik | widget + szintetikus áttekintő kép | NOT DONE |
| B2 | prompt / BackupService + DB/media/settings/platform adapters | konzisztens hordozható snapshot, cache/fixture/secrets/staging kizárva, relatív fájlok | tényleges DB és médiainventár, szintetikus round-trip | NOT DONE |
| B3 | prompt/spec13.1 / library crypto container | hitelesített titkosítás, korlátos KDF/erőforrás, teljes integritás, private staging/takarítás | könyvtári vektor, manipuláció/rossz PIN/csonkolás, KDF mérés | NOT DONE |
| B4 | prompt/spec13.2 / RestoreCoordinator + startup recovery | ellenőrzött staging, device-key encrypted rollback, tartós idempotens váltás, ép régi vagy új állapot | helyhiány/write/open/kill pontok és újraindítás szintetikus gyökéren | NOT DONE |
| B5 | prompt / backup native-independent fixture + platform adapter smoke | Android/iOS gyökerek, teljes csere kétszer, owner/byte/settings/lock invariánsok; hibasor | célzott unit/integration és rendelkezésre álló platform smoke | NOT DONE |
| ARC | AGENTS / meglévő + backup boundary suite | egy állapotgazda/írási út, nincs UI workflow vagy duplikált swipe engine | boundary tesztek implementáció előtt, teljes suite a közös kapuban | NOT DONE |
| R1 | user / jóváhagyott HUMAN workflow | végleges közös SHA, teljes CI, normál aláírt rátelepíthető egy APK, ellenőrzött letöltés | Actions, metadata, signer, teljes helyi hash/link/napló | NOT DONE |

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

- [ ] Javítások integrációja és külön fix commit; nincs köztes APK.
- [ ] Mentés adatcore/container/recovery külön reviewzható commitokban.
- [ ] Mentés UI/platform/boot integráció és célzott teljes adatbiztonsági bizonyítás.
- [ ] Elfogadás újraolvasás, egy végleges HUMAN kiadási futás és letöltés.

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

Konkrét új könyvtár: `sodium 4.1.5+1` (karbantartott libsodium Dart-kötés,
Android/iOS/Linux native build hook), annak **könyvtári** XChaCha20-Poly1305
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
[Dart API](https://pub.dev/documentation/sodium/latest/sodium/SecretStream-class.html),
[natív csomag és izolátumok](https://pub.dev/packages/sodium).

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

Meglévő készüléken a cél helyes lock-sora és SecureStore slotja marad, nem a
forrásé. Üres célon a restore commit előtt a meglévő PIN-setup út hoz létre új
alkalmazászárat; az importált tartalom a meglévő LockGate mögött marad. A mentési
PIN nem lesz alkalmazás-PIN, régi biometria/kulcs nem utazik a csomaggal.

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
