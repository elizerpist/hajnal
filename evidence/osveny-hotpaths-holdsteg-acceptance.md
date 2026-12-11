# Ösvény hotpaths + Holdstég – követelményjegyzék és architektúrakártya

Pontos alap: `89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8`, `origin/design/hajnal-osveny-hotpaths-holdsteg`. Az előző `bc46dd5…` prompt 5. szakaszát az új változat felülírja. Tiszta új `.worktrees/osveny-hotpaths-holdsteg`, `feat/osveny-hotpaths-holdsteg`; a korábbi munkafák, bizonyítékok és APK-k megmaradnak. Elolvasva az AGENTS.md, a Flutter-specifikáció és a részletes alkalmazásspecifikáció teljes szövege; releváns Flutter §§5,14,16 és részletes §§2,9. Közvetlenül megnyitott referencia: `docs/references/source-of-truth/haladas_naptar_stat.png`. Nem készül új grafikai terv vagy HTML-komponens.

Jóváhagyott végrehajtási szerződés: `docs/implementation/merfoldkovek/HAJNAL_OSVENY_KAMERA_LERAKAS_HOLDSTEG_PROMPT.md`, az aktuális felhasználói megbízás. A terv és a journal legutóbbi trace-v2 fejezete az előzmény; nincs teljes történet újraolvasása. A telefonos mérést nem commitoljuk.

## Architektúrakártya

- Egyetlen tartós igazság és írás: UI intent → WaterController sor/publikálás → WaterBoardStore szerződések → WaterBoardRepository `_deploy` / revisioned placement → SQLite tranzakció. Mentett tile/station/készlet nem mozdul és nem törlődik. A jutalom a meglévő reachability útján nyílik.
- A kártyageometria tulajdonosa a meglévő `StationCardLayoutCache` / `_placeStationCards`. Azonos jelöltsorrend, `Rect.overlaps`, pixel- és hit-téglalapok. A próbák csak hit-téglalapot hoznak létre; teljes placement csak nyertesnél. Pontos térbeli index csak mért dominancia mellett, ugyanazon ownerben. Nincs új gesztus, kártyarejtés vagy throttling.
- A száraz részgeometria tulajdonosa a meglévő immutable `ForestLandFragment` és katalógushoz kötött lokális előkészítés. A cache a ténylegesen változatlan path+clip/artwork+verzió bemenet eredményét tartja; világorigó, forgatás, előnézet és új teljes part friss marad. Megosztott Path nem mutálható. Normál/UV/asset képlet nem változik.
- Egyetlen jelöltkeresési mechanizmus a `PathRules` domainben; a typed kimenet tiszta domain/view adat. A repository atomikusan újraellenőrzi és mindkét publikus tárolási út ugyanazt használja. A controller a typed okot feature állapotra fordítja; a méretválasztó csak kapott elérhetőséget jelenít meg és intentet küld. Nem kerül keresés vagy tárolási workflow a UI-ba.
- Egyetlen műveleti óra/export továbbra is `BoardDiagnostics`. A szakaszpárosítás csak időben és world/camera/edit revízióban egyező sorokat használ; hiányzó helyes pár null. Új mérőmenü vagy logger nincs.
- A kiadásnál a meglévő signer-/package-/draft ellenőrzés közös buildscriptje az egyetlen gazda; a normál publikus release-kapu megmarad. Külön manuális tesztjelölt út: ugyanazon végleges SHA pre-build forrás/séma CI egyszer → egy aláírt main.dart HUMAN → artifact ellenőrzés/feltöltés. Nincs automatikus build/starter push, APK utáni teszt/emulátor/review/commit.
- Három külön visszavonható alkalmazáscommit A/B/C. A kártya és a terep számítása külön fájltulajdonosú, így a kártyafeladat célzottan delegálható; a közös Flutter CLI és a teljesítménymérések sorosan futnak. A domain/repository/controller integráció egy tulajdonosnál marad. A workflow és a végső journal külön, build előtti lezárás.
- A meglévő nagy renderer/geometry fájlok összefüggő render- és geometriaegységek; ez a kör csak a kijelölt számításokat változtatja. A repository és controller meglévő mentési/réviziós határai megmaradnak; nincs általános renderrefaktor.

| ID | Forrás | Kódterület | Elfogadási feltétel | Igazolás | Állapot |
|---|---|---|---|---|---|
| BASE | user exact SHA | git | pontos tiszta alap, régi bizonyíték megőrzése | HEAD/status/worktrees | DONE |
| A01 | §2 | station_card | baseline számláló/idő, hit-only próbák, teljes placement csak nyertesnél | izolált előtte/utána n és allokáció/jelölt adat | DONE |
| A02 | §2 | card cache | sorrend, fallback/road preferencia, pixel/hit terület változatlan | független baseline geometria + cache/fallback unit/widget | DONE |
| A03 | §2 | card/render | mért lineáris dominanciánál pontos index, különben ellenbizonyíték; Régi/Alkony, kártya be/ki, azonos kamera/n | app kontroll és nyers adatok | DONE |
| A04 | §§1–2 | frame/export | frame-wait külön; megmaradt késésre csak megengedett szintetikus trace, nem állítunk telefonos javulást | szakaszok és korlátok journalban | DONE |
| B01 | §3 | surface/geometry | geometry.land/clip, artwork parse/cut/port, extra, union, contour külön | aggregált szakaszmérés | DONE |
| B02 | §3 | immutable owner | mért ismétlődő részeredmény újrahasználata; friss origó/forgatás/új part, nincs shared Path mutáció | reuse/invalidation/parity tesztek | DONE |
| B03 | §3 | placement fixture | azonos 8/50 út + állomás előtt/után, preview→commit, hideg/meleg kép, azonos mentési út | nyers trace, n/medián/p95 és mentési paritás | DONE |
| B04 | §§2–3 | graphics | Alkony/Régi/Basic/Extended/2D3D változatlan; 33 oracle és 14 negatív példa | teljes geometria + app/pixel bizonyíték | DONE |
| B05 | §§1,3 | diagnostics | publish_to_board csak időben és revízióban egyező pár, különben null; draw_us alapú tap→draw | recorder regresszió | DONE |
| C01 | §4 | PathRules | egy teljes táblás passz; exact lista/sorrend/választás változatlan | exact-3 kontroll | DONE |
| C02 | §4 | PathRules | exact hiányában bounded kapcsolható vagy determinisztikus szabad portos fallback a kért méretben | edge/lookout/zeroexact/pan/zoom/offscreen regresszió | DONE |
| C03 | §4 | repository/controller | opcionális preview ne foglalja utolsó helyet; csak sikerrel együtt elvetés, készletköltség nélkül | preview/revision/DB atomikus teszt | DONE |
| C04 | §4 | typed result | full csak minden játszható cella foglalt; fragmented/port/root/recovery/revision/size ok külön | kimeneti domain/repo tesztek | DONE |
| C05 | §4 | size UI | töredezett táblán mely méret fér el, nincs automatikus méretváltás | controller/widget + screenshot | DONE |
| C06 | §4 | both store paths | ugyanaz a typed eredmény és egyetlen kereső; trace számlálók/ok; nincs korlátlan új search | boundary/repository/controller | DONE |
| C07 | §4 | rewards/save | nem elért állomás jutalma zárva; tile/station/készlet/seed/revision atomikus megőrzés | reachable/unreachable, concurrency és save parity | DONE |
| C05-REG | §4 és CI 48694211889 | v5_page_flow_test | az új méretpanel után csak látható, HUD-on kívüli célpontra koppintó teszt; bezárás/lerakás/törlés assertion megmarad | helyi RED→GREEN + célzott analyze | DONE |
| ARC | home AGENTS | boundaries | dependency/state/shared mechanism/UI szerződések fail-closed | új/meglevő teljes architecture suite | DONE |
| D01 | §5.1 | final verification | végső forrás tesztek/analyze/schema/workflow a build előtt; ugyanazon SHA forrás-séma CI egyszer | helyi + pre-build CI | PARTIAL |
| D02 | §5.2 | shared journal | A/B/C commit, előtte/utána n/adat/nyitott ok/telefonos lépések commit és push build előtt | commitra mutató journal | DONE |
| D03 | §5.3 | workflow | külön manuális, jogosult tesztjelölt út; signer/access/release gate megtartva, egy build | workflow boundary/CLI/CI | PARTIAL |
| D04 | §5.4 | APK delivery | exact signed HUMAN/hash/package/version/link + fluvi fájl, utána stop | fájlmeta és hitelesített tulajdonosi letöltési próba | NOT DONE |
| D05 | §5.4 | physical | exact APK rátelepítési és fizikai elfogadás | PENDING, USER ONLY | BLOCKED |

Az új 5. szakasz elsőbbséget élvez a korábbi automatikus teljes HUMAN/release-loop szabállyal szemben. A build után nincs új tesztkör, emulátor, javítás vagy journal-commit. A D04 és az online D01 végleges státuszát az átadási válasz és az Actions igazolja; a build előtti jegyzék ezekre nem állíthat előre sikert. A telefonos gyorsulást csak tulajdonosi mérés igazolhatja.

## 2026-12-11 – megszakított session folytatása

Azonos munkafában, a meglévő jóváhagyott tervvel és commitolatlan módosításokkal folytatva. Frissen újraolvasva a két alkalmazásspecifikáció, az AGENTS, a prompt és a trace-v2 journal-fejezet; közvetlenül megnyitva ugyanaz a haladás PNG. A02: 60 független/fagyasztott kimenet exact paritása sikeres. B01/B02/B05: friss 11 tesztes A/B csomag, benne local Path identitás/clip/mutáció, teljes mintázott part/UV/normál egyezés és idő+három revízió szerinti párosítás. Az appmérés, teljes geometriai/oracle/pixel-kontroll és C integráció még folyamatban. E bizonyítékok önmagukban nem telefonos gyorsulás és nem APK-átadás.

C folytatás: a friss repository/controller/domain/exact kontrollból 68 sikeres; a négy UI-próba kezdeti hibája tesztoldali SemanticsHandle volt, nem adat-/lerakási hiba. Ennek eltávolítása és a valódi fontbetöltés után a fullscreen 1.8 próba 13px paneloverflowt igazolt. A meglévő water_page panelmagasság-képlet most a size és fit sor két skálázott sorával számol; nincs új állapot, keresés, vizuális token vagy második mérőmotor. A négy compact/fullscreen 1.0/1.8 próba frissen sikeres (`size-picker-green.log`), a végső Holdstég-panel PNG közvetlenül megnyitva.

B review: négy meaningful RED után a saját és más előkészítési művelet paintje csak a három revízió és a nyers draw idő alapján párosítható. Hat pairing és hat meglévő diagnosztikai próba frissen zöld, a független reviewer a findingot lezárta. Teljes regressziós/CI kapu még függő.

Felelősség-/méretellenőrzés a végső forrásban: water_controller.dart 1352 sor, egy WaterBoard feature view-state/intent és soros store-koordináció, nincs konkrét DB vagy widget; forest_geometry.dart 1957 sor, egy közös geometriamotor és annak immutable részei/cache-e; water_page.dart 2645 sor, a meglévő kompakt/fullscreen UI, input, dialog és lifecycle gazdája. E nagy fájloknak összefüggő meglévő feladatköre van; ebben a körben nem keletkezett bennük új storage/import workflow vagy második algoritmus. A 773 soros repository kizárólag helyi DB/atomikus board parancs, a 767 soros PathRules tiszta domain, az 520 soros station_card egy koherens geometriatulajdonos és kártyarenderer. Nincs általános renderrefaktor; a mostani felelősséghatárokat a teljes boundary suite is ellenőrzi.

A panelgeometria miatti projektkapuhoz a végső ellenőrzés közben mind a hét kötelező PNG közvetlenül újranyitva: docs/references/source-of-truth/logo.png, onboarding.png, designnkovetelmenyek.png, checkin_visszaeses_panik.png, haladas_naptar_stat.png, eszkozok_12lepes_naplo.png, sponzor_profil_beallitasok.png. A meglévő közös WaterVisual panel- és gombtokenek maradnak; nincs új paletta, menü vagy képmotor-döntés. A két első app-PNG eltérése a még dekódolódó SVG-vízháttér volt; a teszt a csomag meglévő vg.waitForPendingDecodes API-jával várja a valódi hátteret, nem ír új referenciát. Teljes új összevetés folyamatban.

Friss lezárási részeredmény: mind a 31 r04 archívum ténylegesen újragenerálva; 2480 bejegyzés, a fejléc fingerprint mezőjén kívül minden fejlécadat és payloadbájt azonos (templates-parity.json). A húsz mechanikus lintjelzés javítása után teljes analyze: No issues found (149,8 s). Formátum változatlan. Az A 160 appminta/fázis, interleaved és rögzített 20 mp szintetikus timeline, valamint a B 320+38 valódi mentési appkontroll/fázis lezárva; összesítés és nyers források a summary.json és task riportok alatt. A C teljes célzott szerződéspróbái és négy méretválasztó esete sikeres. A 72 pixelkép végleges összevetése és a teljes regresszió/séma még függő.

Végleges pixelkontroll: artwork-parity-final.json mind a 72 képe bájtra egyezik az eredeti trace-v2 referenciával. Négy reprezentatív végső teljes/közeli PNG közvetlenül megnyitva (extended-2d-cinema1-alkony; extended-3d-cinema3-bridge-close és roads-close; basic-3d-cinema2-regi). A korábbi 70/72 hiba SVG-dekódolási readiness volt, a két érintett kép a valódi háttér kivárásával szintén exact; nincs új referencia vagy production grafikai módosítás.

## Végleges helyi kapu a commit/push előtt

- A01–A04, B01–B05, C01–C07 és ARC: DONE. Teljes független boundary-kör: 60/60 PASS, 20 fájl, boundary-final.log. Teljes analyze tiszta; a formátum változatlan.
- Build runner sikeres, a generált adatbáziskód diffje üres; a kiírt schema-v18 bájtra egyezik. DST-kontroll exit0. Python tooling: 25 release, 3 release-candidate, 7 human-candidate, 1 failed-evidence, 3 Android-evidence és 3 SVG próba sikeres a full-local-verification.log első részében. A későbbi sablonfrissességi megállást tényleges regenerálás és változatlan payload igazolja.
- A helyi széles, minden feature-re kiterjedő Flutter-kört 434 sikeres eset után szándékosan megszakítottuk. A két sink/shutdown hiba a megszakítás következménye; ez nem teljes sikeres tesztkör (local-broad-interrupted.log). A teljes 264 fájlos regresszió a végleges SHA online pre-build kapujában fut egyszer.
- D01 online része, D03 GitHub-regisztrációja és D04 átadása még függő. A buildet a teljes exact-SHA forrás/séma CI sikere előzi meg. A végleges forrás/journal commit után nincs új kódtervezési vagy mérési kör. A build utáni állapotot az átadási válasz és az Actions igazolja; a lefagyasztott forrásjegyzék nem állít előre sikert. D05: PENDING, USER ONLY, a prompt szerinti explicit fizikai átadás.

## Első online forráskapu, az első APK előtt

A 18ca967 jelölt run48694211889 teljes Flutter-köre1092 siker / 1 hiba; az APK-build kimaradt. Az egyetlen v5_page_flow_test a régi preview-középpontra koppintott, amelyet az új fit-sorral magasabb Fényszövő-panel takar. Helyben ugyanaz a RED. Kompakt test-only szerkezeti kapu: tulajdonos a meglévő UI-flow teszt; az új kamera/gesztusmotor helyett a meglévő kameranyilat és BoardCamera.project/cellAt szerződést használja. A kiválasztott cella, panelbezárás, lerakás és törlés elvárásai megmaradnak. Production-kód, asset és séma változatlan. A célzott GREEN1/1 PASS, az egyfájlos analyze tiszta (44,6 s); új jelölt-SHA ezek után készül. A régi SHA-t nem futtatjuk újra és a foglalását nem töröljük; aláírt APK-k száma továbbra is0.
