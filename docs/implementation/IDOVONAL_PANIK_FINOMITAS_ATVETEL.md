# Történetem és Pánik – egykörös finomítás

Forrás: e14d73860d0b884b5f18b3afe29ce52ce6b0ccd5,
`docs/implementation/HAJNAL_IDOVONAL_PANIK_FINOMITAS_IMPLEMENTACIOS_PROMPT.md`.
Alap: feat/hajnal-tulelocsomag-v2, c0fe308795b5a1d053537f069766ac8d53643332,
HUMAN146 build c026391ee0cf125225169e94327dd96c9a5d00f7. A meglévő,
korábbi V5/V6 bizonyítékok és cache-fájlok megmaradnak. Nincs reset/ágváltás.
Kezdés: 2026-12-17 00:48 UTC; hard stop 02:48 UTC. Build nincs kérve.

## Források és architektúrakártya

AGENTS, Ponytail, structuring-apps/checklist; Flutter-spec §§4,6–7,9–10,19–21;
a részletes specifikáció és a hét source-of-truth PNG közvetlenül átnézve.
C panel: c3bcee875b2012f9e8c570fa222aaea95494583a,
docs/prototypes/HAJNAL_IDOVONAL_A_B_C_MINTA.png, közvetlenül megnyitva.
A C terv szerkezeti referencia, nincs 1 px elfogadási kapu.
Az új prompt a jóváhagyott terv, az eltérő régi napi/flow-szabályt felülírja.

| Állapot | Egyetlen tulajdonos és írási út | Újrahasználat |
|---|---|---|
| lista/kiválasztás/szűrő | HistoryController és meglévő timeline controller | meglévő scroll/év/hónap engine, csak rail renderer módosul |
| esemény tartalma/címe | saját Reflection/Practice/Panic/Meeting repository, pontos ID | meglévő reader és történeti editorút, változatlan identitás |
| időszak neve | RecoveryPeriods → HistoryRepository → HistoryController | új nullable name, egyetlen renamePeriod írás |
| napi helyek | meglévő repository-tranzakciók, stabil localDate | nap globálisan típusonként; nincs régi rekordösszevonás/új vak UNIQUE |
| pánik menet és jegyzet | SurvivalController/PanicRepository | külön route-menetterv, közös napi tartalomtulajdonos; meglévő saver/voice |
| popup kinézet | kis semleges core popup-primitív | tényleges voice-memo popup kiemelése, mindhárom fogyasztó |

UI → controller/store szerződés → repository → Drift. UI nem koordinál tárolást.
Az additív schema25 egyesíti a period nevet és a stabil panic localDate-et;
régi duplikátumok/voice/ID-k megőrzendők. Panic CAS-hoz szükség esetén revision.
Régi pániknál nem rekonstruálható zóna: egyszer rögzített UTC-naptári nap,
konzervatív, dokumentált visszatöltés; új írásnál megnyitáskori helyi nap.

## Egy összefüggő végrehajtás, tulajdonhatárok

Három többnyire független stream indokolja a delegálást; közös SDK/generálás,
végső integráció és egy ellenőrző kör a root tulajdona. Egyetlen review.

1. History UI: T1/T2/T4/T5 és T6 név megjelenítés/rename intent; history
   presentation, history_visual, kis közös popup és voice-memo használója,
   releváns widget/boundary tesztek. Nem szerkeszt adatbázist/repositoryt.
2. Adat: T6 schema/readmodel/controller/repository és P3 Reflection/Practice;
   schema25, kompatibilitás, célzott migráció/repository/boundary tesztek.
   Nem szerkeszt PanicRepositoryt, SurvivalControllert vagy app routingot.
3. Panic: P1/P2/P3 panic oldala; panic feature/store/session/controller/UI és
   célzott tesztjei. Schema-mezőt a 2. streamnek kér; DB fájl nem tulajdona.
4. Root: T3 callback/forráseditor/meeting út; közös wiring, generált Drift és
   schema dump; összevont célzott teszt + teljes boundary + statikus elemzés,
   két reprezentatív kép, egy kötegelt regressziójavítás, végső review/commit.

## Követelménymátrix

| ID | Forrás | Kódhely | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|---|
| T1 | újpromptT1/C | history_month_index/timeline/rows/HistoryVisual | 12 egybetűs pont, csak valós cél aktiválható, szűrő/év/scroll/semantics, egyszeres safe-area | widget + két kép | DONE |
| T2 | újpromptT2/C | history_event_tile + hívói | cím és egy preview sor, newline tömörítés, felső menü, nincs üres sor | widget + két kép | DONE |
| T3 | újpromptT3 | history/app routing + saját editorok | lezárt valós rekord edit exactID+type, eredeti dátum/period/snapshot, reader marad | route/repository/widget | DONE |
| T4 | újpromptT4 | history_page stats | extra címsor/kuka nélkül, teljes egysoros címkék, vízszintes stat-sor, szűrőtörlés csukva is | widget + két kép | DONE |
| T5 | újpromptT5 | core popup/voice/history | közös memo-menu megjelenés, pontos ID, megerősítés, aktív törlés tiltott ha nincs azonos jelentésű út | widget/boundary | DONE |
| T6 | újpromptT6 | RecoveryPeriods/HistoryStore/controller/repo/UI | nullable trimelt név pontos ID, alapnévre vissza, union/watch/snapshot továbbviszi | repo/migration/widget; kézi export/import baseline-hiány | PARTIAL |
| P1 | újpromptP1 | SurvivalController/route | valódi új belépés friss1/óra/flow, belső út és history edit nem reset | controller/widget | DONE |
| P2 | újpromptP2 | PanicRepository/store/controller | tartós flush, közös napi saját doc/title/voice, skip/no-open publish, régi konfliktusdraft visszanyerhető, stale írás tiltott | repo/controller/voice | DONE |
| P3 | újpromptP3 | 3 repository/schema25 | nap/típus globális, txn ellenőrzés+írás, stabil helyi nap, új nap új ID, régi többszörös exactID megmarad | repo/migration/concurrency | DONE |
| ARC | AGENTS/structuring | meglévő architecture tesztek | irány/tulajdon/token/popup/daily policy közös, nincs I/O UI-ban | teljes boundary + review | DONE |
| V | prompt ellenőrzés1–3 | célzott csomag és két History kép | egy december és sokhónapos keskeny expanded, normál/aktív filter kattintás | összevont helyi ellenőrzés | DONE |

A legújabb utasítás szerinti egy ellenőrzőkör felülírja a részletenkénti TDD/
CI-futásokat: a regressziós és boundary eseteket a kód előtt készítjük elő,
majd a kész csomagon együtt futtatjuk. Nincs új harness/golden-mátrix/natív kör.
APK/HUMAN workflow csak új, külön felhasználói kérésre indulhat.

## Közös review és ismert korlát

A megváltozott hívási láncokat, repository-tranzakciókat, migrációt és UI-t
együtt néztük át. A napi Gyakorlat readmodel a mai publikált tulajdonost
választja, az ugyanazon kártyájú külön draftot nem olvasztja bele; korábbi
napon a történeti választás marad. A gyűlésút pontos occurrence+memory ID-t
kap, törölt emlék helyett nem hívja az ensureMemory létrehozó utat.

A közös korrekcióban javított adatmegőrzési él: egy korábbi route újabb
elavult callbackje nem írhatja felül az időközben megnyitott recovery draftot.
Az openRecovery tranzakcióban lefoglalja és revízióval védi a példányt; a régi
callback új visszanyerhető példányt kap. Célzott eset fedi a késői callbacket
és a két párhuzamos recovery-editort is.

**T6 kézi export/import: PARTIAL.** A lib/app és core/feature kód keresése
alapján ezen az alapon nincs kész kézi export/import szolgáltatás vagy
felület; a Flutter-spec 13. fejezete annak titkosítási és cserefolyamatát még
tervezett követelményként írja le. Az új nullable mező teljes SQLite
adatbázis-másolatban és újranyitás után megőrizhető; a régi v24 mentés
migrációját külön teszt fedi. Ez nem igazolja a hiányzó titkosított kézi
csomag exportját/visszaállítását. Új backup rendszert e finomítás nem vezet be.
Következő lépés ehhez: a hiányzó, specifikáció szerinti export/import út
biztonsági tervének és felelőseinek rögzítése.

A közvetlenül átnézett közös PNG-k a
`docs/references/source-of-truth/` könyvtárban: `logo.png`, `onboarding.png`,
`designnkovetelmenyek.png`, `checkin_visszaeses_panik.png`,
`haladas_naptar_stat.png`, `eszkozok_12lepes_naplo.png`,
`sponzor_profil_beallitasok.png`. A referencia C panel változatlanul a fent
rögzített commitból származik. A két új bizonyíték Flutter widget-render,
nem fizikai telefonos elfogadás.

## Az egyszeri korrekció és ellenőrzés nyoma

- Első elemzés: 22 lintjelzés, fordítási/típushiba nélkül, 257,3 s. Nincs
  elnyomás vagy analyzer-szabályváltoztatás; zárójelek és widget-key javultak.
- Első összevont teszt: a futtató 642 sikeres és 27 bukott esetet jelentett
  (23:05 tesztidő). A második új konfliktus-widget eset nem fejeződött be.
  A hibák: 2 architektúra, 3 kártyadátum-túlcsordulás/vezérlő-elérés,
  1 tesztoldali semantics-élettartam, 3 felülírt napi/lezárt-időszak elvárás,
  17 még v24-et váró sémaverzió-assert, 1 új widgetteszt-időtúllépés.
- Az új widgetteszt első esete 10 perc után timeoutot kapott; a második is
  várakozott. Csak ennek a fájlnak a pontosan azonosított flutter_tester
  folyamatát (9187) állítottuk le, a többi teszt kifutott. Ezt nem tekintjük
  termékhiba bizonyítékának. A javított memóriabeli teszt nem kever
  runAsync/valós és FakeAsync zónát, mindkét esetnek 45 s korlátja van.
- A v24 → v25 assert-átvezetés nem változtat régi fixture-adatot vagy
  megőrzési ellenőrzést. A grep két további v7 migrációs verzióelvárást is
  azonosított; ezek a javítás utáni közös csomag részei.
- A három régi Reflexió-elvárást az új T3/P3 váltja fel: a mai napi tulajdonos
  új időszak mellett is az eredeti ID/period alatt folytatható; publikált
  Gyakorlat után másik kártyára váltás visszautasított, a privát válasz megmarad.
- A két kép első ellenőrzése rövid listán rendes 12 pozíciót és safe-area
  határt mutatott; keskeny, expanded nézeten a betűk összeértek. A rail
  betűje a saját cellájába illeszkedik, a kártyadátum rugalmas szélességet kap.
  A végleges két képben a valós eseménymenük is engedélyezettek.
- A hagyományos jegyzetablak a megtartott címet megjeleníti; a meglévő közös
  HajnalEditor marad. Nem kerül bele második külön címszerkesztési mechanizmus.
- Javítás utáni teljes elemzés: **No issues found**, 163,2 s. A közös
  újrafutás 683 sikeres / 3 bukott eredménnyel végzett (17:03 tesztidő).
  A maradék mind tesztoldali volt: a megosztott átnevező dart:async
  importjának pontos regisztrációja, a statisztikasor függőleges megjelenítése
  vízszintes drag előtt, a SQLite másodpercpontos idejének elvárása.
  Ezek a végső célzott csomagban újra futnak; nincs tesztkivétel/skip.
- A normál CI és a képrögzítés ugyanazt a fontgeometriát használja: a két
  History-elrendezési eset a már meglévő loadWritingVisualFonts segédet hívja;
  csak a PNG-írás opcionális. Nem készült új mérőharness.
- P3 további konkrét adatélje: régi napi duplikátumok közül az aktuális
  tulajdonos törlése után a napi cache nem maradhat üresen a másik publikált
  rekord mellett. A nyitás ugyanabban a tranzakcióban újra feloldja a meglévő
  napi tulajdonost. Eltérő, értékes privát tartalom külön visszanyerhető marad.
  Az explicit törölt owner késői callbackje nem archiválhatja vissza a törölt
  tartalmat; a létezésvizsgálat és a konfliktus-archiválás közös tranzakció.
  Új repository-eset a valós HistoryDeletionRepository útján ellenőrzi a
  megmaradt ID-t/periodot/dátumot/hangmemót és a törölt hang cleanupját.
- Az utolsó alkalmazáskód teljes elemzése: **No issues found**, 160,8 s.
  Teljes formázási kapu: 709 fájl, 0 eltérés. Europe/Budapest DST-script: 0.
  A végső célzott csomag képrögzítési környezeti változók nélkül futott.

A méretkapuhoz átnézett meglévő tulajdonosok: PanicRepository (kb. 720 sor) az
egyetlen pánik-adapter, a flow szabályai a SurvivalControllerben maradnak;
HistoryPage (570) csak kompozíció és intent. ReflectionPage (902) meglévő
editor-renderer/lifecycle, itt csak a típusos konfliktus megjelenítése változik;
HajnalApp (865) port-injektálás és útvonal-kompozíció, konkrét tároló nélkül;
HajnalDatabase (862) az egyetlen Drift-séma/migráció tulajdonos. E csomag
nem másol új domain-, gesztus- vagy mentési engine-t ezekbe a fájlokba.
Android-, iOS- és natív integrációs forrás nem változott.


## Átadási állapot

**Végső célzott kapu: 199/199 sikeres, 0 hiba, exit 0** (5:23 tesztidő).
Lezárás: 2026-12-17 02:23:51 UTC, a kezdéstől 95 perc 29 másodperc.
A commit/push ugyanennek a munkamenetnek az átadási lépése.
Az átadott forrás SHA-ja a jelen naplót, képeket és kódot együtt tartalmazó commit.

DONE: T1–T5, P1–P3, ARC, V. T6 név/séma/union/watch/SQLite roundtrip része
kész és ellenőrzött; **a teljes T6 PARTIAL**, mert a bázisból hiányzó titkosított
kézi export/import út nem igazolható. Kötelező követelményt nem minősítünk
jóváhagyottnak vagy késznek a hiányzó felhasználói folyamat helyett.

A végső csomag: teljes `test/architecture`, teljes `test/panic`,
`history_layouts_test`, `history_deletion_test`, `history_closed_editing_test`,
`reflection_late_practice_test`, `daily_entry_slots_test`,
`daily_conflict_widget_test`. Az utolsó adatmódosítás és a korábbi három
maradék eset ezzel újra ellenőrizve. A megelőző nagy, 683/3-as körben a
History/Reflection/Meeting/Voice/Editor/App/Lock/Reset/Recovery és érintett
migrációk is futottak; a végső célzott csomag annak maradékait lezárta.
A kisebb csomag száma átfed, nem összeadandó a 683-mal.

További lefutott kapuk: `flutter analyze --no-pub` (0), a CI teljes
`dart format --output=none --set-exit-if-changed` parancsa (709 fájl, 0),
`TZ=Europe/Budapest dart run scripts/calendar_dst_check.dart` (0), Drift
build_runner generálás (0) és hivatalos séma25-dump (0).
A CI schema-ellenőrzése v25-re frissült; release/aláírási kapu nem lett kiiktatva.

Képi bizonyíték, mindkettő közvetlenül átnézve a C szerkezeti referenciához:

- [December: 12 pozíció, kétsoros kártyák, felső menük](../../evidence/idovonal-panik-finomitas/C-december.png)
- [Keskeny, expanded: teljes statisztikacímkék, cellába illesztett rail](../../evidence/idovonal-panik-finomitas/C-many-months-narrow-expanded.png)

Naplók: [végső elemzés](../../evidence/idovonal-panik-finomitas/analyze-final.log),
[végső 199 teszt](../../evidence/idovonal-panik-finomitas/targeted-final.log),
[nagy közös újrafutás](../../evidence/idovonal-panik-finomitas/targeted-correction.log),
[első piros kör](../../evidence/idovonal-panik-finomitas/targeted-initial.log),
[formázás](../../evidence/idovonal-panik-finomitas/format-gate.log),
[DST](../../evidence/idovonal-panik-finomitas/calendar-dst.log),
[Drift-generálás](../../evidence/idovonal-panik-finomitas/drift-codegen.log),
[sémadump](../../evidence/idovonal-panik-finomitas/drift-schema.log).
A köztes elemzési naplók is ugyanebben a bizonyítékkönyvtárban maradnak.

Nem futott CI/HUMAN workflow, APK-build, fizikai Android/iOS-elfogadás,
új natív audit vagy profilozás, teljes alkalmazás-export/import. A legújabb
felhasználói kérés kódcommitot és célzott tesztet kér, buildet nem engedélyez.
A korábbi HUMAN146 és a meglévő, nem e csomaghoz tartozó untracked
V5/V6/Ösvény naplók/cache-ek változatlanul megmaradnak.

A Gitbe tett szöveges logok sorvégi whitespace-e normalizált; az eredmények,
hibák és kimeneti tartalom megmaradtak. A nyers helyi logok a task cache-ben maradnak.

## HUMAN 147 – külön kért APK és telefonos letöltés

2026-12-17. Az előző, build nélküli kódátadás után a felhasználó külön kérte
az APK elkészítését és telefonra letöltését. A forrás és a munkaág megmaradt;
az engedélyezett kiadási vezérlőág kizárólag fast-forwarddal lépett erre a SHA-ra.
Egyetlen dispatch, attempt1, új natív/vizuális audit és CI-újrafuttatás nélkül.

- [Közvetlen, nyilvános HUMAN 147 APK](https://github.com/elizerpist/hajnal/releases/download/hajnal-s0-255e60b85d7f/hajnal_S0_HUMAN_255e60b85d7f.apk)
- Teljes build commit: `255e60b85d7f0f426422af2e26e3db739afc5fea`
- APK SHA-256: `c12faaa8a7d60f89a1063160af315ef5d9aa6e0c0c49195ca6e81ac8aed1eaa9`
- Méret: 430518330 bájt.
- [Sikeres Actions-futás](https://github.com/elizerpist/hajnal/actions/runs/49996482405), job154112291187, attempt1.
- Normál `lib/main.dart` HUMAN APK; csomag `hu.elizerpist.hajnal`, verziókód147 > 146.
- Signer SHA-256: `1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383`.
- Teljes telefonos fájl: `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_255e60b85d7f.apk`.

A teljes forráskapu 06:59:46–07:11:02 UTC között futott: **1721/1721 teszt PASS**,
hibamentes statikus elemzés, formázás, DST, friss generált Drift-forrás és séma25.
A build 07:11:02–07:13:00, az artifact-ellenőrzés 07:13:00–07:13:01,
a feltöltés 07:13:01–07:13:20; a job 07:13:24-kor sikeresen lezárult.

A telefonra letöltött teljes fájl hash-e és mérete egyezik a workflow
artifact-metaadatával, a candidate.jsonnal és a GitHub asset digestjével.
Helyi `apksigner verify` igazolta a v2-aláírást és a megbízható signert;
az `aapt` a csomagot, verziókódot, ARM64-támogatást és a beágyazott teljes SHA-t.
`allowBackup=false`; privacy probe nincs a HUMAN manifestben.
A nyilvános link hitelesítés nélküli HTTP206 válasza, teljes mérete és első
1024 bájtja a telefonos fájllal egyezik; a nyilvános SHA-256 sidecar is egyezik.
[Letöltési ellenőrzés](https://github.com/elizerpist/hajnal/releases/download/hajnal-s0-255e60b85d7f/phone-artifact-verification.json).

**A követelménymátrix T6 sora továbbra is PARTIAL:** a bázisból hiányzó kézi
titkosított export/import folyamatot ez a build nem pótolja. A többi elfogadási
státusz változatlan. Az Android/iOS és integration_test forrása a HUMAN146-hoz
képest nem változott, de a Dart alkalmazáskód igen: a korábbi natív mérés nem
új mérés ezen a build-SHA-n. Fizikai rátelepítést és új natív iOS-elfogadást
nem végeztünk. A magasabb verziókód, azonos csomag és signer alapján a csomag
rátelepíthető; alkalmazáseltávolítás vagy személyes adattörlés nem történt.

A lezáró naplócommit kizárólag dokumentáció; a fenti build-SHA és APK marad,
új CI/APK-build nem szükséges és nem indul az átadás részeként.
