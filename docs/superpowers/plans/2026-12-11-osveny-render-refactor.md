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

- [ ] 1. Referenciateszt és baseline: root, új test/milestones/render_refactor_* hám és evidence/osveny-render-refactor; azonos 0/8/50 út, állomások, seed, nézetek, n>=10, őszinte software/phone jelölés. Rögzített kivágások és víz/sziluett negatív kontroll.
- [ ] 2. Belépés és WorldScene/CameraFrame: külön worker, lib/app/hajnal_app.dart; water_page.dart; water_board_view.dart; forest_picture_catalog.dart; új entry/world preparation egységek és saját tesztjeik. Először boundary RED. Főmenü előtt armed capture továbbvitt token; shell előtt nincs szinkron világ; stale ticket nem publikál. Kamera nincs topology/assets kulcsban; álló világot vízeffekt nem repaintel. Diagnosztikai régi/új renderkapcsoló külön a Régi/Alkony grafikától. A ForestGround számára `usePreparedTerrain` bool (default true); régi kontroll false. Ugyanez a WaterBoardView paraméter a hámhoz, productionban diagnosztikai választó adja.
- [ ] 3. Terrain delta és fedés: külön worker, forest_geometry.dart; forest_terrain.dart; dusk_surface.dart; dusk_shore_painter.dart és új terrain előkészítési fájlok/saját tesztek. Először boundary+behavior RED. Meglévő fragment/topológia/port a forrás; csak ténylegesen függő darab/él újraépül, távoli identity marad. Közös száraz maszk determinisztikus fedés, abszolút shader; nyílt víz sértetlen; preview külön delta. A `ForestGround.usePreparedTerrain` kapcsoló false ága a jelenlegi render kontrollja, egyszerre egy út fut. Minden geometriai munka paint előtt. Közölt stats: touched/reused chunk/edge, rebuild reason, duration. Árnyék/hit-test/mentés változatlan.
- [ ] 4. Root integráció: új és régi ugyanazon hám, n/median/p95 és számlálók; seam crop ugyanazon koordinátáról; klasszikus/basic/2D kontroll; valódi store/route/preview/stale/Holdstég és teljes boundary. Review és célzott javítások inline.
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
