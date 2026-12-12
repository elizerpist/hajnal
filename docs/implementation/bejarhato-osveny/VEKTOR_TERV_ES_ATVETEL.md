# Ösvény – teljesen vektoros telefonos tesztjelölt

Forrás: a tulajdonos „teljesen vektoros telefonos tesztbuild” kérése, 2026-12-12.
Appalap: `67d4b6efd191cd3ad5d3cc837b7e8c20347c29d3`, HUMAN v136.
Ez felülírja a korábbi TERV_ES_ATVETEL W09 raszteres előírását.
Referencia: `docs/prototypes/tarsaspalya/36-alkony-eredeti-kilato.svg` (blob `fe3fd4443d720c975ae60051c86075f5ef184dac`), a benne megadott út-/kastély-/hídkorrekciók; korábbi `evidence/walkable-path/app-01-initial.png`. Általános spec: HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO §2, §9/21, §25; designnkovetelmenyek.png és haladas_naptar_stat.png. A mostani kérés a pálya sziluettjét, méretét, pozícióját, Alkony-palettáját kéri, nem pixelazonosságot. HTML-komponens nincs érintve.

## Architektúrakártya és újrahasználat

A meglévő WalkNetwork/WalkSession marad a gráf és csak memóriában élő séta egyetlen állapottulajdonosa. A WalkController az egyetlen szándék→állapot írási út és az erőforrás-életciklus tulajdonosa. A WalkPage a meglévő InteractiveViewer kamerát és WalkTapSequence-t használja, a HUD sem változtat játéklogikát. A controller assetportja→BundleWalkAssets adapter tölti be a hálózatot és a vektoros jelenetet; a UI csak az előkészített, változatlan view adatokat rajzolja.

A meglévő flutter_svg + vector_graphics decoder és Canvas.drawPicture (a ForestPictureCatalogban már használt mechanizmus) készít újrahasznált ui.Picture rajzparancsokat. Nem másolunk catalog/scheduler/cache motort: három fix réteg egyszeri előkészítése nem dinamikus cache. A Picture vektorparancs, nem ui.Image. A régi térkép katalogusához/renderelőjéhez nem nyúlunk. SVG-parse/vektor-előkészítés csak az assetadapterben, belépéskor; kamera/tick alatt nincs ilyen munka. Statikus, előtér-, jelölés- és pandaréteg külön repaint-jel. Nincs toImage, drawImage, képtile vagy raszteres fallback az új Ösvényben. Az offline export az eredeti SVG bitképeit saját vektoros rajzokkal helyettesíti és kiszűri a rejtett/editor-only rétegeket. A gráf számszerű geometriája változatlan.

Diagnosztika: meglévő FrameTiming + időeloszlás + vágólap adapter. Első megnyitás ideje és előkészítési számlálói külön; négy meleg művelet saját ablakban. Fizikai mérés a tulajdonosé; szoftveres teszt nem telefonos eredmény.

## Munkaterv és fájltulajdon

1. Offline vektoros artwork/export: scripts/export_walkable_path.py, új artwork forrássegéd, assets/walkable_path/, test/export_walkable_path_test.py. Víz/fű/fák/kövek/állomások/panda helyettesítés, belső SVG audit, determinisztikus export. Önálló agent.
2. App adapter/controller/view/painter, pubspec, boundary és erőforrástesztek: fő agent. Meglévő gráf/séta/gesztusok változatlanok. Szerződés: network.json `vectors:{map,foreground,panda}` SVG assetutak; `panda:{width:24.64,height:24.64,foot:[12.32,21.56]}`. Map és foreground SVG viewBox azonos a pályával; panda viewBox `0 0 128 128`.
3. Független read-only audit: teljes map journal/spec és régi kimenetek, renderer/reuse/boundary kockázatok, kiadási kapuk. Nem szerkeszt appfájlt, nem indít buildet.
4. Integrált célzott model/widget/resource/boundary/export tesztek, analyze, appból erős zoom út+állomás PNG és öt művelet számlálói. Journal és checklist frissítése.
5. Commit/push a feature és engedélyezett HUMAN refre; exact-SHA draft ellenőrzése és egyszeri teljes CI→aláírás, versionCode >136. Tényleges letöltött APK aláírás/package/version/build SHA/SHA-256; átadás, megállás.

1–2 többnyire függetlenek, rögzített assetszerződéssel; 3 önálló olvasás. A közös integráció és kiadás soros.

## Elfogadási jegyzék

| ID | Forrás / kódterület | Feltétel | Bizonyíték | Állapot |
|---|---|---|---|---|
| V01 | Kérés 1 / artwork-export | Víz, talaj, út, hidak, fák, kövek, állomások, panda, jelölés valódi vektor; nincs bitmap az SVG-ben sem | XML/hivatkozás audit, futó adapterteszt | DONE |
| V02 | Kérés 1 / artwork | Meglévő sziluett, méret, pozíció, Alkony-paletta; vektoros helyettesítések | forrásmapping és appképek | DONE |
| V03 | Kérés 2 / adapter-controller | Egyszeri parse/rajzparancs-előkészítés; nincs képpé lapítás/fix cache; dispose/race biztonság | resource/boundary teszt | DONE |
| V04 | Kérés 2 / painter | Statikus, előtér, panda, jelölés és HUD külön; pan/zoom/séta nem készíti újra a geometriát | négy meleg számlálós widgetkontroll | DONE |
| V05 | Kérés 3 / meglévő domain | Exact útgeometria, 170 mező, +1, ár/jelölés, animáció, tap/drag/pinch megmarad | hálózati diff, model/widget regresszió | DONE |
| V06 | Kérés 3 / határok | Régi Mérföldkövek/DB/személyes mentés érintetlen; új játékfunkció nincs | git diff, architecture suite | DONE |
| V07 | Kérés 4 / tényleges assetek | Minden betöltött SVG és tranzitív href bitmap/fallback-mentes, csomagolt Ösvényben sincs PNG | bundle audit, export negatív tesztek | DONE |
| V08 | Kérés 4 / vizuális evidencia | Erős zoom közeli út + állomás tényleges appból | szoftveres screenshot, vizuális vizsgálat | DONE |
| V09 | Kérés 4 / diagnostics | Első megnyitás, drag, pinch, séta, drag+séta külön mérhető | teszt és telefonos mérési útmutató | DONE |
| V10 | Kérés 4 / jelentés | Szoftveres/fizikai eredmény elkülönítve; nincs automatikus raszterre visszaállás | napló és képernyőfelirat | DONE |
| V11 | Átadás / journal-CI | Célzott ellenőrzés, pusholt forrás+journal, exact jelölt teljes CI és egy aláírt HUMAN | Actions futás | PARTIAL |
| V12 | Átadás / APK | Rátelepíthető csomag/aláíró, magasabb verzió, letölthető APK és tényleges SHA-256 | artifactazonosság és helyi letöltési jegyzék | PARTIAL |

A végső build előtti snapshotban csak V11–V12 maradhat PARTIAL (kiadás); ezek a letöltött APK melletti végső jegyzékben zárulnak. A fizikai teljesítmény és telefonos elfogadás PENDING, USER ONLY.

## Build előtti lezárás

V01–V10 DONE: [konszolidált technikai és vizuális bizonyíték](../../../evidence/walkable-vector/README.md). Az elkészült 4× út- és állomásképek közvetlenül ellenőrizve, a három tényleges runtime SVG tartalmasan kirajzolva és auditálva. A 170 mező numerikus geometriája az alaphoz azonos; régi feature/DB/Android diff nincs. Célzott regressziók és teljes architecture suite, majd a korrigált új kontrollfájl + vizuális teszt 12/12; analyze hibamentes, export 17/17. A read-only review két konkrét észrevétele reprodukált és javított. V11–V12 kizárólag kiadási/letöltési lépések, a végleges APK melletti jegyzék zárja őket DONE-ra. Fizikai mérés nem történt.
