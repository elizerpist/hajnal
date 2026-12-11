# Ösvény renderrefaktor végrehajtási terv

> Agentic workers: executing-plans, TDD és structuring-apps. A felhasználó által végrehajtásra jóváhagyott terv: docs/implementation/merfoldkovek/HAJNAL_OSVENY_RENDER_REFAKTOR_PROMPT.md.

Goal: valódi főmenü-belépési shell, kamerától független világ-előkészítés, lokális terrain delta és közös száraz fedés; azonos mentésű diagnosztikai A/B egyetlen HUMAN jelöltben.

Architecture: A DB és WaterController marad a tartós és szerkesztési állapot egyetlen gazdája. A render előkészítés külön, revision/ticket alapján publikált világjelenet; a BoardFrame kizárólag kamera/projekció/érintés-pillanatkép. A ForestBlockCache lokális fragmentumai és DuskMaterials változatlan assetjei az egységes terrain bemenetei. Paint csak kész maszkot/picture-t/éleket használ.

Tech: meglévő Flutter/Dart, nincs új függőség, Ubuntu proot teszt, kizárólag online APK.

## Források és korlátok
- Exact bázis: b68be8a3531a86ac4967f2e5fc992f86b9d42e79, parent/testelt app 79200e6ca7010c498256e8b9f96bc69733e0765c.
- Követelménygazda: evidence/osveny-render-refactor-acceptance.md.
- Referencia: teljes közös térképjournal; Flutter specifikáció §§2,5,13–16; korábbi specifikáció §§2,3,9,21,25–26; hét source-of-truth PNG megtekintve. Nincs HTML/artwork redesign; a valódi komponensek Flutter Canvas-rendereiben vannak.
- Előző memoizáció nem elég; elsőhúr-normál tiltott; víznyílás, UV, normál, út és hit-test kötelező.
- Minden forrásteszt, mérés és journal commit/push a végső HUMAN előtt. Egy aláírt jelölt, majd csak artifactellenőrzés/átadás/STOP.

## Állapot és tulajdonos
| Állapot | Egyetlen gazda / írás | Élettartam |
|---|---|---|
| mentés, készlet, állomás, jutalom | meglévő WaterBoardStore tranzakciók | tartós |
| kamera, preview és intent | meglévő WaterController / BoardFrame | route / edit |
| belépési ticket és státusz | külön entry/preparation koordinátor | route/téma/revízió |
| SVG/raster erőforrás | ForestPictureCatalog | bounded route cache |
| száraz maszk, part, retained darab | terrain cache a ForestGround mellett | world/material változat |
| kártya/HUD | meglévő card cache és komponensek | kamera / megváltozott adat |

## Végrehajtás / fájltulajdon

- [x] 1. Referenciateszt és baseline: root, új test/milestones/render_refactor_* hám és evidence/osveny-render-refactor; azonos 0/8/50 út, állomások, seed, nézetek, n>=10, őszinte software/phone jelölés. Rögzített kivágások és víz/sziluett negatív kontroll.
- [x] 2. Belépés és WorldScene/CameraFrame: külön worker, lib/app/hajnal_app.dart; water_page.dart; water_board_view.dart; forest_picture_catalog.dart; új entry/world preparation egységek és saját tesztjeik. Először boundary RED. Főmenü előtt armed capture továbbvitt token; shell előtt nincs szinkron világ; stale ticket nem publikál. Kamera nincs topology/assets kulcsban; álló világot vízeffekt nem repaintel. Diagnosztikai régi/új renderkapcsoló külön a Régi/Alkony grafikától. A ForestGround számára `usePreparedTerrain` bool (default true); régi kontroll false. Ugyanez a WaterBoardView paraméter a hámhoz, productionban diagnosztikai választó adja.
- [x] 3. Terrain delta és fedés: külön worker, forest_geometry.dart; forest_terrain.dart; dusk_surface.dart; dusk_shore_painter.dart és új terrain előkészítési fájlok/saját tesztek. Először boundary+behavior RED. Meglévő fragment/topológia/port a forrás; csak ténylegesen függő darab/él újraépül, távoli identity marad. Közös száraz maszk determinisztikus fedés, abszolút shader; nyílt víz sértetlen; preview külön delta. A `ForestGround.usePreparedTerrain` kapcsoló false ága a jelenlegi render kontrollja, egyszerre egy út fut. Minden geometriai munka paint előtt. Közölt stats: touched/reused chunk/edge, rebuild reason, duration. Árnyék/hit-test/mentés változatlan.
- [x] 4. Root integráció: új és régi ugyanazon hám, n/median/p95 és számlálók; seam crop ugyanazon koordinátáról; klasszikus/basic/2D kontroll; valódi store/route/preview/stale/Holdstég és teljes boundary. Review és célzott javítások inline.
- [ ] 5. Root delivery: teljes analyze/format/sablon/séma/regresszió (exact SHA CI a build előtt), journal és elfogadási jegyzék őszinte lezárása. Feature push, manuális HUMAN workflow branch+versionCode frissítés a korábbi 130 fölé, pinned signer. Egy APK, /storage/emulated/0/Download/fluvi letöltés/hash/package/signer és közvetlen link. Fizikai elfogadás PENDING USER ONLY.

## Méret / felelősség
A meglévő nagy WaterPage/WaterBoardView komponensekből az új többfázisú munka külön egységbe kerül; nem újabb belső I/O helper. A ForestGeometry nagy fájl meglévő template/composer egysége változatlan marad, az új terrain állapot külön fájlba kerül. A teljes boundary csomag normál CI-ben fut.

## Konzervatív kontúrág

A P§2 által megengedett fallback a ténylegesen függő száraz komponenshez kötött. Ha a helyi halo-kontúrok Skia-görbéit nem lehet egyértelműen összefűzni, az érintett komponens egy uniómaszkot és annak közvetlen, zárt kontúrmetrikáit kapja, paint előtt. Ezt ugyanaz a komponens adja a fűnek és a partnak; nincs külön topológiai igazság. A komponens cache-kulcsa a források és immutable Path-identitásuk; a másik komponens változatlan maszkja és végső partja megmarad. Nagy összefüggő komponensnél az indok, idő, touched/reused komponens és élszám külön mérés. A kamera nem indíthatja ezt az ágat. Nem fogadunk el olyan „javítást”, amely csak elrejti a hibás normált vagy nyitott kontúrt.

## Integrációs regressziós hullám (a teljes milestones futás alapján)

A régi szinkron betöltést feltételező tesztek három független felelősségben
ellenőrizhetők. Root birtokolja az alkalmazáskódot (retained element lifetime,
2D rim culling), a végső A/B-t, a forrás- és architektúraellenőrzést. Külön
worker csak a readiness-tesztadaptert és a belépés/UI-teszteket igazítja az
első használható/teljes világ explicit különbségéhez; másik worker csak a
régi terrain/camera-elvárásokat vizsgálja és frissíti a jóváhagyott teljes
WorldScene szerződésre. Kódhibát bizonyítva rootnak jelentenek, nem lazítanak
elfogadási feltételt. A fájlcsoportok nem fedik egymást; a két független
vizsgálat párhuzamosítása csökkenti a teljes regressziós kör idejét. Root
integrál és futtatja a teljes csomagot; push/build továbbra is kizárólag root.

## Közös változatlan világindex (végső gate)

A fragment/mark/block és a végső partél ugyanazt az immutable, sorrendtartó, 256 világpixel-grid lekérdezést használja. A `lib/core/world_bounds_index.dart` egyetlen tulajdonos lesz; a renderer és a komponensadapter csak a saját konzervatív bounds-függvényét adja. Az inkrementális, tile-kulcsú `_VisiblePieceCache` külön felelősség: mutálható deltaindex és stabil piece-azonosság, ezért nem ugyanennek másolata. Állapot/írás továbbra is a két meglévő cache tulajdonosáé, az új core csak immutable geometriai részlistát ad. Forrás-szintű centralizációs szerződés és negatív/pozitív grid-minták előzik meg a kivonást; utána a teljes boundary és a változatlan képi/part oracle ellenőrzi a paritást.

## Az első teljes A/B regressziójának javítása

Az `82c1eb0` n=10 A/B-je szerint shell javult, de a sűrű pálya tartalmas képe és lerakása lassult. Két független tulajdonosi határ vizsgálható: (A) picture catalog/session már kész erőforrások soros újravárása, (B) DuskExtraLand változatlan connector-keresztmetszetek ismételt contains munkája. A dolgozó csak catalog/session és saját regressziótesztjeit birtokolja, root csak dusk_surface/extra-land és terrain tesztjeit. WBV/ForestGround integráció és végső A/B rooté; közös fájlt nem szerkesztünk párhuzamosan. RED→GREEN után ugyanaz a n=10 mátrix újra fut, és az első regressziós adatok megmaradnak. APK továbbra sem készült.

### Egy tulajdonosú tartós/preview geometria

A forrásellenőrzés szerint a külön `_coastCache` által épített tartós scene sosem azonos a `_forestCache` promoted preview scene-jével, ezért az exact-identity terrain promotion a valós WBV-nél nem működhetett. Az új mód egyetlen `_forestCache.resolve` adapteren keresztül előbb a tartós, majd a preview jelenetet kéri; a meglévő `_coastGeometry` csak a tartós eredmény referenciája. A régi kontroll külön cache-e változatlan. Nincs új state owner vagy write path, domain/store nem változik. A boundary-szerződés és a valódi WBV coast/preview objektumazonosság RED előzi meg a javítást; a commit/promotion, képi és part-oracle kontroll utána fut. Ez a root inline, szorosan kapcsolt integrációja.

## Második teljes A/B: maradó belépési/állomás-regresszió

Az1940b55 n=10 útlerakása321→126ms, de állomása483→2007ms. A raw állomásablakban minden ground hit mellett354ms jutott a preparer első extra-sorára, majd további~220ms a megismételt extrákra; a terrain trial/fallback~1066ms volt. Két független feladat: worker csak session/preparer+extra erőforrás regressziótesztek (ticket-élettartamú sikeres job-dedup, előző teljes intent közös erőforrásainak reuse, nincs unbounded cache), root csak PreparedTerrainCache meglévő budget-politikája és saját tesztje. A30000-es cold próbakeret túl sok munkát enged egy konzervatív fallback előtt;3000-es mintakeretet vizsgálunk, változatlan geometriai/UV oracle és fail-closed szabály mellett. Nincs tolerancia- vagy képminőség-lazítás, csak a sikertelen optimalizálási próbára fordítható munka korlátozása. Mindkét ág RED→GREEN után ugyanaz az A/B újra fut; mindkét korábbi n=10 kör megmarad. APK továbbra sem készült.

A második javítási hullám célzott ellenőrzése: a típusos extra-job regresszió initial24→12 és changed-intent50→13 callbacket igazol; retry/cancel/owner-csere újra előkészít. A teljes26 session/v6/coordinator/boundary próba sikeres. Két v6 fixture teardown előtt függő képet hagyott a következő FakeAsync zónának; két explicit complete-várás lezárja a munkát, az összes negatív állítás és határidő változatlan. A trial-budget16 terrain/asset-oracle/component/seam próba sikeres. A következő kapu full n=1 smoke, majd változatlan production-forráson n=10 régi/új.

### Gyors extra-jobok korlátos adagolása

A full n=1 smoke után a station terrain1082→165ms és extra485→28ms, de a hideg belépésben a már cache-elt prop-adapterek között is külön root event forduló volt. Root inline javítás: az egyetlen `serial_preparation.dart` soros engine opcionális darab/idő küszöbbel adhat át gyors jobokat; csak a ForestWorldPreparer extra-policy kér legfeljebb4 callbacket vagy4ms-ot két yield között. A ground/picture és template alapértelmezett egyjobos ütemezése változatlan. Egy időben továbbra is egy callback fut; minden job előtt current-ellenőrzés, cancellation/error/state owner változatlan. Nincs új állapotgazda vagy ismételt ütemező. Pure unit RED→GREEN ellenőrzi a darabkorlátot, időkorlátot, valódi event-yieldet és mid-batch cancellationt; a meglévő session/v6/boundary ismét fut. Ez a kis, szorosan összefüggő hullám inline marad.

Végső alkalmazásforrás84ada91, teljes n=10 A/B mindkét ág820 export/82 csoport/veszteség0; a580 production-fájl változatlan. Az eredmény vegyes, a tartalmas belépés és több station/p95 regresszió nyíltan a journalban; általános/telefonos gyorsulás nincs elfogadva. Funkcionális szoftveres kontrollok35+trial16, teljes analyze/format sikeres. A5. delivery-lépés következik: journal/evidence commit+push, exact-SHA teljes CI, egy signed HUMAN131, helyi letöltés/hash és STOP. Fizikai teszt a felhasználó explicit saját fázisa.

## Exact-SHA teljes CI: readiness-regressziós zárókör

A7abe618 teljes online kapuja1133PASS/43FAIL után APK nélkül állt le (run48767259151).18 tesztfájl érintett. A legtöbb korábbi szinkron fixture-t feltételez; a HUD4 kameratesztje valódi alkalmazáshibát is jelezhet, ezt root vizsgálja. Független fájltulajdonok: readiness-worker a v4_water_page/water_page/water_small_screen/v6_silent_gameplay/v6_db_error_semantics/v6_message_visibility/reset_deploy_widget hét fájlé; entry-worker a v7_cards_widget/v6_castle_archive_flow/reward_widget/v5_page_flow/v6_zoom_interaction_flow/v6_station_footprint_ui hat fájlé; terrain-worker a v6_board_readiness/r04_template_loading/v4_visual_capture/trace_v2_clipboard négy fájlé; root a v6_fullscreen_hud_rebuild, közös helper és minden production-forrás gazdája. A tesztadapterek az explicit első használható/teljes/matching replacement állapotot várják ott, ahol a fixture műveletre kész világot kér. Nem változhat default helper, deadline, pixelhatár, expected domain/stock/revision/hit/camera/HUD assertion; cold/pending negatív kontrollt tilos complete-várással eltüntetni. Alkalmazáshibát rootnak jelentenek. Statikus, eltérő fájlcsoportos munka párhuzamos; egy helyi Flutter-folyamat kap tesztablakot, root koordinál. Ha csak tesztadapter változik, a84ada91 production-ujjlenyomat és teljes n=10 A/B változatlanul érvényes; production-fix esetén új forráskapu és megfelelő új mérés szükséges. Minden javítás és journal új commit/push a következő exact-SHA HUMAN előtt; az első run nem készített APK-t.

### A teljes CI-ben bizonyított két alkalmazásszerződés javítása

Root inline, két összefüggő publikáció/input-határ: a teljes világra várás után is négy HUD-teszt RED (kamera/zoom8 station+3 stock rebuild). A meglévő ForestWorldPreparer.publish az új kamera-revízió publikálásakor a teljes WaterPage-et értesíti; ugyanazon interakciós állapot mellett csak a matching kamerareferenciát kell frissítenie, HUD-értesítés nélkül. Egyetlen publication owner marad; nem készül második readiness-cache. Unit és meglévő pozitív/negatív HUD-kontroll előzi meg a javítást.

A cold-catalog regresszióban már látszó, aktuális BoardFrame útvégére történő választást a betöltési gate sorba állítja, miközben ugyanazon cél szemantikus aktiválása közvetlenül a meglévő controller.select hívásra megy. A kezdeti, még retained világ nélküli geometriai cél ugyanazon in-bounds/occlusion és célpoligon ellenőrzés után közvetlen intent lehet; retained régi világ, állomás/kártya és elhelyezés továbbra is matching előkészítéshez kötött. Egy célkereső adapter marad; domain/write path WaterController változatlan. A meglévő cold pending teszt minden azonnali target/turn/camera/fullscreen állítása változatlan RED→GREEN.

Architektúra: forrás az elfogadási RR-04/05/07 és P§2; single truth ForestWorldPreparer publication, BoardFrame látható immutable céljai; lokális UI csak inputot gyűjt; controller a kiválasztás egyetlen írója; session az erőforrás/error/retry egyetlen gazdája. Nincs új I/O, domain, token vagy engine. Boundary, unit, teljes18-fájlos regresszió, teljes CI, majd új végső n=10 A/B szükséges a megváltozott production-forráson. A korábbi mérés megmarad történeti adatként.

Review-korrekció a HUD-javítás véglegesítése előtt: a kamera teljes notifierének elnémítása helyett a meglévő publication owner két értesítési felületet ad: az interakciós készség változása a meglévő ChangeNotifieren, minden friss matching frame külön read-only Listenable felületen. Nincs második readiness-állapot vagy író. A fullscreen action-pár csak ezt a frame-értesítést követi; station/stock a meglévő interakciós/controller ágon marad. Ellenkező esetben a zoom előtti frame-re gated Lerakás letiltva maradhatna. Ezt valódi fullscreen pozitív Lerakás-gombteszt RED→GREEN és az eredeti0-HUD-rebuild +refresh-pozitív kontroll együtt ellenőrzi.

A közös kör valódi szemantikai RED-je: v6_silent_gameplay/compact road3 élő régiója a teljes állomás/kártya feliratcsoportot a „Pálya betöltése” státuszhoz merge-öli. A két meglévő WBV loading Semantics ugyanazon státusz megjelenítő ága; ezek saját szemantikai containert kapnak. Nincs változó/state/flow vagy új primitive, a live label változatlan. Az eredeti _silent állítás továbbra is csak a pontos loading szöveget fogadja el, és minden más success live regiont tilt; complete-várással nem fedjük el. Kompakt gate: gazda WBV loading semantics, meglévő token és label, fókusz v6_silent_gameplay2 +pending camera/error kontrollok, vizuális kép változatlan.

A125PASS/8FAIL közös kör bizonyította: nemcsak az action-pár, hanem egy meglévő állomásra fókuszálás közben épült új HUD is készülhet átmenetileg disabled állapotban. A publication értesítésének elnémítása ezért elvetett megoldás. Végső architektúra: a preparer az egyetlen matching-state gazda, minden megváltozott frame-ről értesít. Egy kis presentation-only WorldReadinessBuilder a legutóbb ténylegesen kirajzolt készséget használja kizárólag render-szelekcióra; parent/controller update mindig frissít, változatlan publication-készség nem építi újra az egész oldalt. Ez nem ír vagy publikál világállapotot, csak a builder cache-e. A teljes WaterPage váz és PopScope ezt követi; a meglévő controller-listener frissíti a panelt és a controller-függő vázat. A fullscreen action-pár külön a tényleges frame-publicationt követi, a station/stock marad a belső kamera-builder childja. Így a kamera-only update0 HUD rebuild, de egy kamera közbeni valódi panel/controller rebuild után a false→true újraengedélyezés is megmarad. Nincs második readiness authority vagy külön frame-notifier. Keresés szerint nincs meglévő selector a projektben. Új UI owner43 sor, egy listenable/bool query/builder szerződéssel; boundary a UI-only függőséget és a preparer egyedüli publikációját védi. Widget RED: változatlan readiness-jel nem építhet, parent által ténylegesen renderelt false után true jelnek építenie kell; fullscreen camera action és meglévő6 zoom/HUD/reset kontroll kötelező.

A végső owner-javítás statikus review-ja nem talált további konkrét hibát.42PASS/1FAIL fókuszkör után kizárólag az új szemantikai fogantyú teszten belüli felszabadítását kellett javítani; utána23/23 closure sikeres. Teljes analyze115,2s tiszta; lib/test504 fájl0 format-változás. A kódforrás commit után egyetlen helyi nehéz folyamatként új n=10 old/new A/B fut;84ada91 adatai pre-ci-ab alatt változatlanul megmaradnak. A végleges journal/evidence új commitja és teljes exact-SHA CI továbbra is az APK előtt.

A végső7e9862b n=10 kör mindkét ág820 export/82 csoport, veszteség0, production581 fájl változatlan.430 tartalmas kamera mind matching retained hit/friss terrain0/picture0;140 bounds és80 empty külön(közös10). Sűrű út335→130ms,shell299→17ms,station480→449ms; hideg tartalmas1159→1877ms,8station249→500ms,emptycold1257→1521ms regresszió nyílt. A teljes82-csoportos Markdown/JSON és a közös journal kész; végső evidence/journal commit+push, exact-SHA online teljes source/schema/test gate, HUMAN131 és owner-download/hash következik.
