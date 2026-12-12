# Csillag állomások — szoftveres képi ellenőrzés

A 24 PNG a tényleges `WaterBoardView`-t mutatja szintetikus, lerakott állomással és négy szomszédos úttal. Fájlnév: állomás, méret, `classic`/`dusk`, `2d`/`3d`. Ubuntu proot ARM64, Flutter teszt-engine, 700×700, DPR 1; nem telefonos felvétel. Újraindítás: `CSILLAG_CAPTURE=1 flutter test --no-pub test/milestones/csillag_station_visual_test.dart`.

A képpontos kapukontroll 88/96 kapu középvonalán öt-öt mintát és egy vízszínű egyetlen pixelre érzékeny negatív kontrollt vizsgál. Az 1×1-es déli kapukat (8 eset) a meglévő állomásnév-címke takarja, ezért ott nem mér láthatatlan pixeleket. A kontroll nem garantálja a kapu teljes szélességét és nem osztályoz minden lehetséges vízszínt. Az Alkony/3D/1×1 Csillagvonat északi középvonalán a változatlan eredeti artwork csillagszikrája két pixelen rárajzolódik az útra. Az itt láthatóak szoftveres ellenőrzések, nem fizikai elfogadás.

Az öt galéria három-három külön kártyáját a `csillag_gallery_widget_test.dart`, a 22 út + 10 állomás kártya- és viewport-kontrollját a `csillag_dense_cards_test.dart` ellenőrzi. Az eredeti jutalom/készlet/megtekintés és a régi állomások új jutalmának késleltetett, idempotens kiosztása a `csillag_station_rewards_test.dart` tesztben követhető.
