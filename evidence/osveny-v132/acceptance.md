# V132 elfogadási jegyzék

Forrás: [pontos végrehajtási prompt](../../docs/implementation/merfoldkovek/HAJNAL_OSVENY_V131_TERHELES_JAVITAS_PROMPT.md) 1cd4e45; [architektúrakártya](../../docs/superpowers/plans/2026-12-11-osveny-v132.md). Átolvasva: közös journal teljes előzmény, Flutter specifikáció §§2,5,13,14,16,19 és részletes specifikáció teljes szöveg (újabb Flutter/user szabály elsőbbsége). Nincs HTML termékkomponens-változás vagy új vizuális design. Vizuális referencia a korábbi seam fixture/valódi render, nem új artwork.

| ID | Forrás | Terület | Elfogadás | Ellenőrzés | Státusz |
| --- | --- | --- | --- | --- | --- |
| T01 | §1 | összes diff | új renderer, domain/mentés/Holdstég és két workflow-kapu megmarad | diff + domain/save/release kontroll | DONE |
| T02 | §3.1 | UI fixture | 22–24 út/8 állomás, straight+curve select→commit RED, fallback számolási esemény | UI regression/raw | DONE |
| T03 | §3.2 | meglévő diagnosztika | bounded ticket/rev/source/promotion/ok/komponens/fallback/time döntések | export/boundary unit + raw | DONE |
| T04 | §3.3–5 | meglévő átadás | egyező bemenet exact hit, nincs második fallback; sorrend és forrás/part megmarad | UI + komponens/negatív teszt | DONE |
| T05 | §3.1,5 | A/B | n≥10/ág, kiválasztás/commit/teljes lánc, nyers artifact és medián/p95 | reprodukálható hám/összesítő | DONE |
| T06 | §4 kamera | presentation kontroll | meglévő kártya + munkamenetnyi vízkapcsoló, normál default; végrehajtható telefonos A/B | widget + export + runbook | DONE |
| T07 | §4 engine | bounded export | build/raster/totalSpan/frissítés/kontroll/rev/veszteség, unpaired; nincs idle/file hot path | frame/diagnostics teszt | DONE |
| T08 | §4 belépés | meglévő prearm/route | input/shell/save/assets/terrain/matching draw/reakcióképes, cold/warm empty/dense protokoll reset nélkül | entry regresszió + telefonos runbook | DONE |
| T09 | §5 | render | száraz varrat/valódi víz/port/UV/tört offset/zoom/2D/Basic/Régi és negatív pixelkontroll | meglevő oracle/seam regresszió + képek | DONE |
| T10 | §5/AGENTS | architektúra/tesztek | boundary és releváns teljes regresszió, source/schema CI a build előtt | helyi + exact SHA CI | PARTIAL |
| T11 | §5 | journal | E/H/D, pontos base/source, A/B és negatív eredmények/raw/útmutató commit/push előbb | git/Actions | DONE |
| T12 | §5 | HUMAN átadás | egy signed main/profile v≥132, azonos package/signer; helyi fluvi + link/SHA/hash/journal és STOP | artifact ellenőrzés | NOT DONE |

PHYSICAL VALIDATION: PENDING, USER ONLY. Nem állítunk telefonos teljesítménysikert.

Build előtti snapshot: T01–T09 szoftveres elfogadása DONE. T10: 220+11+seam és n10 helyben zöld, teljes exact-SHA CI a workflow kötelező következő lépése. T11: az alkalmazás/teszt/journal commitja 55fbd3fc85d35a215f9dd94fbcb2026d3e7e3348; a végső journal-commit pushja a dispatch előtt történik, GitHubon elérhető forrás nélkül a workflow nem indulhat. T12 artifact elkészüléséig nem állítható DONE-nak. A végső Actions és átadási válasz adja a külső CI/APK státuszt; a felhasználó tiltja a post-build journal-commitot. Ez a nyitott kiadási lépés nem helyettesít befejezetlen alkalmazásfunkciót.

Bizonyítékok: [A/B és regressziók](ab-results.md), [220 regresszió](regression.log), [11 diagnosztika/kép](diagnostic-reward.log), [90 képi hash](verification.json), [telefonos kontroll](phone-controls.md), [közös journal](../../docs/implementation/merfoldkovek/TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md).
