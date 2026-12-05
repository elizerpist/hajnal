# Az első pálya lapkamotorja

A hegyi tó, erdő, Kilátó és Holdstég ugyanazon a 14×14-es táblán épül. A 7×7-es kameraablakon belül az út két szomszédos mező közös élének közepén folytatódik. Az erdei rajzok ennek a játékszabálynak a méreteire készültek.

[Nagyítható összefüggő út](illeszkedes.png) · [A kilenc kész lapka](utlapkak.png) · [A két Holdstég azonos léptékben](holdsteg-meretek.png) · [Katalógus és geometria](../../../../assets/artwork/milestones/forest/catalog.json) · [Összeállított, szerkeszthető vektorminták](vektoros-mintak/)

## A kilenc lapka

| Játéktípus | 0. megjelenés | 1. megjelenés | 2. megjelenés | Kapuminta 0 fordulatnál |
|---|---|---|---|---|
| Egyenes | Virágos rét · `straight_meadow` | Függőhíd a sziklaszoroson · `straight_gorge` | Fenyves út · `straight_pines` | Ny–K = 10 |
| Kanyar | Tisztáskanyar · `curve_meadow` | Nádas tópart · `curve_reeds` | Páfrányos sziklakanyar · `curve_fern` | Ny–É = 9 |
| Elágazás | Erdei tisztás · `tee_glade` | Forráselágazás · `tee_spring` | Útjelzős elágazás · `tee_waypost` | Ny–K–D = 14 |

Egy cella 128×128 rajzi egység. A vízszintes út középvonala `y=64`. A függőlegesé `x=64`. A száj teljes szélessége **24 egység**. Az északi, keleti, déli, nyugati bit 1, 2, 4, 8. Egy óramutató szerinti negyedfordulatban `(x,y) → (128−y,x)`. Az állomások helyzete a mostani Kertmozihoz hasonlóan rögzített. A készlet és a szabálymotor továbbra is három útformát ismer.

## A grafikák beolvasása

A futásidejű rajz forrása az `assets/artwork/milestones/forest/catalog.json` és az abban megadott SVG-k. A relatív grafikai útvonalak az `assetsRoot` alatt értendők. A `stationCards` teljes Flutter assetútvonalat ad. A `viewBox`, a `pin` és a lapkán elfoglalt `x,y` ugyanebben a 128-as koordinátarendszerben van. A `ground` átlátszó vektoros útfestés, sziklafal, stég vagy talajdísz. Az `isolatedLand` a szabad szélű talaj Bézier-kontúrja. Együttesen adják ki a mintalapon látható lapkát.

| Réteg | Forrás | Transzformáció |
|---|---|---|
| Föld, lejtő, látható oldalfal | Katalógus sziluettje, szomszédság, partprofil | Az egyesített világkontúrt vetítsd |
| Út, palló, szurdok, csónak, virágok | A változat `ground` SVG-je | Lokális negyedfordulat a középpont körül, majd a talaj vetítése |
| Parti sziklák, kavics, füves letörés | `shoreSlots`, saját talpponttal | A hely és a part érintője együtt fordul. Csak a megadott szabad oldalakon látszanak |
| Fenyő, útjelző, nádas, horgászbot, fedett pihenő | `props` és `sprites` | A talppont fordul a cellával. A felálló rajz ott, a helyi méretaránnyal, függőlegesen áll |
| Kártya, név, plusz, érintés | Állomás és érvényes világcél azonosítója | Ugyanazon képkocka vetített horgonya és találati geometriája |

A `previews/*.png` fájlok teljes, átlátszó hátterű készletképek. A minta-SVG-k összeállított, szerkeszthető tervezői nézetek. A játéktér a rétegekből épüljön fel. Így a belső határ eltüntethető, és a fenyő sem fordul fejre. A nested assetmappákat külön regisztráld a Flutter manifestben. A fotó nagyméretű dekódolása a néző megnyitásáig vár.

## Partillesztés és mélység

1. A teljes világ foglaltságából kérd le egy megváltozott mező nyolc szomszédját. A kamera szélén is az ablakon kívüli szomszéd dönt. A négy oldal fizikai talajtalálkozása és az utak kétoldali kapuegyezése külön adat.
2. Fordítsd az izolált rajzot és a szabad oldalak jelölését világkoordinátára. Az azonos közös élnek egy tulajdonosa van. Vízszintes és függőleges élek azonosítója a bal/felső világcsomópont és a tengely. Azonos élt mindkét oldalról ugyanarra a kulcsra normalizálj.
3. Egymás mellett álló száraz mezőknél töltsd ki a két part közét. A referencia 128-as cellán a keleti szomszéd felé használt kötőpoligon egyik szabásmintája `(78,36) (128,22) (177,36) (177,93) (128,106) (78,93)`. A túloldali fele a szomszéd területére nyúlik. Minden élre egyszer alkalmazd. Az egyesített föld egy közös felület és vízkontúr. Az úthoz tartozó csatlakozósáv is folyamatos legyen. Négy teljes száraz negyed esetén töltsd a sarokközt. Pusztán átlós érintkezésnél maradjon víz a sarkon. Három száraz negyednél kis, lekerekített beöblösödés kövesse a hiányzó negyedet.
4. Állomásnál a tényleges földet és a kapu anyagát nézd. A Holdstég keleti kapuja fa a víz fölött. A szomszéd ide a 24 egység széles stégvéghez ér. A nyílt öböl és a kikötött csónak alatt víz marad. A 2×2 állomás négy foglalt cellája a játéké, egyetlen összefüggő 256-os rajza a grafikáé. A belső négyzethatárokon nincs part.
5. A `waterCuts` a terep belső kivágása. Az `openWaterCuts` egy további víznyílás, ha az adott oldal szabad. A föld összevonása után geometriai különbséggel vond ki ezek unióját. A szurdok két partja között a pallók a víz fölött átvezetnek. A nádas kanyar külső, alaphelyzetben délkeleti sarka magából a földformából hiányzik. Ha oda új szomszéd érkezik, a kapcsolódó közös perem simul össze, a nádas változat azonosítója megmarad.
6. A szabad part két rögzített csatlakozási pontja között a `visualSeed` és a világbeli élkulcs alapján adj folytonos, enyhe normálirányú hullámot. Rajzi alapérték 1–3 egység, a port két szélén és szomszédos szakaszok végpontjában az eltolás nulla. A kanyar külső, nagyobb kivágását már a rajz adja. A magot, amplitúdót és mintavételt a kamerától függetlenül számítsd. A fotó, a pályacél és az útmaszk semmilyen véletlen elmozdítást nem kap.
7. A kész, kitett kontúrtól épüljön a 3D oldalfal is. A kamera felé néző szakaszokat annak tényleges érintője és kifelé mutató normálisa szerint rajzold. Mohás tetőél, földes lejtő és árnyalt kövek tagolják. A földbe simuló és a takart belső élekhez nulla oldalfal tartozik. A Basic lekerekített felületén a saját SVG-kontúrt használd. A korábbi négyszögoldal kerekített fedél alól kilógott.
8. A `shoreSlots.requiresOpen` minden iránya legyen szabad. Sarokdísznél akár egy érkező szomszéd is eltakarja az adott szegélydíszt. Nagy állomásnál a dísz talppontjához legközelebbi érintett peremcellát vizsgáld. Egy lerakás után az érintett környék partja frissül. A távolabbi terepminta és minden korábban kiválasztott változat stabil.

A tábla kicsi. Először egész világra helyes, mérhető geometriát készíts. Renderelésnél csak a 7×7-es ablakot, a sziluetthez szükséges környéket és a belógó tárgyakat fesd. A gyorsítótárazás kulcsa tartalmazza a rajzverziót, a változatot, a tájolást és a szomszédmintát. A kamera csak a vetített eredményt érvényteleníti.

## Véletlen lerakás tartós eredménnyel

A választás a sikeres lerakáskor válik véglegessé. A ghost ugyanazt az eredményt tudja előre mutatni. A Basicben épített lapka is kap erdei megjelenést, így későbbi váltáskor már ugyanaz az erdő rajzolódik ki.

- Egy pályához egy tartós, 32 bites előjel nélküli `boardSeed` és egy növekvő `placementSerial` tartozik. Az új lapka sorszáma az utolsó sikeres lerakás sorszáma + 1. A mag, a pontos `variantId` és a rajzverzió a lerakott példányhoz kötődik. A típust és a `turns` értéket a korábbi játékszabály őrzi.
- V1 referencia. FNV-1a 32 bit UTF-8/ASCII bájtokon, kezdőérték 2166136261, bájtonként XOR és szorzás 16777619-cel, minden lépésben modulo 2³². A bemenet `forest-v1|boardSeed|nextSerial|column|row|type`, tízes számrendszer, szóköz nélkül. A hash a vizuális mag, a V1 táblázatbeli index `unsignedHash % 3`. A példában `forest-v1|42|1|5|6|straight` eredménye 3471939920, vagyis `straight_pines`. Rögzíts további egyezési vektorokat a három alakhoz.
- A v15-ből áthozott mezőknél `legacy-v15|column|row|type|turns` az alap. A `legacy-v15|5|6|straight|0` eredménye 4063738644, vagyis `straight_meadow`. A régi mentés független visszaállítása is ugyanazt a már megépített tájat adja.
- A három változat alapból azonos súlyú. A végleges azonosítót tárold, így egy későbbi bővítés sem cseréli le a régi függőhidat. A sorszámot és a készletet ugyanaz a tranzakció módosítja. Sikertelen mentés, elavult revízió, dupla koppintás és kameraátállítás nem fogyaszthat sorszámot. Később ugyanarra a felszabadult mezőre ténylegesen új lerakás új változatot kaphat.

## A Holdstég műszaki rajza

| Méret | Északi kapu | Keleti kapu | Déli kapu | Nyugati kapu | Saját látványelemek |
|---|---|---|---|---|---|
| 1×1, 128×128 | (64,0) | (128,64) | (64,128) | (0,64) | Rövid deszkastég, bot a villás tartón, horgászkosár, nádas és vízfény |
| 2×2, 256×256 | (64,0) | (256,64) | (192,256) | (0,192) | Tört vonalú palló, kikötött csónak evezővel, fedett pihenő, lámpás, horgászhely |

A két rajz üres horgászhelyet ábrázol. A térkép pandája a meglévő szereplőrétegből érkezik. A jutalomfotón egyetlen panda emeli ki a holdsarlót a vízből. A kártya kivágása a végleges fotóból készült. A képek csomagbeli mérete a telefonos jutalomnál 1080×2412, a stég és a mozi kártyájánál 512×512, a Kilátó kártyájánál 384×384 pixel. A teljes fotó középső részéhez külön, 1089 pixel széles részletrajz készült, a végleges képen a motívum natív szélességénél kisebb. A néző képaránytartó nagyítást és biztonságos felső visszagombot használjon.
