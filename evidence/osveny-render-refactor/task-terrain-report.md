# Ösvény terrain — implementáció és ellenőrzés

Forrás: `7e9862b2b05dc3bb891d3a0f1daf5253a31760b7`, bázis `b68be8a3531a86ac4967f2e5fc992f86b9d42e79`, prompt §§2–3, RR-05–09. A funkcionális szoftveres kontrollok sikeresek. A telefonos teljesítmény- és csíkelfogadás **PENDING, USER ONLY**; a szoftveres időkből nem állítunk 25%-os fizikai gyorsulást.

## Egyetlen geometriai és fedettségi tulajdonos

A meglévő ForestBlockCache `incremental: true` ága a saját helyi composerét bővíti hozzáadásra, eltávolításra, állomás- és foglaltságváltozásra; a távoli immutable fragmentumokat megőrzi. `incremental: false` a diagnosztikai teljes régi kompozíció. A PreparedForestSources ugyanazon fragment-azonossággal őrzi az eltolásos maszkokat. A DuskExtraLand a meglévő Basic/Kertmozi/port geometriát adja, új asset vagy második topológiai szabály nélkül.

A PreparedTerrainCache fix 256 világpixeles darabokat és 128 pixeles függőségi halót használ. Szomszédos peremeket mintáz és fűz össze; a közös fedés even-odd szabálya megőrzi a lyukakat. Kétértelmű görbe-illesztésnél nem publikál részleges jelenetet. A konzervatív, bounds szerint összefüggő komponens közös maszkja és partja együtt készül, a paint előtt. Az eredeti erdő/extra addPath→union sorrend megmarad. A közös per-chord normálpolitika a `dusk_shore_geometry.dart` egyetlen megvalósítása; nincs korábban elvetett elsőhúr-normál rövidítés.

A komponens cold fallbackje a frozen eredeti ötegységes metrikamintázóhoz pontosan igazodik. Helyi, egy-egy korábbi komponenst követő módosításnál megőrzi a változáson kívüli kontúrfázist és végső partrekordokat. A fázishorgony öt 32 egységes durva jelölt körül finomít, 0,001 világpixeles ellenőrzéssel; irányváltást elutasít. A legfeljebb 0,001-es endpoint-illesztés csak minden változott 128-as halón kívül megengedett. Merge/split/lyuk esetén a canonical fallback marad. Ez nem írja át az artworköt vagy a normálképletet.

A trial összesen legfeljebb 3000 görbemintát vehet. Elkészült immutable chunk túléli a későbbi abortot, részleges scene nem jelenik meg. A strukturális hibás régiók és a legfeljebb nyolc exact-source hibás trial korlátosan cache-elt. Egy korábbi fallback komponens helyi, legalább 75%-os forráskulcs-átfedésű folytatásán nem ismétlődik ugyanaz a drága trial; merge/split újrapróbálható. A hiányos chunk-számlálót külön flag jelzi.

## Rajzolás és életciklus

A ForestGround új ága egyszer tölti a közös száraz maszkot abszolút világkoordinátás textúrával. A part ugyanennek a maszktopológiának a végső éleit kapja. Külön committed és preview cache van; promotion csak exact scene/material és ellenőrzött source/path/bounds egyezésnél történik. A régi false ág ugyanazon jelöltben diagnosztikai kontroll.

A közös `core/world_bounds_index.dart` egyetlen immutable sorrendtartó gridje szolgálja a partélt, fragmentumot, blokkot és partjelet. A változó tile-kulcsú VisiblePieceCache továbbra is az inkrementális piece-index gazdája. A kamera a kész geometriából választ és vetít. A valós prop/kártya bounds és partfal-mélység konzervatív; 2D-ben a láthatósági lekérdezés a tényleges rimDepth értékkel bővül, a száraz maszk nem.

A `_ForestPaintFrame`, a Basic/Régi `_ShorePainter` és a PreparedDuskShoreMesh a paint előtt készíti a látható listát, Pathokat, portclipet, shader-Paintet és natív Vertices-t. Új módban a paint csak beadja ezeket. A mesh cseréje és a State dispose felszabadítja a korábbi natív handle-t. A stabil retained GlobalKey megőrzi a terrain State-et a pending/ready/complete wrapper-váltáskor. A nagy ForestTerrain fájl egy kohézív render/cache adapter; a delta-, komponens-, erőforrás- és belépési workflow külön felelősségű fájlokban marad.

## Bizonyíték és fennmaradó költség

A korábbi, 1940-forrású [cache-javítási integráció](performance-fix-integration.log) **75/75 PASS**, ebből a teljes architecture/boundary 60 teszt. A korábbi [105/105 integráció](integration-final.log) további frame/pixel kontrollokat tartalmaz; a végső exact-SHA online kapu minden tesztet újrafuttat a build előtt. A [szigorított asset-oracle](terrain-oracle-final.log) **5/5 PASS**: unresolved stitching fail-closed; független frozen legacy normál/UV; hat állomás pontos fallback rekordjai; külön sziget paritás; 24 elemes összefüggő valós artwork-komponens editje. Az utóbbinál a távoli nézet minden korábbi látható végső rekordja azonos marad, és két egymást követő edit után is zárt a kontúr és folytonos az UV.

A további projekt-native próbák hozzáadás/eltávolítás/foglaltság versus fresh kompozíciót, chunk-reuse-t, 0,1 világpixeles vízcsatornát, merge/split/lyukat és abort utáni completed-chunk reuse-t ellenőriznek. A [varratriport](task-seams-report.md) hat tényleges rendernézetet és negatív vízkontrollt tartalmaz. Classic old/new RGBA négy tört kamera/zoom mellett pontosan egyezik; Basic/Extended útillesztés 2D/3D-ben sikeres. A 2× zoomos nagy kalibrációjú 2D rim-regresszió és a pontosan egy indexcellát módosító helyi edit is sikeres.

A cold, görbés hatállomásos fixture-ben a trial fallback gyakori. A második teljes A/B igazolta, hogy a 30000-es sikertelen trial túl sok munkát engedett; a 3000-es korlát változatlan geometriai/UV oracle mellett csökkenti ezt. A hatállomásos 2D fixture 372→83 ms előkészítése a célzott software képi futások kontrollja, nem önálló vagy fizikai sebességmérés. A [16/16 próba](trial-budget-green.log) azonos partélt, víznyílást és normál/UV követelményt ellenőriz. Egy módosított összefüggő komponens canonical unionját és metrikáit továbbra is át kell járni; a távoli végső rekordok megőrzése nem jelent nulla számítást. Ez nyitott teljesítménykockázat. Az összesítő a fallback okát/idejét, touched/reused chunkot és élt, valamint a frame előkészítését külön adja; hiányos chunk-számnál nulla nem jelent nulla munkát. A teljes n=10 műveleti A/B-t az [összesítés](ab-summary.json) és a közös journal értékeli; a telefonos célt kizárólag a tulajdonos fogadhatja el.

## Az első teljes A/B után javított ismételt munka

A DuskExtraLand meglévő bounded, aktív kulcsokra prune-olt cache-e már a csatlakozó teljes keresztmetszet-számítását tárolja, a hiányzó csatlakozás null eredményét is. Változatlan esetben a második kérés nem ismétli meg a contains vizsgálatot. A [RED](connector-cache-red.log) 228→456 ismétlődést mutatott; a [12 GREEN](connector-cache-green.log) a pozitív/negatív cache és a változatlan maszk/UV oracle együttese. A képlet és a cache nélküli régi kontroll változatlan.

Az új WBV-ben egyetlen ForestBlockCache szolgáltatja a tartós jelenetet és a preview-deltát. A korábbi külön coast cache miatt a végső part nem tudta átvenni az egyező preview identitását. A base-first feloldás a tartós scene referenciáját adja a partnak, majd ugyanazon owner készíti a preview-t. A [kettős RED](shared-coast-red.log) után [8 GREEN](shared-coast-green.log) és a végső75 integráció igazolja a valós coast/preview base azonosságát, kamera-nullmunkát, forgatást és a commitkori promotion/készlet/mentés kontrollt. A diagnosztikai `coast_prepare` ideje új módban a `geometry_cache` részideje (`duration_scope`), nem összeadható független CPU-költség.

## CI-zárókör forrása

A négy legutolsó alkalmazásfájl csak publikáció/HUD/input/loading-szemantika gazdáit változtatja; terrain, assets és domain/store változatlanok. A [23/23 lezáró próba](ci-owner-closure.log) újra lefuttatta a hatnézetes fedettség/víz kontrollt és a valódi entry-képeket; az új kivágások közvetlenül megtekintve. A végleges forrás új n=10 A/B-je ugyanazt a hámot használja, a három korábbi kör változatlan nyers adatai megmaradnak.
