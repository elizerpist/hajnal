# H08 kamera: 1× alatti skála

Gyökérok: a Page két mátrixképző helyén X/Y skálázódott, Z=1 maradt. Az InteractiveViewer és a Page/painter `getMaxScaleOnAxis()` így 0,73 helyett 1-et adott; a controller kisebb világterületet készített elő, mint amit a valós inverz kamera rajzolt. A kép nem világvégi levágás: az x=650-ig komponált csempék a helyes 0,73-as mátrixszal csak a képernyő x≈236 pontjáig értek. A source comparison fail-closed mátrixkapuja ezt elutasította.

Kompakt architektúrakapu: a meglévő Page marad az egyetlen kameraíró; nincs új állapot, engine, függőség, cache vagy per-frame geometria. A két meglévő mátrixépítés az InteractiveViewer által is megkövetelt azonos XYZ skálát adja. A `getMaxScaleOnAxis` meglévő standard API marad minden hívónál. A tesztkamera ugyanazt az érvényes mátrixszerződést használja; a képi adapter az XYZ-egyezést is szigorúan ellenőrzi. Nem változik a 2D transzformáció, a tartomány vagy a betűméret.

Érintett helyek: walk_page `_matrix` és `_zoomBy`; widgetregresszió (kicsinyítőgomb a min-fitig, visszanagyítás, pinch 1× alatt és map-visszatérés); visual capture összes mátrixépítése; source comparison mátrixszerződés. Meglévő architecture boundary ellenőrzés változatlan.

Sorrend: valós gombos RED → két mátrixépítés minimális javítása → teljes érintett widget+feature boundary GREEN és célzott analyze → csak a megváltozott kamerás opt-in képsor újrarögzítése, unchanged bundle-cache ellenőrzött újrafelhasználásával → változatlan szigorú forrás-összevetés. A 172,5MB bájtteljes bundle-teszt és az exporttesztek nem ismétlődnek, mert assetek nem változnak. Teljes app-suite csak az egyszeri végső HUMAN-ban.

## Bizonyíték

A valódi összevetés RED: `camera-scale-comparison-red.log`; a hibás képi állapot `camera-scale-red.png`, teljes nyers kamera/counter pillanatképe `camera-scale-red-capture-report.json`. A korábbi 13/13 bundle/warm/capture strukturális siker tehát nem volt vizuális elfogadás.

A célzott gombos RED `camera-scale-red.log`: várt Z=0,7692307692307692, tényleges Z=1,0. A megelőző fixture a valós 1,3 helyett 1,25 gombszorzót feltételezett; ez külön `camera-scale-fixture-factor-red.log`, nem gyökérok-bizonyíték. A végleges teszt a HUD valódi szorzójával és 1e-8 numerikus mátrix/inverz toleranciával dolgozik, a fedést és a költésmentességet változatlanul megköveteli.

`camera-scale-green.log`: **27/27 PASS** (22 widget + 5 feature boundary), a három érintett Dart-fájl analyze-ja tiszta, 45,0 s. A teljes kicsinyítő tartomány, visszanagyítás, 1× alatti pinch, mindkét pályára váltás, az inverz kamera és a controller látható téglalapjának egyezése, teljes fedés és nulla költés mind kötelező.

Az eredeti Flutter-bundle változatlan: a teljes bájtteljes tényleges teszt már zöld volt, a cache és a forrás katalógus-SHA egyaránt `fd02a88cb9b76803a3aac93356764376c113ac14a97ea328cc3fdb16fae3c4da`. A végső opt-in capture ezért a hitelesített változatlan asset-cache-t használja, a megváltozott Dart-forrást frissen fordítja. A normál CI továbbra is az asset-buildet tartalmazó teljes parancsot futtatja.
