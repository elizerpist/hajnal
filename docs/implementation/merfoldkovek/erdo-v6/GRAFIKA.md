# Az erdei pálya és a Vámpírkastély grafikái

A kész grafika commitja [44cdffaf](https://github.com/elizerpist/hajnal/commit/44cdffafee8e8f32077898118c7a8f4b51026486). Az [állomáslap](allomaslapok.webp) az alkalmazásnak szánt rétegekből készült. A [három jutalomkép](vampirkepek.webp) az elfogadott eredetiket mutatja. A lapok alatti nevek a dokumentáció és az archívum számára azonosítják a képeket. A fullscreen nézőben csak a fotó, a vissza gomb és több képnél a lapjelző jelenjen meg.

## Az állomások készlete

Az új rajzok elérési útját, a talaj körvonalát, a kapukat, a kártya helyét, a rétegenkénti kellékeket és talppontokat az [allomasok.json](allomasok.json) tartalmazza. Ezt a fejlesztő a meglévő [erdőkatalógusba](../../../../assets/artwork/milestones/forest/catalog.json) dolgozza be. Az útgeometriát a kapu középvonala és felülete határozza meg. A díszítés és a fotó nem befolyásolja a játékgráfot.

| Állomás | 1×1 | 2×2 | 3×3 |
|---|---|---|---|
| Kilátó | V5 domb és kiülő | V5 hegyekkel körülzárt tó | Két hegyvonulat közé mélyülő tó, erdős part és dombon ülő panda. A földön külön talppontja van a pandának. |
| Kertmozi | Meglévő V5-kompozíció | Meglévő V5-kompozíció | Erdei amfiteátrum teraszos padsorokkal, önálló vetítővászonnal és négy bejárattal. |
| Holdstég | Meglévő kis stég | Meglévő ívelt stég | Félholdban forduló pallósor, két horgászhely, kikötött csónak és sziklás öböl. A keleti csatlakozás fa a nyílt víz fölött. |
| Fényszövő | Hófoltok az asztali szövőszék körül | Havas partszakasz és szövőműhely | Hegyi tisztás olvadó hóval, széles világító szövőszék, sekély víz és fenyves. |
| Vámpírkastély | Két tornyos várkapu | Kőudvaros kúria oldalépülettel | Tornyos fellegvár, külön harangtorony, sakktáblamintás kőterasz és fenyves. |

A 3×3-as kivitel mind az öt helyszínnél önálló kompozíció. A kilenc mezőt egyetlen összefüggő tereprajz fedi. A vásznak 128 egység/mező kalibrációjú szerkeszthető SVG-k. A hét új talajrajz a [stations](../../../../assets/artwork/milestones/forest/stations), a nyolc új álló kellék a [props](../../../../assets/artwork/milestones/forest/props) mappában szerkeszthető. A [previews](../../../../assets/artwork/milestones/forest/previews) mappában a földet és a kellékeket együtt mutató, áttetsző 384², 768² vagy 1152² PNG-k találhatók. Ezek a sínhez, a méretválasztóhoz és összehasonlításhoz használhatók. Játékban a terep a világ síkjában marad, az álló kellékeket a renderer a talppontjuk szerint helyezi el. A Kilátó PNG-előképe az egyetlen pandát már megmutatja, a térképen a külön pandaréteg kerül a talaj fölé.

A Fényszövő három méretében a `snow-in-sheltered-ground` csoport világos, kékesszürke alsó kontúrú hófoltokat rajzol a szövőszék melletti árnyékba és a fenyők tövéhez. Az út ezután kerül rá. A két kisebb méretben a régi kompozíció, a csatlakozók, a sprite-ok és a már elhelyezett állomás kulcsa továbbra is használható. Az ajándékfotó a V5-ös havas, sarki fényes panda.

### Kapuk és vetítővászon

Egy `s×s` rajz oldalhossza `L = 128s`. A 24 egység széles földút középvonala az alábbi ponton ér a szomszédhoz. A kapucella a bal felső saroktól mért nullaindexű offset.

| Oldal | Kapucella | Kapuközép | Kik használják? |
|---|---|---|---|
| Észak | (0, 0) | (64, 0) | A négy jutalomállomás |
| Kelet | (s−1, 0) | (L, 64) | Mind az öt állomás. A Holdstégnél fa palló. |
| Dél | (s−1, s−1) | (L−64, L) | A négy jutalomállomás |
| Nyugat | (0, s−1) | (0, L−64) | A négy jutalomállomás |

A 3×3-as Kertmozi vásznának hordozója `forest_cinema_screen`. Helyi talppontja (90, 95), világon belüli talppontja (189, 144), méretaránya 1,3. A kép helyi sarkai körüljárási sorrendben (21, 32), (159, 28), (159, 80), (21, 84). A kártya helyétől független felületet a `screenSurface` írja le az állomásadatban. A renderer ugyanazzal a leképezéssel rajzolja és teszi érinthetővé a képet. A 3D vászon a felállított kellékhez igazodik. A meglévő mozielőnézet jelenik meg rajta az ismert szürke/színes állapotban. A kártyák elrejtésekor a vászon a megszokott módon használható. A méretválasztó PNG-jén a vászon üres, hogy a térképi tartalom ne duplázódjon.

## A három kép és felhasználása

A [jutalmak.json](jutalmak.json) tartalmazza a sorrendet, az eredeti és a két export méretét, az egyedileg beállított kivágást és a kilenc fájl SHA-256 lenyomatát. A [jóváhagyott forrásképek](../../../../art-source/milestones/vampirkastely) 841×1870 pixelesek. A telefonos [PNG-k](../../../../assets/artwork/milestones/rewards) ezekből középre illesztett, aránytartó Lanczos-méretezéssel készültek 1080×2412 képpontra. A széleken a fotó folytatódik. Az export nagyobb vásznat ad, a forrás részletességét őrzi. Mindhárom négyzetes kártya egyedileg választott 1080×1080-as képrészből készült, 512×512 pixelen.

| Sorrend és kulcs | Mi látszik? | Kártyakivágás bal felső pontja a telefonos exporton |
|---|---|---|
| 1 · `vampir_tukor` · A gróf tükre | A gróf egy aranykeretes tükörbe néz. A tükörképet apró denevérek rajzolják ki, egyikük a vörös csokornyakkendőt tartja. | (0, 465) |
| 2 · `vampir_hajnal` · Befőzött hajnal | A panda két mancsában tartott befőttesüveg alján hegygerincek fölött felkel a nap. Az üveg meleg fénye világítja meg az arcát. | (0, 685) |
| 3 · `vampir_bastya` · Bástyalépés | A panda egy sakkbástyát emel fel. A boltíven át a levegőbe emelkedett, valódi kőtorony látszik. | (0, 330) |

A térképi kártya borítója az első fotó. A két további kártya az archívumban segít közvetlenül elérni az adott képet. A három eredeti fájl szerkesztési forrás, a Flutter csomaghoz csak a futásidejű képek tartoznak.

## Ellenőrzés

A repó gyökeréből futtatható. Python és Pillow szükséges.

```sh
python3 docs/implementation/merfoldkovek/erdo-v4/verify_assets.py
python3 docs/implementation/merfoldkovek/erdo-v5/verify_design.py
python3 docs/implementation/merfoldkovek/erdo-v6/verify_design.py
```

A V6 ellenőrző kilenc összeállított állomásképet, 33 kaput három-három ponton, az átlátszó sarkokat, a forrás-SVG-ket, a három havas változatot és a mozivászon geometriáját ellenőrzi. Az eredeti fotókat, a fullscreen exportokat és a négyzetes kivágásokat fájllenyomat, méret, képszéli változatosság és visszamért képtartalom alapján vizsgálja. A telefonos csatlakozás, a frame-idő és a tényleges megnyitás próbái az [átvételi mátrixban](../ERDO_V6_ATVETEL.md) vannak.
