# Ösvény trace-v2 – végrehajtási és átvételi jegyzék

Alap: `63515fa00f9e59621ed21be381e4e32d7b2f2b10`, `origin/design/hajnal-osveny-trace-v2`; új, kezdetben tiszta `.worktrees/osveny-trace-v2`, `feat/osveny-trace-v2`. A korábbi munkafák, helyi bizonyítékok és az `087096cd626f` HUMAN APK megmaradnak.

Jóváhagyott terv: `docs/implementation/merfoldkovek/HAJNAL_OSVENY_TELJES_ADATFOLYAM_ES_LAG_PROMPT.md`, a felhasználó kifejezett végrehajtási megbízása. Ez a jegyzék a teljes A/B/átadási hatókört követi, nem részfeladat-átadás.
Elolvasva az AGENTS.md, a Flutter-specifikáció és a részletes alkalmazásspecifikáció; releváns §§5, 14, 16 / §§2, 9. Referencia: `docs/references/source-of-truth/haladas_naptar_stat.png`, közvetlenül megnyitva. A legutóbbi Alkony III mérési fejezet és az új terv telefonos tényei a bemenet; a teljes journalt a terv kifejezett utasítása szerint nem olvassuk újra. Nincs új grafikai vagy navigációs döntés.

## Architektúrakártya

- Egyetlen capture-, művelet-, óra-, terminálisállapot- és exporttulajdonos: a meglévő `application/board_diagnostics.dart`. A kézi felvétel megkülönböztetett az automatikus placement-trace-től; a másoló kizárólag az aktuális/legutóbbi lefagyasztott kézi snapshotot kapja.
- Tartós állapot/írási út változatlan: UI intent → WaterController → WaterBoardStore/WaterBoardRepository → SQLite. Nincs új mentés, séma, reset vagy domain-szabály.
- A `BoardDiagnosticConsole` csak start/stop/copy intentet ad; a meglévő aszinkron report-szerializálás készít teljes, rendezett, verziózott exportot. A rövid panelösszegzés megmarad. A teljes trace exportkorlátja 256 KiB, a gyűjtés is korlátos; minden csonkulás művelet/szakasz/frame azonosítóval explicit. A korábbi 8 KiB rövid legacy másolat nem a kézi trace exportja.
- A `DiagnosticFrameTimings` az egyetlen engine-adapter. Nyers frame number/engine timestamps külön, unpaired; alkalmazásóra-kivonás vagy fizikai megjelenés állítása nincs. Capture-generáció védi a callbackeket.
- A tényleges inputok meglévő tulajdonosai: `_TracedControl`, WaterController kameraágai, a kompakt oldal meglévő ScrollNotification útja, WaterPage/RewardPage meglévő route-ja. Új gesztus nem készül.
- A meglévő `BoardDiagnosticProbe` közös layout/paint határként bővül. BoardFrame csak a teljes eredmény elkészülése után jelent időt. A DuskSurface és partfestő kizárólag aggregált mérési callbacket kap: union/contour/contains/mesh/record, nincs per-szegmens napló vagy megváltozott grafika.
- Optimalizálás csak a működő méréssel, külön visszavonható commitban, egyetlen igazolt irányban. A korábbi elsőhúr-normál rövidítés tiltott. A geometriai oracle, negatív példák és tényleges 2D/3D appképek védik a paritást.
- A renderer/view meglévő nagy fájljai a renderkompozíció és életciklus tulajdonosai; a változás csak mérési határ. A report formázása tiszta alkalmazásrétegbeli függvény; nem kerül tárolási workflow a UI-ba. A kapcsolódó feladatok közös capture- és revízióállapotot használnak, ezért inline, sorrendben hajtjuk végre őket.

| ID | Forrás | Terület | Elfogadási feltétel | Igazolás | Állapot |
|---|---|---|---|---|---|
| BASE | user exact SHA | git/worktree | pontos alap, elkülönített tiszta munkafa, korábbi bizonyítékok megőrzése | git státusz/HEAD | DONE |
| T01 | A1 | recorder/console | automatikus trace mellett is valódi kézi start; másolás aktuális/frozen kézi ablak, felvétel nélkül explicit üzenet | valódi UI clipboard, lejárat | DONE |
| T02 | A1 | recorder/export | schema/capture/state/SHA/mód/környezet/óra/budget/számlálók; összegzés + teljes rendezett szakaszok, explicit korlátvesztés | exporter unit + clipboard trace | DONE |
| T03 | A1–2 | recorder/controller | üres ablak első inputja; op/capture/revízió egyezés; superseded/cancel/error/timeout/outside/empty/draw végállapot | egymást felülíró és késő callback tesztek | DONE |
| T04 | A3 lerakás | repository/controller/frame/probe | queue/DB/rules/write/publish/notify/frame-wait/frame/build/layout/assets/surface/paint/postframe külön; helyes cél/revízió | DB + valódi lerakás trace | DONE |
| T05 | A2–3 kamera | kamera/kompakt scroll | valódi nyilak, +/- és létező görgetés start/update/end, DB nem alkalmazható | UI/semantics/scroll/empty ablak | DONE |
| T06 | A3 kép | WaterPage/RewardPage/probe | hozzáférés/push/builder/frame/provider/ready/paint/animáció/close/map külön; hideg/meleg/hiba/korai close | tényleges board/reward tap + route tesztek | DONE |
| T07 | A3 surface | renderer/surface | ok/hit/miss, union/contour/contains count+idő, mesh és képrecord aggregálva | célzott mérési teszt, idle költségellenőrzés | DONE |
| T08 | A4 | frame adapter/export | monoton appóra, nyers egyedi engine frame-ek külön, unpaired statisztika/budget/drop | adapter/recorder tesztek | DONE |
| T09 | user / bázis | grafika/mentés | assetek, rajz, kamera, hit-test, domain és mentés változatlan | git diff + boundary + oracle + appparitás | DONE |
| M01 | B első pont | production route | egy másolt ablakban place/pan/zoom/photo open/close; auto→manual, idle/expired/cold/warm/empty/superseded is | app belépési ponton clipboard | DONE |
| M02 | B kontroll | fixture/hám | 8/50 út, azonos 4 állomás/seed, Régi/Alkony, 1×/2×, same/changed cellák, 0,5×/196 kontroll; cél n=10, tényleges n/környezet leírva | nyers szintetikus mérések és összesítés | DONE |
| P01 | B javítás | csak igazolt tulajdonos | egy igazolt kis változás külön commitban vagy INCONCLUSIVE mérős jelölt; valódi topológia invalidál, paritás kötelező | azonos előtte/utána + 33 oracle/14 negatív/2D3D | DONE |
| D01 | B átadás | meglévő journal | exact alap/jelölt, eredmény/n/nyers adatok/nyitott ok/telefonos lépések commitolva és pusholva | commitra mutató journal | DONE |
| D02 | B átadás / home AGENTS | HUMAN | normál aláírt main.dart APK az aktuális SHA-ból, rátelepítési metadata/hash, közvetlen link és fluvi fájl | rendes online kapuk + helyi APK vizsgálat | PARTIAL |
| D03 | user | fizikai telefon | tulajdonosi telefonos átvétel | kifejezetten későbbi felhasználói teszt | BLOCKED |

D03 felhasználó által vállalt későbbi elfogadás. Igazolatlan gyorsulás nem blokkolja a kész mérős HUMAN átadását; nem készül általános renderrefaktor.

## Helyi igazolás

- T01–T03/T05–T08/M01: a valódi HajnalApp clipboard és recorder/route regresszió, automatikus → kézi → lejárt → új tétlen ablak; késő callback, limit és terminális eredmény tesztek.
- T04: a teljes út-DB/frame/surface trace igazolt; a végső state-publication kezdőhatár külön [piros](trace-v2-publication-red.log) → [14 zöld teszt](trace-v2-publication-green.log) kontrollal igazolt.
- T09: nincs asset/Android/workflow/dependency/séma változás; 33 oracle +14 negatív példa, diagnosztika be/ki paritás, 180 világpont. A végső 72 appkép bájtra egyezik az alappal; a korábbi hideg 71/72-es helyi jegyzék megmaradt.
- M02/P01: 320 UI +160 lefedettségi kontroll, kombinációnként n=10; részletek és korlátok: [mérési jegyzék](osveny-trace-v2/README.md). Nincs optimalizálási próba/bent hagyott változás; telefonos gyorsulás INCONCLUSIVE. Optimalizálás utáni n=0, ez a terv szerinti mérős átadás.
- D01: a journal és nyers megosztható adatok commitolva és pusholva: `1ffb29bfce0b43f710885cb4112259b2427990b6`; alkalmazás `f2ab0667701df38602af282b5568d8afbf13b145`.
- D02: a normál HUMAN-kapu [128. futása](https://github.com/elizerpist/hajnal/actions/runs/48666820109) 1020 sikeres / két elavult túlcsordulási teszttel megállt. A kapacitásfüggő teszthám-korrekció 12/12 helyi tesztje és elemzése zöld; production-kód változatlan. A következő build és a fluvi-letöltés még hátravan. D03 a felhasználó által kifejezetten későbbre vállalt fizikai elfogadás.
