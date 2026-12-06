# Erdő V8 megvalósítási és átvételi lap

Forrás: `docs/implementation/merfoldkovek/HAJNAL_ERDO_V8_IMPLEMENTACIOS_PROMPT.md`, `erdo-v8/DIAGNOSZTIKA.md`, `GRAFIKA.md`, `allomasok.json`, `jutalmak.json`, `holdsteg-ut.webp`, `zoom.webp`, `allomaslapok.webp`, `jutalomkepek.webp`, `terkep-debug.webp`. Kiindulás: `faa67c8c2d6cdd9d03ecf7534f3ea0c230185452`.

## Szerkezeti kártya
A tartós pálya, készlet és jutalom egyetlen forrása a meglévő `WaterBoardRepository`/V18 adatbázis; változtatás csak a `WaterController` és a meglévő store útvonalán történik. Az állomások közös jegyzéke `milestone_definition.dart`, grafikai forrása a `forest/catalog.json`. A kamera munkamenetbeli állapotát a `WaterController`, a vetítést a közös `BoardCamera`/`BoardFrame` birtokolja. A diagnosztikai munkamenet a térkép route életciklusához kötött és nem módosít tartós termékadatot; az UI megjelenít és szándékokat továbbít. A lerakás mérőpontjai az eredeti controller–store–repository útvonalra kerülnek, nincs második algoritmus vagy DB írási útvonal. A százakat meghaladó meglevő oldal-/rajzolófájlok meglévő renderelési felelősségükben maradnak; az új diagnosztikai gyűjtő és konzol külön fájlokat kapnak.

| ID | Forrás / kód | Feltétel | Bizonyítás | Állapot |
|---|---|---|---|---|
| H8-01 | prompt 1; forest katalógus, Holdstég SVG | javított part, déli kapu és előnézet | grafikai script és 2D/3D illeszkedési képpontteszt | DONE |
| H8-02 | prompt 2; kamera/controller | öt zoom, fókuszmegőrzés, két shell/2D/3D és pontos találat | kamera/widgettesztek átmentek; szélső fókusz telefonon függőben | PARTIAL |
| H8-03 | prompt 3; állomásjegyzék/katalógus | három méret és három külön, tartós, idempotens jutalom | három méret és jutalomtesztek, valamint a 320×740-es, 2× betűméretű fullscreen méretválasztás célzott próbája átment | DONE |
| H8-04 | diagnosztikai terv H1–H4; route/vezérlő/store/renderer | műveletenkénti, egységes órás pontos mérőpontok és befagyasztható kétfüles konzol | célzott vezérlő/widget/határteszt átment; a revízióhoz társított határfestés rögzítése készült; engine frame- és fizikai kijelzés-párosítás, telefonos próba függőben | PARTIAL |
| H8-05 | prompt HUMAN | egyetlen aláírt, vizuálisan átnézett és publikált commitazonos APK | aláírás, natív kiadási próbák és publikálás hátra van | NOT DONE |
| H8-06 | szerkezeti szabályok | egy tulajdonos és meglévő mechanizmusok; új határteszt | milestones boundary suite átment; teljes CI nem futott | PARTIAL |

## A korábbi akadály javítása
A 320×740-es, 2× betűméretű fullscreen állománypanel méretgombját a zoomsor takarta. A panelt szükség esetén a bal alsó HUD fölé helyeztük; az eredetileg elbukó célzott teszt átment. A telefonos elfogadás és a release-futás eredménye még nem ismert.

A 3052012 commit CI-futása öt szerkezeti szabálysértésnél állt meg; APK nem készült. A clipboard, a frame-időzítés és a vizuális tokenek közös tulajdonost kaptak; az érintett szerkezeti és konzoltesztek újból lefutottak. A készülék OS-verziója jelenleg `unknown`.
