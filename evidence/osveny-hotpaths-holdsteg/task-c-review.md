# C – független kódreview

Forrás: `HAJNAL_OSVENY_KAMERA_LERAKAS_HOLDSTEG_PROMPT.md` teljes §4, a közös acceptance C01–C07 és architektúrakártya, `task-c-investigation.md`, az aktuális production diff és kapcsolódó régi/új tesztek. Alap: `89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8`; ez munkafadiff-review, nem végleges commit vagy futtatott teszteredmény.

A változás a meglévő bounded keresés eredményéből választ exact, kapcsolható vagy determinisztikus szabad-portos állomáshelyet. A typed eredmény ugyanazon tranzakcióból érkezik; a méretválasztó olcsóbb, DFS nélküli geometriai read modelt kap.

## Javítandó

1. **P1 – Az elavult revízió más eredményt ad a két store-úton.** `lib/features/milestones/data/water_board_repository.dart:396`.

   A `_deploy` csak `strictRevision || state.stations.isEmpty` esetén utasítja el az eltérő `expectedRevision` értéket. `deployStationResult` nem ad strict flaget (`:538`), míg `deployRevisioned` ad (`:555`). Meglévő Kilátó mellett ezért egy másik állomás sikeres konkurens lerakása után a non-revisioned hívás elavult `expectedRevision` értékkel is újabb állomást commitol; ugyanaz a korábbi snapshot a revisioned úton `staleRevision` eredményt ad és nem ír.

   Reprodukciós szerződés: rootot tartalmazó pályáról `base = load()`; másik állomás telepítése növeli a revíziót; ezután Holdstég telepítése `expectedRevision: base.revision` értékkel. Mindkét publikus tárolási úton ugyanazt az atomikus revíziós védelmet és typed okot kell ellenőrizni. A már meglévő azonos állomás idempotens visszatérése külön megtartható.

   A javításnál a controller utakat is együtt kell vizsgálni: a revisioned controller egyetlen frissítési/újrapróbálási ágat tartalmaz (`water_controller.dart:1059`), a reloadoló ág nem. A §4 szerinti azonos szemantika nem igazolható csak az egyik repository guardjának tesztelésével. A jelenlegi új race-teszt csak revisioned stale eredményt és `expectedRevision` nélküli idempotenciát fed; a páros, elavult expectedRevision teszt hiányzik.

2. **P2 – A korai typed elutasítások oka hiányzik a műveleti trace-ből.** `lib/features/milestones/application/water_controller.dart:930`, kapcsolódó repository visszatérések: `water_board_repository.dart:369`, `:385`.

   Például Kilátó nélküli Holdstég-lerakásnál a repository helyesen `missingRoot` eredményt ad, de a `candidates_end` eseményig nem jut el. A controller általános commitága ezután csak `diagnosticState()` adatot küld a `rejected` sorhoz. Ebben nincs a typed failure, így az exportból a §4 által kért `rejectedReason` hiányzik. A közvetlen controller inputellenőrzés már elküldi az okot; a repository eredményéből érkező missingRoot/stale/invalidGeometry esetek nem mind kapják meg ezt.

   A legkisebb javítás a tényleges typed failure továbbítása ugyanabba a meglévő elutasítási sorba, új logger vagy új keresés nélkül. Célzott recorder-próba kell legalább a repositoryból érkező `missingRoot` és `staleRevision` esetre; hiányzó számítási szakaszokat nem kell kitalált idővel/számlálóval helyettesíteni.

## Átnézett és további konkrét hibát nem mutató részek

- Az anchor-sorrend sorfolytonos maradt. A `cinemaCandidates` exact-only wrapper megmaradt, az exact ág ugyanazt a `_choose(options.length)` utat használja. Az eredeti 8/50-es mentett, sorrendes oracle és a minden-index repository teszt létezik; ezeket ebben a reviewban nem futtattam.
- A kiválasztott méret keresése továbbra is `milestone.distance` mélységig megy. A fallback ugyanannak a nullable minimumnak az eredményét használja, nincs második vagy mélyebb DFS. A logikai 14×14 tábla szerepel, kamera/HUD paraméter nem kerül a domainbe.
- A preview-val átfedő jelöltek külön listákban maradnak. Más kompatibilis footprint esetén a preview megmarad; elvetésre adott döntés csak sikeres eredmény után kerül a controllerbe. A tranzakció nem ment preview tile-t és nem von le készletet. A triggerrel injektált rollback tesztek mindkét controller-útra jelen vannak.
- A szabad cellák száma csak táblán belüli, egyedi foglaltságból készül. A boardFull/noFootprint/noCompatiblePort okok elkülönülnek; a méretválasztó automatikus méretváltás nélkül tiltja az alkalmatlan méreteket. A nyers méret-fit nem indít bounded távolságkeresést.
- Az állomásinsert, reachability/reward írás és revízió ugyanabban a meglévő SQLite-tranzakcióban maradt. A jutalom megnyitása továbbra is a ténylegesen elért állomásokra történik. Sikeres távoli free-port fallback és valóban kapcsolt single-hole kontroll is szerepel a tesztekben.
- A nagy, zárt snake régi tesztjének átírása indokolt: nem teljesen foglalt táblát fedett, így az új szerződés szerinti fallback sikere nem korábbi adatvédelmi assertion fellazítása; a tile/stock megőrzése továbbra is ellenőrzött.

## Határ és döntés

A két findingot root és `review_trace_v2` megkapta. Az első a C04/C06/C07 megfeleléshez javítandó; a második a kért C06 trace-szerződés hiánya. A többi felsorolt követelmény kód- és tesztolvasással vizsgált, nem frissen futtatott bizonyíték. C átadására ezért ebből a reviewból nem adható teljes megfelelési állítás.

Nem módosítottam production vagy tesztkódot; kizárólag ezt a riportot írtam. Nem futott Flutter/Dart, teszt, build, commit vagy push. A méretválasztó új screenshotja még nem volt jelen, ezért a végső vizuális elfogadás és a natív regressziós eredmények a főszál integrációjánál ellenőrzendők.
