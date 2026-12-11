# Ösvény renderrefaktor elfogadási és architektúra-jegyzék

Bázis: b68be8a3531a86ac4967f2e5fc992f86b9d42e79. Forrás: docs/implementation/merfoldkovek/HAJNAL_OSVENY_RENDER_REFAKTOR_PROMPT.md (P), legújabb felhasználói végrehajtási utasítás (U). Jóváhagyott célarchitektúra P§2; végrehajtás docs/superpowers/plans/2026-12-11-osveny-render-refactor.md.

Referenciák: teljes TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md; HAJNAL_FLUTTER_SPECIFIKACIO §§2,5,13–16 (offline, jutalom, mentés, egy adatgazda); HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO §§2,3,9,21,25–26. Közvetlenül megtekintett PNG-k: docs/references/source-of-truth/{logo,onboarding,designnkovetelmenyek,checkin_visszaeses_panik,haladas_naptar_stat,eszkozok_12lepes_naplo,sponzor_profil_beallitasok}.png. Új design nincs; a map-spec P az irányadó a régi általános menüképekkel szemben. HTML komponens nem változik.

A tényleges telefonos csíkreferencia közvetlenül megtekintve: `/storage/emulated/0/Pictures/Screenshots/Screenshot_20261211-053523.png` (920×2048, Alkony 3D, Kertmozi–Vámpírkastély füves belső részén vékony függőleges vízszínű vonalak). A privát eredeti nincs a repóba másolva. A szoftveres regressziós fixture ezt a szomszédságot, tört kamerát és DPR 2,75 értéket használja; telefonos/profile elfogadást nem helyettesít.

| ID | Forrás | Kódterület | Elfogadási feltétel | Ellenőrzés | Státusz |
|---|---|---|---|---|---|
| RR-01 | U/P§1 | hám/fixture | azonos seed/board/assets/stock, 0/8/50 út és több állomás, régi/új n>=10 | nyers A/B és összesítés | PARTIAL |
| RR-02 | P§1 | főmenü/entry/diagnostics | capture input előtt armed, route/shell/DB/assets/scene/content/interactivity ugyanazon op/token | valódi route teszt, schema2 | DONE |
| RR-03 | P§2 entry | koordinátor/picture catalog | shell előbb, dedup és bounded/scheduled kezdőnézet; régi ticket nem publikál exit/theme/revision után; loading/error őszinte | fake delayed/stale + route teszt | DONE |
| RR-04 | P§2 scene | world scene/BoardFrame | kamera-only 0 world/union/decode/retained record; egy matching kamera hit-test/render | számláló/revízió teszt | DONE |
| RR-05 | P§2 scene | repaint/culling/HUD | háttér izolált; konzervatív láthatóság prop/fal/card; minden input megtartva | boundary/widget/pixel mátrix | DONE |
| RR-06 | P§2 delta | terrain cache | edit csak függő darab/él; távoli part reuse; merge/split/holes korrekt; nincs paint combine/metrics/parse/decode/full traversal | delta identity/oracle/boundary + ms | DONE |
| RR-07 | P§2 delta | preview/publication | külön preview delta, promotion csak matching; scene/hit/visual target revision atomikus; régi kép loading alatt | preview/stale/store teszt | DONE |
| RR-08 | U/P§3 | száraz maszk/fű | közös topológia/abszolút shader; belső élen 0 vízszínű rés, nincs általános inflálás/stroke/assetváltozás | fractional DPR/zoom crop + solid/mask kontroll; telefon külön RR-15 | DONE |
| RR-09 | P§3 | part/UV/geometria | valódi medence/stég/híd lyukak/külső sziluett; UV/normál/út/hit paritás | víz negatív + geometria/pixel oracle | DONE |
| RR-10 | U/P§0,4 | store/domain/controller | mentés/készlet/jutalom/szabály/RNG/Holdstég fallback változatlan | teljes releváns domain/repo regression/séma | DONE |
| RR-11 | P§1,4 | diag A/B | futásidőben használható old/new külön artworktől; kamera/shell/content/placement/reward n/median/p95; engine unpaired őszinte; controls vissza | hám + export + runbook | DONE |
| RR-12 | P§4 | journal/tests | minden source/schema/regression és közös journal commit/push a végső APK előtt; nyers privát log nincs | git/CI/journal | PARTIAL |
| RR-13 | U/P§4 | HUMAN workflow | egy signed normal lib/main.dart APK exact SHA, code>130, pinned signer, közvetlen/local link SHA256 | online artifactellenőrzés és download | NOT DONE |
| RR-14 | U/P§4 | handoff | fizikai elfogadás PENDING USER ONLY; build után csak artifact és STOP | végső átadás | NOT DONE |
| RR-15 | U/P§3–4 | tulajdonosi fizikai teszt | telefonos csík, n>=10 latency, 25%-os mérnöki cél és üres pálya regressziómentessége | explicit U: „a fizikai tesztet én végzem”; PENDING USER ONLY | NOT DONE |
| RR-CI-HUD | P§2/RR-04/05 | publication/render-szelekció | kamera/zoom0 station/stock rebuild, tényleges fullscreen action és refresh újraengedélyezés | unit+4 HUD+6 zoom+V5 | DONE |
| RR-CI-COLD | P§2/RR-05/07 | WBV cél-intent | függő cold katalógus alatt azonnali geometriai választás; retained/stale gate sértetlen | változatlan cold target/turn/camera/fullscreen +session | DONE |
| RR-CI-A11Y | RR-05/meglévő V6 | WBV loading semantics | csak a betöltési státusz élő régió, nem merge-ölt állomás/kártyaüzenet | változatlan kompakt/fullscreen silent+pending label | DONE |

A CI-zárókör négy alkalmazásfájlt érint: a publication owner minden friss matching kamerát jelez (viewport/occlusion változást is); a presentation-only WorldReadinessBuilder kizárólag a ténylegesen renderelt készséget használja render-szelekcióra; a fullscreen akciópár külön követi a frame-publikációt; a hideg célválasztás és a loading szemantika javított. A matching állapot és minden intent guard egyetlen forrása továbbra is a ForestWorldPreparer/WaterController. Nincs második előkészítési authority vagy readiness-write path.

Az első teljes online kapu7abe618-on1133PASS/43FAIL-lel megállt, APK nem készült. A18 adapterfájl őrzi az összes eredeti állítást, negatív kontrollt és időkorlátot. A126PASS/8FAIL közös kör bizonyította a fennmaradó szemantikai és publikációs hibát; a végső owner-kör42PASS/1FAIL-jében már csak az új teszt SemanticsHandle-lezárása hibázott. Ennek javítása után a lezáró23/23 sikeres, benne mind9 pending/error/cold, mind12 scene-asset, a hatnézetes seam és a valódi main-menu képi próba. A teljes analyze tiszta115,2s; lib/test504 fájl formátuma0 változás. A forráskapu naplói a [CI-zárójelentésben](osveny-render-refactor/ci-closure.md).

RR-01 PARTIAL: a végső production-forrás új n=10 A/B-je a kódcommit után következik. A84ada91 kör változatlan történeti adatként a [pre-ci-ab](osveny-render-refactor/pre-ci-ab/README.md) alatt marad, az előző két kör mellett. A korábbi szoftveres eredmény vegyes; nem állítunk általános vagy25%-os fizikai gyorsulást.

Ez build előtti pillanatkép. RR-12 PARTIAL: új A/B és közös journal commit/push, majd exact-SHA online teljes source/schema/test CI kötelező az APK előtt. RR-13/14 NOT DONE: csak az aláírt normál HUMAN131 elkészülése, signer/package/version/hash ellenőrzése és tulajdonosi letöltése után zárhatók. E három delivery-sor lezárásának bizonyítéka az adott SHA Actions-futása, artifact-metadata és végső átadás; a felhasználó utasítása szerint utólagos source/journal commit nem készül.

RR-15 kifejezetten a felhasználó által magának fenntartott, átadás utáni fázis: „a fizikai tesztet én végzem”. A software kontroll és a build nem zárja le a telefonos csík/performance elfogadást. **PENDING, USER ONLY**.
