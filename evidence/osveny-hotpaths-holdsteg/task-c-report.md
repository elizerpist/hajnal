# C – Holdstég elhelyezés: végrehajtási állapot

Alap: `89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8`. Szerződés: a jóváhagyott `HAJNAL_OSVENY_KAMERA_LERAKAS_HOLDSTEG_PROMPT.md` §4, a közös acceptance C01–C07 sorai. Részletes előzetes vizsgálat: `task-c-investigation.md` ugyanebben a könyvtárban.

A részfeladat nem indít Flutter/Dart CLI-t, commitot vagy buildet. A főszál futtatja a soros ellenőrzést és készíti a külön C commitot. A/B renderereket, diagnostics, workflow és journal fájlokat ez a részfeladat nem szerkeszti.

## Megvalósított irány

- Egy közös PathRules footprint-vizsgálat gyűjti a szabad cellát, szabad négyzeteket, táblán belüli kapukat és geometriailag kompatibilis helyeket. A kiválasztott méretre a meglévő bounded keresés egyszer fut jelöltenként, változatlan távolságkorláttal és alsó korlátokkal.
- A régi `cinemaCandidates` exact-only wrapper. Exact találatnál a lista és a repository `_choose` hívása marad; fallbacknél az első bizonyítottan kapcsolható, utána az első szabad-portos kompatibilis anchor determinisztikus.
- Preview-val ütköző lehetőségek külön maradnak; csak más megfelelő hely hiányában kerülnek elő. A preview törlésére adott döntés csak sikeres commit után érvényesül, stock- vagy tile-költség nélkül.
- Típusos deployment eredmény és okok a tiszta viewdata-rétegben. A régi nullable végpontok az új typed végpontok `.cell` wrapperjei; revisioned és reloadoló controller út egyazon ok→üzenet fordítást használ.
- A méretválasztó controllerből származtatott, topológiához kötött read modelt kap. Megjelenik az `Elfér`, `Nem fér el` vagy `Kapuhiba` státusz; az alkalmatlan méret gombja inaktív, nincs automatikus méretváltás és nem kell előbb sikertelen lerakás.
- A mentés és reward nyitás továbbra is a meglévő atomikus repository `_deploy` / `_refreshReachability` út. Nincs séma-, asset-, grafikaképlet- vagy reward-nyitási szabályváltás.

## Ellenőrzési nyom

A főszál az első production edit előtt lefuttatta a RED-et: **0 sikeres / 3 sikertelen**. A boundary valóban az új közös szerződés hiánya miatt bukott; a két edge-root DB-próba viszont a fixture hiányzó kötelező `variant_id` mezőjén bukott, ezért ez a két eset nem bizonyította az eredeti null-eredményt. Napló: `holdsteg-red.log`. Az összes új C road-fixture most a meglévő `ForestChoice.legacy` útján kap típushelyes variantot, seedet és explicit art-verziót. A stale guard első RED-je ugyanilyen fixture-hibát mutatott (`stale-red.log`); a javított fixture-rel a meaningful RED ismétlése és a teljes natív GREEN még függő. A korábbi Python-számítás nem natív bizonyíték.

| ID | Forrás / kódgazda | Elfogadási feltétel | Teszt / bizonyíték | Állapot |
|---|---|---|---|---|
| C01 | §4 / PathRules | egy passz, exact lista/sorrend és választás azonos | `alkony_iii_candidates_test`, `cinema_repository_test` minden-index választás; `station_candidate_scan_test` | PARTIAL – kód kész, natív futás függő |
| C02 | §4 / PathRules | bounded kapcsolható és determinisztikus szabad-port fallback; kamerafüggetlen | `holdsteg_deployment_test`, `station_candidate_scan_test`, `station_deployment_contract_test` | PARTIAL – natív futás függő |
| C03 | §4 / controller+repository | érvényes preview csak sikerrel együtt vész el, rollbacknél marad | mindkét controller úton single-hole preview siker/hiba teszt | PARTIAL – natív futás függő |
| C04 | §4 / typed result | full/fragment/port/root/recovery/geometry/size/stale okok külön | két repository-utas typed mátrix | PARTIAL – natív futás függő |
| C05 | §4 / controller+size picker | méretenkénti státusz, alkalmatlan gomb inaktív, nincs automatikus méretváltás | `holdsteg_size_picker_test` compact/fullscreen; `holdsteg-fragmented-picker.png` végpont | PARTIAL – widget/screenshot futás függő |
| C06 | §4 / store+controller | egy kereső, typed ok mindkét út, nincs új korlátlan search | `station_deployment_boundary_test`, valódi repository mögötti nem-revisioned adapter | PARTIAL – natív futás függő |
| C07 | §4 / repository | stock/tile/seed/serial/reward/állomás atomikus, nincs korai reward | before/after signature, concurrent same station, trigger rollback, reachable/unreachable | PARTIAL – natív futás függő |

Natív fixture-assertionök: edge root `(12,7)` + egy EW út `(13,7)` → 194 szabad cella / 138 szabad 3×3 / 135 kompatibilis / zero exact; fragmentált even-row fixture → 98 szabad cella, 98/0/0 szabad és 97/0/0 kompatibilis footprint 1/2/3 méretre; teljes 196 foglalt cella → boardFull; egy üres, porttal nem illő cella → noCompatiblePort. A single-hole fixture valóban szabad 3×3 `(4,4)`, érvényes straight preview-val és már létező portokon igazolt kapcsolattal; ebből csak a ténylegesen elérő állomás kaphat jutalmat.

Szándékos régi elváráskorrekció: a `v3_edge_cases_test` alsó fél táblát kitöltő zárt snake-je nem tele tábla. Az exact wrapper továbbra is üres, de a repository szabad felső területre rakható fallbackje most siker. A stock/tile megőrzési assertionök megmaradnak, a sikerhez egy revision bump tartozik.

## Függő ellenőrzés

Főszálon: C célzott és meglévő exact/disconnected/reward/revision/controller tesztek, teljes boundary és releváns regressziós csomag, format/analyze, screenshot közvetlen vizuális megnyitása. A technikai kapuk előtt ez a részfeladat nem állítja, hogy C teljes vagy átadható.
