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
| RR-05 | P§2 scene | repaint/culling/HUD | háttér izolált; konzervatív láthatóság prop/fal/card; minden input megtartva | boundary/widget/pixel mátrix | PARTIAL |
| RR-06 | P§2 delta | terrain cache | edit csak függő darab/él; távoli part reuse; merge/split/holes korrekt; nincs paint combine/metrics/parse/decode/full traversal | delta identity/oracle/boundary + ms | PARTIAL |
| RR-07 | P§2 delta | preview/publication | külön preview delta, promotion csak matching; scene/hit/visual target revision atomikus; régi kép loading alatt | preview/stale/store teszt | DONE |
| RR-08 | U/P§3 | száraz maszk/fű | közös topológia/abszolút shader; belső élen 0 vízszínű rés, nincs általános inflálás/stroke/assetváltozás | fractional DPR/zoom crop + solid/mask kontroll | PARTIAL |
| RR-09 | P§3 | part/UV/geometria | valódi medence/stég/híd lyukak/külső sziluett; UV/normál/út/hit paritás | víz negatív + geometria/pixel oracle | PARTIAL |
| RR-10 | U/P§0,4 | store/domain/controller | mentés/készlet/jutalom/szabály/RNG/Holdstég fallback változatlan | teljes releváns domain/repo regression/séma | DONE |
| RR-11 | P§1,4 | diag A/B | futásidőben használható old/new külön artworktől; kamera/shell/content/placement/reward n/median/p95; engine unpaired őszinte; controls vissza | hám + export + runbook | PARTIAL |
| RR-12 | P§4 | journal/tests | minden source/schema/regression és közös journal commit/push a végső APK előtt; nyers privát log nincs | git/CI/journal | PARTIAL |
| RR-13 | U/P§4 | HUMAN workflow | egy signed normal lib/main.dart APK exact SHA, code>130, pinned signer, közvetlen/local link SHA256 | online artifactellenőrzés és download | NOT DONE |
| RR-14 | U/P§4 | handoff | fizikai elfogadás PENDING USER ONLY; build után csak artifact és STOP | végső átadás | NOT DONE |

2026-12-11 integrációs pillanatkép: RR-02/03/04/07 célzott route/session/stale/preview/camera kontrollok sikeresek; RR-10 147 domain/repository/szabálypróba és változatlan schema-v18. RR-05/06/08/09 végleges frame/seam és A/B integráció még folyamatban. RR-01/11 n=10 teljes azonos pályás A/B még függő. RR-12 az exact-SHA online teljes CI a manuális workflow build előtti kapuja; RR-13/14 a későbbi artifactellenőrzéssel és átadással zárható, utólagos source/journal commit nélkül. A fizikai elfogadás a P§4 szerinti kifejezett tulajdonosi fázis, nem szoftveres sikerállítás.

Az első teljes n=10 A/B regressziót igazolt: 50 utas útlerakás medián331→1669ms, állomás477→3231ms, tartalmas belépés1038→2113ms. Ez még nem végleges jelölt; RR-01/03/06/11 teljesítmény-integráció PARTIAL, build előtt a két igazolt többletköltség javítása és újramérése következik.

A full n=1 smoke igazolta a station resource/terrain többlet csökkenését, de a hideg entry szoftveres ideje még nyitott. RR-03/11 új kompakt architecture gate: meglévő serial_preparation engine stateless, egyetlen soros write path; extra callback-policy legfeljebb4job/4ms két root yield között, picture/template default1. Fókusz: batch/time/cancellation unit és teljes session/v6/boundary, utána változatlan teljes n=10 A/B.
