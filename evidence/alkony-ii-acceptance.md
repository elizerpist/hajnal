# Alkony II – átvételi jegyzék és szerkezeti döntés

Forrás: a felhasználói kérés; `docs/implementation/merfoldkovek/HAJNAL_ALKONY_II_ARTWORK_HANDOFF.md` és `HAJNAL_ALKONY_II_ATTEKINTES.jpg` (5dc4621), a térképi vizsgálati napló, `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md` 5., 14. és `docs/HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO.md` 9. fejezete; `docs/references/source-of-truth/haladas_naptar_stat.png`, valamint a tulajdonos `Screenshot_20261210-111405.png` képe.

A mentett világ és annak kizárólagos írási útja a meglévő store/controller; a kamera, világgeometria és portok közös forrása változatlan. Az asseteket a meglévő `MapArtworkTheme` és `ForestPictureCatalog` oldja fel; a föld- és partfestés meglévő tulajdonosa a `ForestGround`/`_ForestPainter`, Basic nézetben a meglévő `water_board_view.dart` partfestő. A festési közös rész megosztandó, ha mindkét ág használja. A diagnosztika, culling, betöltési policy és adatbázis nem tartozik a feladatba. A célzott vizsgálat valódi csomagolt asseteket, widgetes rajzot, alfa- és pixelkontrollt, 2D/3D, DPR és zoom kombinációt használ; a fizikai elfogadás külön marad.

| ID | Forrás | Kódterület | Átvétel | Igazolás | Állapot |
| --- | --- | --- | --- | --- | --- |
| AII-01 | Felhasználó, átadó A1 | dusk assetek, SVG loader | Pontos 5dc4621 készlet; 84 SVG és 33 preview, beágyazott kép ténylegesen fest | 84 dekódolás, mind a 77 beágyazott képet tartalmazó SVG kép-hozzájárulásának pixelpróbája, 33 PNG | DONE |
| AII-02 | Átadó illesztés, A2 | geometria, retained föld, SVG és part | Holdstég 3×3 belső és út–út/út–állomás okának elkülönítése; csak bizonyított hiba javítása | azonos geometria és kamera mellett izolált alapréteg és SVG; jelölt nyers képek, alpha- és pixelvizsgálat | DONE |
| AII-03 | Átadó A2 | közös renderer | Holdstég/Kilátó/Léghajókikötő 2×2/3×3, két DPR és zoom, 2D/3D, négy forgatás, Basic/Extended; víz és lyuk megmarad | 96 kombináció, belső élminták, 9 Extended és 3 Basic út négy forgatása; vízkivágás negatív kontroll | DONE |
| AII-04 | Felhasználó, átadó A3 | meglévő 3D partfestők | Csak Alkony partfal lilás, sziklás; felszín és port változatlan | 2D/3D A/B alkalmazásképpár, partfal-pixelpróba, geometriadiff | DONE |
| AII-05 | Felhasználó, átadó A3 | Régi assetek, mentés, geometria, napló/culling | Nem változik a Régi készlet, mentés, geometria, lagkezelés, log, culling | diff, teljes architektúrateszt; a két Régi alkalmazáskép korábbi hash-e azonos | DONE |
| AII-06 | Átadó A4 | evidence és engineering journal | Egy összevont teszteredmény és visszakereshető bizonyíték; nincs APK-build vagy kiadás | proot Flutter analyze, 141 teszt a belsővarrat-kontrollal, napló és képek | DONE |

A mátrix a három állomás minden méretének egy földút-portját és a hozzá kapcsolt két utat vizsgálja; a négy forgatás az útassetek teljes készletén is külön ellenőrzött. Az alfa- és belsőél-vizsgálat mintapontokra támaszkodik, nem minden eszköz minden képpontjára. A Holdstég keleti fakapuján a víz megőrzését a meglévő geometriai és klasszikus renderpróba ellenőrzi; a portmaszk csak földút–földút kapcsolatra készül. Fizikai telefonos átvétel és APK ebben a körben nem történt.

A HUMAN build kapuja utóbb a katalógus megváltozott forrás-ujjlenyomata miatt elavultnak találta a generált erdősablonokat. A hivatalos generálás után mind a 31 archívumban bájtszinten azonos a geometriai adattartalom és minden fejlécmező, kivéve az ujjlenyomatot; a frissességellenőrzés 2480 bejegyzéssel átment. A Régi rajzolt assetjei és a geometria változatlanok.
