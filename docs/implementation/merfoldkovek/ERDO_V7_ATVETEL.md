# Erdő V7 · átvételi mátrix

**Átadás állapota.** Az assetek, a tervlapok, a szabálypélda és az implementációs megbízás elkészültek. Ennél a dokumentumverziónál a Flutter-beépítés, az Android-próba és a következő APK még a megvalósító feladata. A lenti megfigyeléseket a ténylegesen ellenőrzött build SHA-jához rögzítsd.

| Pont | Ellenőrzés | Elfogadott eredmény |
| --- | --- | --- |
| 1 · Eltűnő plusz | A [D=3 példában](erdo-v7/probak.json) az egyenes az aktív. Tedd le a kastélyt, hagyd kijelölve, zárd be a kijelölést, koppints a (4,8) pluszra, válassz kanyart, forgasd és helyezd le. | A kijelölés mellett és után a látható szabad útcella megmarad. A plusz tappja célba ér. Az egyetlen tényleges lerakás pontosan egy kanyart von le. Reset és nézetváltás nélkül folytatható az út. |
| 1 · Újraszámolás | Ugyanaz a világcella kompakt/fullscreen, 2D/3D állapotban. Lépj el és vissza, módosítsd a zoomot, bontsd vissza az utolsó utat és nyisd újra az appot. Próbálj elfogyott készletet, foglalt cellát és teljesen lezárt hálózatot is. | A geometria csak a tábla tényleges változására módosul. Kitakart gomb mögé nem jut át a tapp. Nincs hamis plusz és nincs feléledő távoli kapu. Az egyetlen nyitott vég a minimap és a nyilak használatával megközelíthető. |
| 2 · Fényszövő | 3×3 PNG a méretválasztóban és ténylegesen renderelt talaj 2D-ben és 3D-ben. Nézd a bal alsó ágat a kereszt közepén. | A homokszínű X középen folytonos, a négy külső kapu a régi helyén csatlakozik. A szövőszék és a hó is látszik. |
| 3 · Három külön kártya | Kastély lerakása, bekötése, szemgomb ki-be. Koppints sorban a tükörre, a hajnalra és a bástyára. Próbálj oldalirányú húzást és Visszát. | Az állomás három szürke, majd három színes térképkártyát mutat. Mindegyik kizárólag a saját fotóját nyitja. Oldalirányú húzás nem vált képet. Egyetlen kép megnyitása pontosan egy médiakulcsot jelöl megtekintettnek. |
| 3 · Kártyák és útvégek együtt | A kastély a rail mellett, 2× zoomnál vagy a képernyő szélén és egy másik állomás közelében. Szemgomb állapotváltás és valódi plusz-tapp. | A három külön kártya olvasható és érinthető, a kapu és az útvég célja is elérhető. Kikapcsoláskor a fotók érintési/szemantikai célja is eltűnik. |
| 3 · Tartósság | Frissíts meglevő v18-as mentésre már feloldott kastéllyal és részben megtekintett képekkel. Vágd el az utat, kösd vissza, töröld az állomást, majd próbálj pályaresetet. | Az archívum, a megtekintések és a meglévő mentés helyesek. Az elvágott vagy újra lerakott, bekötetlen állomás a térképen zárt. Az újrabekötés nem dupláz. |
| 4 · Kilátó | Régi pálya Kilátó-kártyájáról és új pályán nyisd meg a fotót. | Természetesen aszimmetrikus panda, folyamatos bunda, megőrzött hegyes-tavas hajnal. A kép cím és világos szélcsík nélkül kitölti a telefont. |
| 5 · Léghajókikötő | 1×1, 2×2 és 3×3 lerakás, mentés/visszanyitás, kapuk és a három képkulcs. | Mindhárom méret más kikötő, mindegyiken látható léghajó. Egy bekötés mindhárom képet feloldja, mindhárom önálló kártyáról megnyitható. |
| 6 · Viharkertész | Ugyanaz a három méret és médiakulcsonkénti próba. Kis magasságú fullscreenben görgess az utolsó állomásgombhoz. | A búraasztal, a palántaház és a kupolás orkánház helyes méretben kerül a pályára. A búra, az ültetés és a szüret három külön fotó. Mindkét állomáson a pandák a jutalomképen szerepelnek. |

## Rövid ellenőrzési sorrend

1. A grafikai és geometriai ellenőrzés a repó gyökeréből futtatható. `python3 docs/implementation/merfoldkovek/erdo-v7/verify_design.py` (Pillow). Ez a hat SVG/PNG rajzot, 24 kaput, az X belső színét, 7 teljes képet, 7 kártyát és a fixture minimális úthosszát ellenőrzi. Az eredmény grafikai és modellbizonyíték.
2. A `dart docs/implementation/merfoldkovek/erdo-v7/probe_frontier.dart` a **valódi** Dart-szabályokat hívja. A típusonkénti jogszerűség régen is fennállhat. A regressziót a rendes controller/frame/widget belépési ponton kell az új kóddal lezárni. Az útvég-tapp és a három média megnyitása képernyőn is kapjon próbát.
3. A célzott regressziós próbákat és a szokásos teljes CI/HUMAN-t a termékkód SHA-jához kösd. A kiadási átadáshoz elég a tesztelt SHA, a lefutott próbák rövid eredménye, a workflow és az APK közvetlen linkje. A felhasználó által leírt, még nem reprodukált változatot külön jelöld, ha marad ilyen.


## Az átadáskor lefutott ellenőrzés

A V5, V6 és V7 grafikai ellenőrzés sikerült. A V7 teszt a középső szegély korábbi képpontjait, a 24 kaput, a hét képpárt és a háromlapkás bekötést is ellenőrizte. A történeti V4 grafikai script már az átadás előtti `eccb54d` commiton is megáll a pontosan hat állomásrajzot megkövetelő feltételén. A V6 katalógusban addigra már tizenhárom rajz szerepelt. Ezt külön lefuttattuk az eredeti snapshoton is. A V4 elvárás korát ne keverd össze egy új V7 regresszióval.

A fenti geometriai próbát itt Pythonnal futtattuk. A mellékelt Dart-próbát és a kész alkalmazáson a tappokat a Flutter-környezetben ellenőrizd.
