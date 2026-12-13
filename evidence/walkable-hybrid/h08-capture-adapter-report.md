# H08 capture-adapter: szűk átadás

A root a konkrét módszert a kód módosítása előtt jóváhagyta. Kódtulajdon: csak `test/walkable_path_visual_test.dart` és `compare-app-source.py`; production/exporter változatlan. A közös `Renderer` és `load_maps` az egyetlen forrás-előkészítő/renderelő, mapenként egy cached original példánnyal. A sourceControl-képek nem regenerálódnak.

| ID | Forrás / kód | Elfogadási feltétel | Ellenőrzés / állapot |
|---|---|---|---|
| H08-E01 | Root jóváhagyott módszere / capture metadata | Tényleges matrix16, scale/x/y, DPR, viewport, native size, HUD és crop bounds; no rotation/shear, integer in-bounds crop | DONE: mapping/prohibited-input probe, direkt típusellenőrzés és Dart format; Flutter compilation nem futott itt |
| H08-E02 | H08 / native control ág | Eredeti14 closeup külön; cold sourceControl és6 külön cold comparison, nincs összemosott élességi siker | DONE:16kész natív (eredeti14+2explicit korlát/lámpa) és6külön cold, végső source-comparison |
| H08-E03 | H08 / camera control ág | Mapenként overview, fractional073/137, öt moving LOD és LOD-ready, tényleges kamerával közvetlen forrásképről | DONE:mind18tényleges camera/source/diff ellenőrizve, teljes review-lap megnyitva |
| H08-E04 | H08 / összevetési jelentés | Forrás/blob/SHA/prepared hash/renderverzió, unmasked RGB/alpha, ismert panda+shadow eltérés; normál/menü4 kép és meglévő memória/minőség megmarad | DONE:teljes eredmény,4UIállapot, memory/quality és közvetlen vizuális review a végső jegyzékben |

Módszer: a teljes UI-PNG megmarad; a camera-összevetés csak az aktuális HUD alsó szélének integer physical pixelre felfelé kerekített értéke alatti téglalapot vágja. A forrás ugyanarra a natív pixelrácsra rajzol: `Renderer.render(cropLeft - cameraX*dpr, cropTop - cameraY*dpr, pixelWidth, pixelHeight, cameraScale*dpr)`. A float eltolás nem kerekül; nincs resize, fit vagy pixelmaszk. A16-os matrix azonos scalar zoom/translation alakját és a skaláradatok összhangját a script kizáró kapuja ellenőrzi.

A9 camera-view mindkét mapen0 egyenleggel, álló pandával készül. A statikus forrásból szándékosan kimaradó közös panda és a sprite-ba tartozó árnyék várható dinamikus eltérés; a pontos világkoordinátás sprite-téglalap, talppont és bob a jelentésben szerepel. E pixelek a diffben és a metrikában benne maradnak. Nincs whole-image equality vagy automatikus élességi elfogadás. A cold6 átmeneti minőségbizonyíték külön lista, nem része a14 kész natív kontrollnak.

[Self-check log](h08-capture-adapter-selfcheck.log): a kamera-mapping és öt hibás eset, capture metadata/sourceControl strukturális kapu, Python syntax, továbbá meglévő Renderer kis20×20 szintetikus SVG-vel végzett tört-offset ellenőrzése sikeres. A módosított Dart-fájl formázva, `git diff --check` tiszta. Nem futott capture, Flutter test, analyze vagy build ebben a részfeladatban.

Fordítási kockázat: nincs új csomag vagy production API. `WalkHud` publikus meglévő típus, `WalkCatalog.revision`, `WalkPose.bob`, `Matrix4.clone/storage` és `RenderRepaintBoundary.size/localToGlobal` meglévő API. A normál CI továbbra is lefordítja az opt-in tesztet, majd `CAPTURE_WALK` nélkül a régi korai return miatt nem készít képet. E részfeladat ezt a CI-fordítást nem állítja már lefutottnak.


## Root végső integrációja

A fenti részfeladat-átadás utáni állapotot a `camera-scale-plan.md`, `final-app-capture.log`1/1PASS és `app-source-comparison.log` zárja le. Az első capture teljes mátrixkapuja valódi subunit XY/Z hibát talált; a Page két mátrixépítése azonos XYZ-skálát ad. A source comparison is ezt a szigorúbb framework-szerződést ellenőrzi, további illesztés nélkül.27widget/feature-boundary PASS és háromfájlos analyze tiszta. A végső62állapotból16kész natív,6külön hideg,18camera és4UI a pontos összevetési halmaz; mindkét pálya/source/diff review-lap és a fontos eredetik közvetlenül megnyitva. A 16natív kész eredményhez nem számítjuk a6hideget. A valódi számok,12hideg minőségi frame időtartamai és a renderer/PNG-harness korlát a README/visual-review jegyzékben szerepel. Fizikai elfogadás nincs állítva.
