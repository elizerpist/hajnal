# Hajnal · Alkony II — artwork és illesztés

**Körhatár:** grafika és illesztés. Ne változtass a lag kezelésén, a diagnosztikai naplón, a cullingon, a játékszabályokon, a betöltési policykon vagy az adatbázison. Az archívum útvonalai szándékosan az aktív Alkony-készlet útvonalai; a commit a fejlesztői ágtól elkülönül. A Régi artwork és a teljes képernyős jutalmak érintetlenek.

## Illusztráció és asset-szerződés

- Az eredeti vizuális cél az alkonyi referenciakép: bal felül diffúz barackfény, indigó víz tört vízszintes tükröződéssel, mohos part, repedezett lilás bazalt, puha kontaktárnyék. A légballon tömegét az egész felület tónusátmenete és az íves bordák, nem egy fehér csík adják. Ne stilizáld újra az átadott grafikát.
- A meglévő SVG-útvonalak és viewBoxok változatlanok. A festett WebP rétegek az SVG-kbe ágyazva vannak (nem külső hálózati hivatkozások); a katalógus, a 128 egység/cella, az útportok, a pin-ek, a kijelölés és a vetítés forrásai nem változtak. A Kertmozi vetítési síkja dinamikus, a panda külön sprite. Az előnézet partfalat illusztrál; nem appbeli képkocka.
- A többcellás grafika egy folytonos SVG az egész állomásra. A 3D partfalat ettől függetlenül a meglévő Flutter-festő húzza ki a valóban nyitott partélekből. Az Alkony partfalának adjon mélységérzetet a függőleges tompa lilás átmenet, sötétebb alsó érintkezési sáv és néhány, sziklafelületet jelző nem szabályos törés. Kiindulás: `forest_terrain.dart`, `_ForestPainter` partszakasza, valamint a Basic külön partága. Csak az Alkony megjelenésén változtass. Ne süss partfalat a járható portokba vagy az állomások belső cellaéleire, és ne változtass a szigetek footprintjén. 2D-ben a grafika olvasható marad; a 3D fal vetítési magassága ne mozdítsa el a felszínt.

## Illesztés: egy célzott reprodukció, aztán egy javítás

Bizonyíték: a tulajdonos telefonos képe a Holdstég belsejében és kapcsolt útelemeknél négyzetrács-szerű, kb. egyképpontos csíkot mutat. A kép nem bizonyítja, hogy az áttetsző pixelsor az SVG-ben van. A forrás egész állomásra rajzolja be a ground SVG-t; az alapföld viszont külön retained képbe kerülhet és cella-/fragmenthatáron klippelődik. A két jelenség nem feltétlenül egy ok.

1. Olvasd el a teljes `TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md` előzményt. Reprodukálj a tényleges app útvonalán egy Holdstég 3×3 + állomás–út + út–út jelenetet, ugyanazokkal a világcellákkal és kamerával. A képen jelöld be a port középvonalát és a két gyanús belső cellahatárt; tarts meg nyers képet és nagyított kivágást.
2. Válaszd szét a forrásassetet, a világgeometriát és az összerajzolást. Nézd meg izoláltan a teljes állomás vastag részét és az SVG alpha-lefedettséget a portoknál; hasonlítsd a tényleges alapföld, SVG és partél rétegével. Ellenőrizd a `forest_geometry.dart` fragmentjeinek cellahatárait, a `forest_terrain.dart` klippelést, a `ForestPictureCatalog` célrectjeit, a 2D és 3D vetítés alatt, tört zoomon és legalább két DPR-en. A napsütés és a szikla repedése nem lehet pixelrács; a portközépen a háttér/víz színe nem szivároghat át.
3. Csak a kimutatott rés tulajdonosát javítsd. Ha a kontraszt a külön klippelt/differensen AA-zott közös élből ered, a már összefüggő terep/út belseje kapjon folytonos alátöltést vagy közös clipet; a nyílt part, vízkivágás és a hiányzó út maradjon érintetlen. Csak renderelési hiba esetén ne mozgasd a portot. Ne használj globális `+1px` túlrajzolást, külön 2D/3D világgeometriát, kamerára igazított egyedi lapkakerekítést vagy az összes kontúr/asset nagyítását. Ha a forrásalpha lyukas, az adott port vizuális maszkját javítsd, ne a játékrácsot. Ha nem reprodukálható, ne adj be spekulatív javítást; jelentsd a pontos kontrollokat és mi hiányzik.

## Átvétel

| ID | Feltétel |
|---|---|
| A1 | A `test/milestones/alkony_artwork_test.dart` a csomagolt produkciós SVG-dekóderrel megnyitja mind a 84 SVG-t; ellenőrizd, hogy a beágyazott kép ténylegesen kirajzol, nem elég a viewBox. A 33 választópreview látható; 8 család × 3 méret (22 katalógus + 2 legacy mozi), 9 Extended út + Basic útváltozatok. |
| A2 | Közös 2D/3D jelenet két DPR-en, tört és alap zoomon: Holdstég/Kilátó/Léghajókikötő 2×2 és 3×3 belsejében nincs cellavarrat; út–út és út–állomás portjai folyamatosak. Ellenőrizd egyszer a négy útrotációt és a Basic/Extended útvonalat. Adj mentett, natív méretű képet és pixelkivágást; a nyitott vízpart és lyukak nem tömődnek be. |
| A3 | Azonos kamerával készíts Régi/Alkony 2D/3D képpárt. Alkony: részletesen megrajzolt anyagok, fény-árnyék térfogat és sziklás 3D partfal. A Régi mód, mentett pálya, UI- és kártyapozíciók maradnak; vetítés, látható pluszok és jutalmak változatlanok. |
| A4 | Célzott helyi render- és illesztési futás, egy összesített eredmény; frissítsd az engineering journalt pontos commit/evidence mellett. APK-t és kiadást ez a prompt nem indít; fizikai elfogadás csak a tulajdonos exact APK-tesztje után. |

**Asset-átadás:** [egy reprezentatív áttekintőlap](HAJNAL_ALKONY_II_ATTEKINTES.jpg) és [mind a 33 állomás-/útbélyegkép](../../../assets/artwork/milestones/dusk/previews/). Ezek az átadott assetekből komponált képek, nem az alkalmazás felvételei. A statikus ellenőrzés mind a 84 SVG viewBoxát, 33 átlátszó PNG-t, a 82 beágyazott WebP dekódolását, a katalóguskötéseket és a vektoros útpályák változatlan alakját ellenőrizte.
