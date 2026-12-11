# B – független read-only kódreview

Forrás: `HAJNAL_OSVENY_KAMERA_LERAKAS_HOLDSTEG_PROMPT.md` §§1,3; közös acceptance B01–B05 és architektúrakártya; az aktuális `forest_geometry.dart`, `dusk_surface.dart`, `board_metrics.dart`, `board_frame.dart`, `board_diagnostics.dart` delta és a kapcsolódó régi/új próbák. A részfeladat nem változtatott alkalmazás- vagy tesztkódot és nem futtatott Flutter/Dart CLI-t.

A változás a már elkészült lokális Path adott téglalappal vett metszetét használja újra. Az új világ összeállítása és a teljes partvonal továbbra is az aktuális geometriából készül. A diagnosztikai változás az első időben későbbi, mindhárom revízióban egyező app-frame-et párosítja a publikáláshoz.

## Eredmény

**Konkrét correctness vagy tulajdonlási hibát nem találtam a vizsgált diffben.** Ez kódreview-eredmény; az after/paritás/alkalmazáspróbák még nem képezik e riport igazolt eredményét.

## Cache- és geometriahatárok

- `ForestLandPart._clips` (`forest_geometry.dart:1064`) gyenge Path-identitás kulcsot, azon belül érték szerint egyező `Rect` kulcsot használ. Csak azonos lokális geometria és kivágás találhatja ugyanazt az eredményt; azonos alakú, de más Path-példány újraszámol. A forrás Path jelenlegi production gazdái a kész `_LocalVariant.land` és a statikus, kész sarokforma. A két production `ForestLandPart` létrehozási pontot és minden `part.path` fogyasztót átnéztem; nincs utólagos forrás-Path-mutáció.
- A cache-elt metszet privát getterből kerül a fragmentum új `Path()` assemblyjébe (`:1032`). A fogyasztó nem kapja meg a cache Path-ját: `addPath`-szal másolódik az eredmény. A visszaadott fragmentum-assembly módosítása ezért nem szennyezi a következő olvasást. Erre külön unit regresszió készült.
- Világorigó nem kerül a lokális cache-be. `ForestGeometry.land` továbbra is `fragment.origin` eltolással rakja össze az aktuális fragmentumokat (`:656`). Új szomszéd, forgatás, seed/artVersion vagy preview miatti változás a meglévő template/variant választáson keresztül más tényleges Path-ot vagy klipet választ; a kész, változatlan részek biztonságosan osztozhatnak.
- Katalógusváltásnál nincs név alapú, katalógusokon át félrecsúszó cache-kulcs. Csak a már meglévő közös `_LocalCatalog` által ténylegesen megosztott, változatlan Path-identitás osztozik metszeten. A teljes világ- vagy korábbi végső part-Path nincs eltárolva ebben az új cache-ben.
- Basic és legacy mozi extra maszkja nem ezen az új klipeket tároló útvonalon készül. A `DuskSurface` mostani deltája csak időszakaszokra bontja az eredeti lépéseket; az eredeti normál/UV/contains/híd/partképletet nem változtatja.
- Az új `BoardMetrics.landClipBuilds/Hits` számlálók csak engedélyezett mérésnél nőnek, resetjük bekerült a meglévő resetbe. Nincs új timer, I/O, controller vagy globális végső világcache.

## Idő- és revíziópárosítás

- A `publishedToBoard` (`board_diagnostics.dart:1414`) megköveteli a publikált world/camera/edit revíziók teljes, egész típusú azonosítóját. Hiányzó publikálás/azonosító esetén null.
- Csak `frame_begin` fogadható el, amelynek ideje legalább a publikálás ideje, és mindhárom revíziója egyezik. Korábbi időpont, más world/camera/edit vagy hiányzó frame-identitás nem ad párt; megfelelő későbbi frame hiányában az eredmény null. A hozzáadott teszt mindezekkel a negatív példákkal és egy 320 µs-os pozitív párral szerepel.
- A tényleges `BoardFrame.capture` frame_begin és frame_capture eseménye immár megkapja az editRevision értéket. A capture szinkron, az eseménybélyegek ugyanabból a controller-állapotból származnak; a mező előállítása nem ment vagy módosít feature-állapotot.
- Ez app-frame-várás, nem párosított motor UI/raster vagy fizikai kijelzés. A célasset tényleges draw_us alapú tap→draw mérését ez a delta nem helyettesíti és nem módosítja.

## Bizonyíték és függő kapuk

A `surface/before.json` közvetlenül elolvasott baseline-ja 40 mintát tartalmaz: 8/50 út × út/állomás × 10 ismétlés. A geometry-land fázis mérhető részköltség, ezért az azonos lokális metszet újrahasználatának van mérési alapja. Ebből utólagos gyorsulás nem következik.

Átnézett új próbák: `fragment_land_cache_test`, `dusk_surface_hotpath_test`, `publish_frame_pairing_test`, `surface_hotpath_boundary_test`. A metszet identitás/klip/mutáció egységpróbája és a teljes mintázott edge/UV/normál oracle rendeltetése megfelelő. Az új helyi metszetcache mellett még futtatandó az after fáziskontroll, a 33 teljes oracle/14 negatív példa és a releváns Basic/Extended/2D/3D/mozi/preview/szomszéd-kontroll. A kódolvasás nem bizonyít pixelparitást vagy telefonos gyorsulást.

**Döntés:** e reviewból nincs javítandó kód-finding. B nem jelölhető késznek az after, regressziós és vizuális kapuk főszálas eredménye előtt.

Nem futott CLI/teszt/build, és csak ez a review-riport készült. A mért gyorsulás, a végleges képi paritás és a fizikai telefonos viselkedés nincs e reviewval igazolva.
