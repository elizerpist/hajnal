# C vizsgálat – Holdstég-jelöltek, típusos eredmény és méretválasztó

Pontos vizsgált alap: `89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8`. Forrás: a jóváhagyott `docs/implementation/merfoldkovek/HAJNAL_OSVENY_KAMERA_LERAKAS_HOLDSTEG_PROMPT.md` §4 és `evidence/osveny-hotpaths-holdsteg-acceptance.md` C01–C07. Ez önálló, csak olvasó forrásvizsgálat; az egyetlen írt fájl ez a jegyzet. Nem futott Flutter/Dart CLI, nincs alkalmazáskód-, teszt- vagy mentésmódosítás.

A meglévő architektúrakártya helyes: egy `PathRules` kereső; egy repository tranzakció; controller által birtokolt feature-állapot; a UI csak kapott méretállapotot jelenít meg. A Flutter-specifikáció §5 az elnyert és bemutatott jutalmat külön tartós állapotként kezeli; az új fallback nem kerülheti meg a hálózati elérhetőséget. A részletes specifikáció §9, a közvetlenül megnyitott `docs/references/source-of-truth/haladas_naptar_stat.png`, valamint a meglévő `html-prototypes/app-shell/index.html` mérföldkő-galéria (2324–2339) nem tartalmazza a Flutter méretválasztó új státuszainak viselkedését; itt a jóváhagyott §4 és a valódi `_sizeButtons` a mérvadó. Nincs új grafikai terv.

## 1. Jelenlegi út és a változás határa

- `domain/path_rules.dart:401–578`: `cinemaCandidates`. Egyszer, soronként (`y`, majd `x`) bejárja az egész 14×14 logikai táblát. A preview-t/ütközést a 464. sorban, a kifelé eső kapukat a 468–471. sorban, az összeférhetetlen geometriát a 473. sorban szűri. A 548–569. sor keresése a meglévő `milestone.distance` mélységig fut; **minimum** szükséges utat keres, nem tetszőleges, pontosan D hosszú kitérőt. Csak `search(0) == distance` kerül az eredménybe (571).
- A detached-road és station-hub alsó korlátok (415–450, 477–545) a korábbi elérhetőségi javítás részei. Ezeket, az orientációk és frontier sorrendjét ne írja át ez a feladat.
- `data/water_board_repository.dart:338–448`: mindhárom publikus deployment ugyanabba az atomikus `_deploy` metódusba érkezik. A jelenlegi `BoardCommit(false, ..., null)` több külön elutasítást mos össze. A `deploy` és `deployStation` a `.cell` kiemelésével még ezt az egy bitet is elveszti (450–478); a `deployRevisioned` megtartja a commitot (480–497).
- `application/water_controller.dart:906–1043`: a revisioned és a régi reloadoló út is általános „nincs elérhető hely” szöveget ad. A revisioned út stale base esetén egyszer frissít és próbál újra (959–964). A két ág közös okfordítást igényel, nem két külön heurisztikát.
- `presentation/water_page.dart:1038–1089`: `_sizeButtons` mindegyik engedélyezett méretet azonnal indítható gombként mutatja. A kiválasztott méretet megőrzi a controller; siker után csukódik a panel. Nincs méretenkénti elérhetőségi read model.
- `data/water_board_repository.dart:539–578`: kizárólag `_refreshReachability` jelöli reachednek az állomást és ad jutalmat. Ez marad az egyetlen út. A mentett earned/shown halmazt a fallback nem törölheti és nem bővítheti találgatással.

## 2. Konkrét minimális zero-exact-3 reprodukció

```dart
final roads = [const WaterTile(13, 7, TileType.straight, 0)];
const root = StationFootprint(Cell(12, 7), 1, key: 'lookout');
// Kért állomás: moonDock, size: 3; preview: null.
```

Ez szabályosan előállítható játékállapot: a Kilátó `(12,7)` a jelenlegi `rootCandidates` megengedett pozíciója; utána a keleti kapu mellé `(13,7)` vízszintes út rakható. A root nem a tiltott `(13,7)` keleti peremen áll.

| Számláló / tulajdonság | Várható érték |
|---|---:|
| `PathRules.geometryValid(roads, stations: [root])` | true |
| foglalt / szabad játszható cella | 2 / 194 |
| nem átfedő 3×3 footprint | 138 |
| legalább egy táblán belüli kapuval rendelkező footprint | 138 |
| geometriailag kompatibilis 3×3 footprint | 135 |
| bounded kapcsolható / exact-3 | 0 / 0 |
| első sorfolytonos kompatibilis anchor | `(0,0)` |

A root eléri az EW utat. Az út keleti vége a táblán kívül van, és a hálózatnak nincs in-board frontierje. Egyetlen kompatibilis jelölt sem ér hozzá nyitott porton ehhez a hálózathoz; ezért minden keresés a 0. szinten elfogy, nem lehet exact-3. A `(0,0)` 3×3 hely szabad, négy táblán belüli kapuval rendelkezik és geometriailag kompatibilis. Az új szerződés szerint itt determinisztikus szabad-port fallback kell, `reached=false`, új Holdstég-jutalom nélkül.

A footprint- és kompatibilitásszámokat a forrás képleteitől független, ideiglenes Python-számolás ellenőrizte; a nulla keresési eredmény a frontier hiányából következik. **Nem natív Dart teszteredmény:** ezt a pontos fixture-t a bevezetendő Dart regresszióban is assertionökkel kell igazolni. Ugyanennek a requestnek más pan/zoom, kompakt/fullscreen, valamint offscreen `(0,0)` mellett ugyanaz az eredménye kell legyen.

Külön kell egy olyan zero-exact fixture is, amelynél van `search(0) = 0/1/2` eredmény: az igazoltan kapcsolható ág elsőbbségét ez teszteli. A fenti zárt-végű fixture ezt szándékosan nem helyettesíti; determinisztikus free-port fallback bizonyítéka.

## 3. Legkisebb teljes közös keresőváltozás

1. A jelenlegi jelöltpasszt kell kibővíteni egy immutable, típusos vizsgálati eredménnyel. A kiválasztott méretre ugyanabban a passzban gyűljön a szabad négyzet, in-board portos, geometriailag kompatibilis, bounded kapcsolható (`search(0) != null`) és exact (`== distance`) lista/számláló. Az egyszer már kiszámolt nullable minimum maradjon meg; ne induljon második, mélyebb DFS a fallback kedvéért.
2. A `cinemaCandidates(...)` publikus metódus maradjon **exact-only kompatibilitási wrapper** ugyanennek a keresőnek az exact listájára. Sok valódi szabályteszt és determinisztikus fixture használja; nem szabad mindegyiket fallback listára átértelmezni.
3. Ha a jelenlegi preview-szabállyal van exact lista, a sorrend és a repository `_choose(options.length)` hívása maradjon pontosan a régi. Ne legyen új sort, set-átépítés, random hívás vagy más tie-breaker az exact ágon.
4. Exact hiányában a már kiszámolt kapcsolható lista első sorfolytonos eleme, ennek hiányában az első kompatibilis, legalább egy in-board kapus elem választható. A fallback determinisztikus, nincs szüksége új RNG-re. A `null` keresési eredmény csak annyit állít: a meglévő korláton belül nincs igazolt kapcsolat; nem bizonyít örök elérhetetlenséget.
5. A preview-val átfedő jelölteket se dobja el végleg a passz: külön listába/számlálóba kerüljenek. A régi, preview-t megőrző exact lista változatlanul nyerjen. A preview csak akkor áldozható fel, ha nélküle nincs megfelelő hely; ebből legyen explicit `discardPreview` döntés. Ne kerüljön a preview mentett tile-ként a foglaltságba, és ne változzon a stock.
6. Az összes megengedett méret elérhetősége csak footprint/port/geometria vizsgálatot igényel, DFS-t nem. Ha ez ugyanabban a közös passzban készül, a loop sorfolytonos anchor → megengedett méret lehet; a kiválasztott méret exact listája így ugyanabban az anchor-sorrendben marad. Alternatív kisebb implementáció lehet közös cheap footprint-scan + kiválasztott méret bounded vizsgálata, de ne legyen új, más szabályú UI/controller kereső.

A root-specifikus meglévő `rootCandidates` szabályát is meg kell őrizni: keleti kapuja miatt az x ciklus szándékosan `< WaterBoard.size - size` (244), nem a reward-állomások `<=` határa. A root telepítését ez a feladat nem lazíthatja kifelé nyíló, új gyökérre.

## 4. Típusos okok és API-migráció kevés fake-átírással

Tiszta adat kerüljön a meglévő `domain/water_view_data.dart` fájlba; az architektúrateszt szerint itt nincs import, PathRules vagy tárolási függőség. Minimális szükséges típusok: deployment-kimenet/ok enum, kiválasztott cella és méret, fallback fajta, preview-elvetési döntés, számlálók, méretenkénti elérhetőség. A repository commit hordozza ezt a typed kimenetet a meglévő `previousRevision/state` mellett. Reset/delete miatt nem kell új, általános hibakeretrendszer.

Szükséges külön logikai okok: `boardFull`, `noFootprintForSize`, `noCompatiblePort`, `missingRoot`, `recoveryRequired`/érvénytelen meglévő geometria, `staleRevision`, `invalidSize`; invalid key/busy külön controller-precondition, tárolási kivétel továbbra is tárolási hiba. Nem kell „distanceMismatch” végső elutasítás: erre szolgál a fallback.

**Javasolt migráció:** additív, typed deployment endpointok (`deployResult`, `deployStationResult`) az aktuális store-szerződésekben; a jelenlegi `Cell? deploy/deployStation` maradhatnak régi hívók vékony `.cell` wrapperjei ugyanarra a `_deploy` tranzakcióra. A `deployRevisioned` ugyanazt a typed okot kapja. A controller mind a revisioned, mind a reloadoló ágon typed eredményt fogyasszon, ugyanazzal az ok→üzenet/state fordítóval. Ezzel nem kell több tucat közvetlen repository-teszt és renderfixture nullable hívását átírni.

Ne legyen olyan adapter, amely a `null` eredményből utólag „nincs hely”-et talál ki. Egy nullable visszatérésből **nem rekonstruálható az atomikus hibaok**; a friss load állapota közben már változhatott. A módosítható legacy/controller út is tényleges typed repository-eredményt igényel. Opcionális capability csak akkor elfogadható, ha minden állomást valóban telepítő store implementálja; a hiányzó typed út nem kap általános no-space fallbacket.

Kis fake-határ:

- `test/milestones/water_page_test.dart`: `MemoryBoard` valóban deployol; ide kell egyszer a typed implementáció, az örökösei ezt megkapják (`DelayedResetBoard`, `FlakyBoard`, `_ErrorsBoard`).
- `test/milestones/v7_frontier_test.dart`: `FrontierStore` és `RejectedStationStore` valódi telepítési fake; a `_WidgetStore` örökli. A visszautasító fake adjon explicit typed okot, ne egy helykereső másolatát.
- `test/milestones/v6_station_controls_test.dart`: `_RecordingBoard` valóban deployol; typed sikert adhat a meglévő rögzített anchorral.
- Sok renderer-only store `noSuchMethod`-ot használ, és nem indít deployt: ezekhez nincs új viselkedés. A két explicit teljes renderstub (`v3_board_view_test.dart`, `v4_station_card_widget_test.dart`) új kötelező base-method esetén csak kicsi typed stubot igényel; ne kapjanak saját keresőt.
- `RevisionedBoardMutationStore` production implementációja csak a repository; a repositoryt öröklő `DelayedRepository` nem írja felül a deploymentet. A reset/delete fake-szerződés maradjon érintetlen.

Revíziós részlet – az előzetes javaslatot a végrehajtási review pontosította: a §4 szerinti két store-út azonos typed eredményt kell adjon, ezért az elavult expectedRevision mindkét repository-úton `staleRevision`, írás nélkül. A korábbi legacy stale-other engedmény erre a feladatra felülírva. Mindkét controller ugyanazzal az egyszeri frissítéssel/újrapróbálással adhat friss kérést. Az azonos kulcsú állomás ismételt, friss revíziójú vagy expectedRevision nélküli hívása idempotens siker a meglévő anchorral, új írás és revision bump nélkül. A régi v4 tesztet ehhez a kifejezett szerződéshez kell igazítani.

## 5. Preview, mentés és reward invariánsok

- `_deploy` a tranzakció **friss** állapotából vizsgáljon; előzetes size-picker státusz csak tájékoztatás. A kiválasztott helyet ugyanott kell újraellenőrizni és beírni.
- A preview célját a controller ne törölje a request indításakor. Csak alkalmazott commit után, a megkapott typed döntésnek megfelelően vagy a friss geometriai érvénytelenség miatt törölhető; egyébként maradjon. A controller jelenlegi `_commitBoardMutation` siker és kudarc ágában is kitakarít érvénytelenné vált targetet (843–859): a puszta helykeresési kudarc nem tüntetheti el a változatlan, érvényes preview-t.
- Stock, tile-sorok, `placementSerial`, seed, korábbi állomásanchorok és earned/shown változatlanok; sikeres deployment egyetlen station insert + reachability/reward + egy revision bump. Hiba/exception teljes rollback.
- Unconnected fallbacknél `StationState(..., false)` marad, és csak `_refreshReachability` oldhatja fel. Korábban megszerzett reward halmaz megőrzendő; a megnyithatóság továbbra is megköveteli a jelenlegi elérést (`canOpenStation`, controller 266–285).

## 6. Méretválasztó és megismételhető állapotteszt

A controller adjon immutable `size → availability` read modelt a megnyitott állomáspanelnek. Cache-kulcs: tényleges topológia/állapot és állomáskulcs; kamera, zoom, HUD, panel újrarajzolása ne indítson keresést. A footprint-vizsgálat nem igényli a rekurzív distance-keresést. A UI ne kapjon `PathRules` importot.

A `_sizeButtons` tartsa a jelenlegi sorrendet, 56 széles gombokat és képelőnézetet; a státusz legyen rövid szöveg/semantics, ne csak szín. Példa: `1×1 · elfér`, `2×2 · nincs összefüggő hely`, illetve `3×3 · útport nem illeszthető`. Nem megfelelő méret nem telepít és nem vált át másikra. Az általános mentési hibaszöveg nem helyettesíti ezt. Friss typed visszautasítás frissítse a panel állapotát akkor is, ha a korábbi snapshotban még elfért.

**Töredezett, nem tele fixture:** a 0., 2., …, 12. sor minden cellájára `straight, turns=1` (NS), kivéve `(0,0)` Kilátó és `(1,0)` `curve, turns=3` (SW). Más sor üres. Geometria érvényes; 98 szabad cella; szabad footprintok 1/2/3 méretre `98/0/0`, kompatibilis footprintok `97/0/0`. Itt 1×1 elfér, 2×2/3×3 nem; **nem boardFull**. A számok független Python-geometriaszámolás eredményei, natív regresszió szükséges.

**Tényleg tele fixture:** `(0,0)` Kilátó, a többi 195 cellán `straight, turns=0` (EW). A root és a sorok portjai kompatibilisek, minden cella foglalt: `freeCells=0`, kizárólag ez jogosít boardFullra. A határ 14×14 játszható világ, nem a viewport.

## 7. Megőrzendő tesztek és kötelező új kapuk

| Követelmény | Meglévő védelem / új regresszió | Jelen státusz |
|---|---|---|
| C01 exact lista/sorrend | `alkony_iii_candidates_test.dart` mentett oracle; `cinema_repository_test.dart:200` minden indexhez `_choose`; `v6_disconnected_candidate_test.dart` detached hub / D=2,3,4 | vizsgálva, implementáció NOT DONE |
| C02 két fallback ág | a fenti edge-root fixture + külön bounded-connected zero-exact fixture; pan/zoom/offscreen invariancia | fixture javaslat kész; natív futás NOT DONE |
| C03 preview | meglévő `v3_edge_cases_test.dart:96–145` exact-preview kizárás marad; új utolsó footprint preview-val; hiba közben preview megmarad, sikerrel együtt eltűnik, stock azonos | NOT DONE |
| C04 typed okok | fragmented 98/0/0, full 0 free, free-square/incompatible-port, missing-root, recovery, invalid-size, invalid-topology, stale/reset | NOT DONE |
| C05 méret UI | `v6_station_controls_test.dart`, `v7_frontier_widget_test.dart`; új compact/fullscreen, nagy szöveg, elfér/nem fér/port és stale panel, reprezentatív screenshot | NOT DONE |
| C06 két API | ugyanazon fixture-mátrix repository `deployStationResult` és `deployRevisioned`, typed nem-revisioned controller fake; boundary: egy kereső, UI-ban nincs PathRules/DB | NOT DONE |
| C07 mentés/jutalom | `v4_station_repository_test.dart`, `v6_domain_repository_test.dart`, `v7_station_repository_test.dart`, `r02_atomic_placement_test.dart`; mindkét fallbacknél before/after adatok, concurrent same/other key, reward-trigger rollback | NOT DONE |

Fontos régi elvárásváltozás: `v3_edge_cases_test.dart:41–83` „full compatible board” esete valójában egy alsó fél táblát betöltő, lezárt snake (>100 út), fent nagy szabad területtel. Az exact wrapper továbbra is üres listát adhat; az új **repository deploymentnek** viszont kompatibilis fallback esetén sikerülnie kell. Ezt a tesztet ne tartsuk életben hamis boardFullként. Hasonló `isNull` elvárást csak az adott ok ellenőrzése után szabad változtatni: root hiánya, tényleges ütközés, reset vagy rollback továbbra is elutasítás.

Nem javasolt: DFS mélységemelés; második kereső a controllerben/UI-ban; viewport alapján foglaltság; automatikus méretváltás; előzetes preview-törlés; nullból kikövetkeztetett hibaok; renderer/asset módosítás; teljes fake-store család átírása. A boundary-suite bővítése a tényleges C-implementáció előtt szükséges.

## Ellenőrzési korlát

Források és hívók közvetlenül átnézve; a jelöltpassz két számlálófixture-jének matematikai geometriaellenőrzése megtörtént. Natív Dart/Flutter teszt, screenshot és teljesítményfutás nem történt ezen az ágon ebben a részfeladatban. A C funkció nincs implementálva vagy elfogadva; a jegyzet végrehajtási javaslat, nem sikerjelentés.
