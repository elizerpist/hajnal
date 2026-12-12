# Alkony V4 – lerakott állapotok, azonos kamera

A `before/` képek az `aa10bb326174264534d08c120b92555c6b54606b` appból készültek. Az `after/` képek az ugyanarra épülő V4 implementációból származnak. Az azonos nevű, mindkét könyvtárban megtalálható képek a `WaterBoardView` valódi Flutter SVG/WebP dekóderrel renderelt, azonos `WaterState`, kamera, zoom és vetítés melletti felvételei; nem statikus artwork-előnézet. A később bővített `mixed-*` csatlakozási jelenetek csak az új állapotról készültek. A minta a kilenc mentett útvariáns-azonosítót rögzített `WaterTile`-okkal kényszeríti ki. A nyílt háttér és az állomások helye mindkét oldalon azonos.

- `roads-<theme>-<2d|3d>-<basic|extended>-z<zoom>.png`: kilenc útváltozat, két témával, két nézettel, két móddal, 0,85 és 1,4 zoommal, tört kamerafókusszal. Basic módban a meglévő egyszerű útmegjelenítés érvényesül.
- `mixed-r<0|1>-*`: ténylegesen összekötött egyenes–kanyar–egyenes–T–egyenes hálózat, eredeti és 90°-kal elforgatott elrendezésben, két téma, 2D/3D, Basic/Extended és két zoom mellett. A nyolc `seam-*` kivágás az Alkony, Extended, 2D, 1,4-es zoomú állapot négy-négy találkozását mutatja.
- `forditott_obszervatorium-*` és `csillagvonat-*`: mindkét állomás három mérete és két témája, 2D/3D. A Csillagvonat 1×1-es alkonyi 2D `north-port` kivágása a névcímke nélkül mutatja az északi útcsatlakozást.
- `neighbours-water-*`: három közeli 3×3 állomás, közös száraz terület, Holdstég és a palás híd. A `station-grass`, `bridge-water`, `holdsteg` kivágás a három érintett részletet emeli ki.
- `after/card-<állomás>-<dusk|classic>.png`: a tényleges `WaterPage` jobb oldali állomásválasztója, az 1×1, 2×2 és 3×3 V4 képekkel, továbbá az alsó úttípus-előnézetekkel. A panel 32×32 pixeles állomásképein a képek rendkívül kicsik; a réz és az ablak apró részletei a nagy játéknézetben ítélhetők meg.

A két eredeti egyenes útillesztésnél, a vegyes hálózat négy közös élénél és mind a hat új állomás északi és keleti kapujánál a szoftveres pixelteszt folytonos, világos útfelületet kér. A vegyes útillesztéseknél a `PathRules` portbitjei és a koordináták is igazolják a kapcsolódást; a mért öt középvonali ponton átvezetett, útszélességet átvágó fekete sávot a negatív kontroll elutasítja. A mesterségesen feketére vágott állomáskapu kontrollja is elbukik. A mérés a középvonal folytonosságát vizsgálja, a teljes útkeresztmetszetet a kivágások szemléltetik. A síkbeli vízminták a híd nyílásában és a Holdstégnél mindkét témában kék vizet mutatnak; a zölddel lefedett negatív kontroll elbukik. A geometriateszt külön ellenőrzi a száraz közös füvet, a valódi állomásközi vízrést és a hídkivágást. A négy út sarkán látott lila szegély mintái nyílt vízhez, illetve annak legfeljebb kétpixeles élsimítási határához tartoznak; a középpont száraz. A szomszédos állomásoknál feltűnő világos kastélyudvar és utak az előző képen is megtalálhatók; az érintett három állomás V4 SVG-je a korábbi alakzatokat változatlanul megőrzi, és egy beágyazott festett réteggel egészül ki.

Reprodukció az adott checkoutban, Ubuntu/proot alatt:

```sh
ALKONY_V4_VISUAL_PHASE=after /home/flutteruser/flutter/bin/flutter test \
  test/milestones/alkony_v4_placement_pixels_test.dart \
  test/milestones/alkony_v4_visual_geometry_test.dart \
  test/milestones/alkony_v4_visual_cards_test.dart --reporter expanded
```

A `before` kör az `aa10bb3` checkoutban ugyanazt a pixeltesztet és `ALKONY_V4_VISUAL_PHASE=before` beállítást használta. A korábban takart 2×2-es Csillagvonat-peron a közös mélységi sorrendben csoportosított hero és annex után már látható. A két sprite eredeti pinje változatlan. Az új képeket mindkét témában, 2D és 3D nézetben összevetettük a V4 előnézettel; a peron a lerakott játéknézetben is elkülönül. A maszk- és kapupixelteszt önmagában nem méri a tárgyréteg-eltakarást; azt a képi vizsgálat és a külön alkalmazásréteg-ellenőrzés igazolja.

A régi pixelkör eredménye `00:40 +1: All tests passed!`, a fenti teljes új képi + geometriai + kártyakör eredménye `01:03 +3: All tests passed!` volt. A képek Flutter tesztkörnyezetben, szoftveres rendereléssel készültek; telefonos GPU, valódi érintés és fizikai vizuális elfogadás külön, felhasználói teszt.

A Csillagvonat 2×2 peron és a hero közös rendezési kulcsának kamerahatári stabilitását 2D/3D-ben szabályosan csatlakozó Kilátó mellett külön teszt is ellenőrzi. Az ellenőrzés a vetített mélységre és pinre vonatkozik; valós, köztes mélységű idegen prop általi látható takarást ez a fixture nem bizonyít.

A szöveges tesztnaplókban kizárólag a sorvégi szóközöket normalizáltuk; az eredmények és hibaüzenetek változatlanok.
