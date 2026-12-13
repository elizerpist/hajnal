# 37-es lámpafény és közeli korlát: pontos offline javítás

Jóváhagyott scope: a H08 kontroll valós hibájának javítása; runtime-kód változatlan. Az eredeti forrás változatlan; a korábbi `86bd7b7f6d9f396a` készletből igazolt célzott javítással elkészült a `2a1c66925abd2bfe` végleges offline készlet.

## Architektúra és döntés

Az egyetlen raszterelő továbbra is `walk_hybrid_tiles.Renderer`. A forrásadapter deklarálja az eredeti rajzsorrendet; a közös offline renderelő hajtja végre a szükséges OVER/ATOP műveleteket. Nincs második renderer, runtime-feldolgozás vagy új függőség. A sima SVG-k meglévő natív renderhívásútja változatlan marad. Az opcionális, kizárólag felső szintű ATOP-program csak a 37-es előtérben szükséges.

A négy közeli lámpa két külső fényellipszise eredeti helyén marad a dekorációban. Az előtér forrás szerinti addigi korlát/lámpatest pixeleit ugyanazzal a fénnyel SOURCE_ATOP színezzük, alfaváltozás nélkül. A későbbi szilárd részek az eredeti sorrendben következnek. Premultiplikált csatornákon: `G over F over B = tint_ATOP(G,F) over G over B`. Így a későbbi állomás ismét takarja a külső fényt; a fény korláton megjelenő eredeti hatása is megmarad. A későbbi állomás és az előtér szilárd részeinek maradék bináris alfaátfedése a teljes 1×, négy lámpa 16× és teljes lila átfedés 16× kontrollokban nulla.

A Kockavölgy `basalt-field` lila ellipszise is a korlát után következik az eredetiben: az eredeti dekorációban marad, és egy kilencedik, pontosan azonos ATOP művelet őrzi meg a korlátra jutó színét. A normál OVER passokat a natív librsvg közvetlenül ugyanabba a Cairo recording kontextusba rögzíti; a minden passhoz nested recordingot használó első kísérlet AA-alfa eltérése miatt nem került elfogadásra.

Az adapter ATOP-elemei származtatott színezési műveletek, eredeti elemre hivatkozó, pontosan ellenőrzött transzformációval és attribútumokkal; az eredeti látható primitívek tulajdonosa a normál OVER-leltárban továbbra is egyértelmű. Ismeretlen vagy beágyazott kompozíciós operátor elutasítandó.

## Elfogadás

| ID | Forrás / tulajdonos | Feltétel | Bizonyíték | Állapot |
| --- | --- | --- | --- | --- |
| O01 | H08 / adapter | Mind a négy lámpánál eredeti glow/rail/station sorrend, csoport-alfa ellenőrizve | SVG-leltár, teljes1x + négy16x lámpa + lila16x kontroll; maradék átfedés0 | DONE |
| O02 | H08 / közös Renderer | ATOP megtartja F alfáját; a két kompozíció RGBA-ja félátlátszó és élsimított pixeleken is egyezik a kerekítés korlátján belül | RED→GREEN szintetikus és egzakt racionális algebrai teszt; hibás operátor elutasítása | DONE |
| O03 | H07 / exporter | Változatlan síkok natív útja és fájlbájtjai megmaradnak; pontos változási bounds és csempelista | Korlátos korrekciós export és hashjegyzék | DONE |
| O04 | H07 / producer | Minden megváltozó runtime-pixel ugyanazzal az Ubuntu librsvg 2.58.0 / Cairo 1.18.0 / Pillow 10.2.0 környezettel készül | Hiteles online run/artifact, származtatási receipt | DONE |
| O05 | H08 / evidence | Az eredeti 37-es overview és út–erdő képhez igazolt javítás; külön rail/lamp/station crop, változatlan kontrollok megtartása | Tényleges RGBA és képi kontroll | DONE |
| O06 | H07 / manifest | Aktuális inputhash/revision, teljes fájlleltár és minden varrat szigorú ellenőrzése | Végső célzott + teljes Python kapu | DONE |

A korrekció 39 eredeti sávra korlátozódott; 237,535 másodperc alatt elkészült az eredeti producerverziókkal. A régi core-ok 471470080 bájtja pontosan reprodukálódott, 106292299 bounds-on kívüli pixelpozíció változatlan. A hitelesített online run `49045599707`, artifact `16646778304`; a delta 70 módosított, 2 új és 3 üressé vált csempe, 5619 változatlan fájl mellett. A runtime publikálás a fő végrehajtó értesítése és az SDK leállása után történt.

Az O03/O04 bizonyítéka `occlusion-repair-receipt.json` és `occlusion-artifact-receipt.json`; O05: `source-controls/comparison-audit.json` és a megtekintett javított képek, maximum RGB 4/5/5, alfaeltérés nulla; O06: `final-python-tests.log`, 26/26 PASS, 85,175 s, teljes 17319 varrat. Részletes módszer és eredetlánc: `export-report.md`. Ezek offline kapuk; a tényleges appképi és fizikai telefonos H08-átvétel külön, a fő végrehajtó feladata.
