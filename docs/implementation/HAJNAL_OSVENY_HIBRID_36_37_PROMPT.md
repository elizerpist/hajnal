# Hajnal · Bejárható Ösvény · Két Alkony-térkép, egy panda

## Végrehajtandó feladat

A meglévő Flutter-alkalmazás **Mérföldkövek → Új · Ösvény** képernyőjén valósítsd meg a hibrid térképmegjelenítést és a felső térképválasztót. Mindkét pálya legyen ténylegesen bejárható, egy közös játékállapottal. Azonos lépésen, azonos egyenleggel, ugyanazzal a pandával lehessen összehasonlítani a két rajzot. Készítsd el az exportot, a csomagolt erőforrásokat, a működő appot, az ellenőrzéseket és az átadást.

A kép maradjon éles a teljes támogatott nagyítási tartományban, **húzás és kétujjas nagyítás közben is**. A statikus látványt az eredeti rétegekből előre, több felbontásban kell elkészíteni. Az utak járható felülete, lépéshatárai és interaktív jelölései vektorosak maradnak. A mostani döntés felülírja a v137 kizárólag vektoros futtatását és a legelső prototípus pályaváltást kizáró előírását. Mindkét rajz ugyanazt a hibrid megjelenítőt használja. A menü pontosan két térképet kínál.

![A bal oldalon a Klasszikus pálya nyitott menüvel, a jobb oldalon a Hegyvidék a váltás után. A panda mindkét képen a Kilátónál áll.](../prototypes/tarsaspalya/38-alkony-palyavalaszto.png)

A [képernyőterv](../prototypes/tarsaspalya/38-alkony-palyavalaszto.png) két 412 × 892 logikai képpontos mintát tartalmaz kétszeres felbontásban. A bal és jobb kép két egymást követő telefonképernyő. A térképkivágás a Kilátóhoz igazított példa. A terv dokumentációs referencia. A vezérlőket Flutterben építsd fel, a térképet az alábbi önálló forrásokból állítsd elő.

## 1. Melyik ágról és melyik rajzból dolgozz

Repó `elizerpist/hajnal`. A prompt és a 37-es rajz a `design/hajnal-tarsaspalya-svg` ágon van. **A Flutter-kód alapja a működő appág.** Ellenőrizd az aktuális távoli állapotot, a munkafát és az alábbi commitokat. Meglévő munkát őrizz meg.

| Szerep | Rögzített forrás |
|---|---|
| Működő app és jelenlegi kinézet | `feat/hajnal-osveny-vector` · [b4a103e3b7dfd30413f4c417ad0b758736d2bf0c](https://github.com/elizerpist/hajnal/tree/b4a103e3b7dfd30413f4c417ad0b758736d2bf0c) · HUMAN v137 |
| Klasszikus, belső kulcs `alkony36` | Az appalap [assets/walkable_path](https://github.com/elizerpist/hajnal/tree/b4a103e3b7dfd30413f4c417ad0b758736d2bf0c/assets/walkable_path) könyvtárának `map.svg`, `foreground.svg`, `network.json` fájljai és a jelenlegi exportáló. A [36-os szerkesztési forrás](../prototypes/tarsaspalya/36-alkony-eredeti-kilato.svg) git blobja `fe3fd4443d720c975ae60051c86075f5ef184dac`. |
| Hegyvidék, belső kulcs `alkony37` | [37-alkony-vektoros.svg](https://github.com/elizerpist/hajnal/blob/44b55caf01932d33d6059d36b1f832fa5479e509/docs/prototypes/tarsaspalya/37-alkony-vektoros.svg) · commit `44b55caf01932d33d6059d36b1f832fa5479e509` · blob `f838721950722aa7b0bc9d5983ec4ff6245e8c79` |
| Közös panda | Az appalap [panda.svg](https://github.com/elizerpist/hajnal/blob/b4a103e3b7dfd30413f4c417ad0b758736d2bf0c/assets/walkable_path/panda.svg) fájlja · blob `965042971152b4d03065751023a304b39cca776d` |
| Előzmény a képcsempékhez | [67d4b6efd191cd3ad5d3cc837b7e8c20347c29d3](https://github.com/elizerpist/hajnal/tree/67d4b6efd191cd3ad5d3cc837b7e8c20347c29d3) · HUMAN v136 · egyszeres felbontási szint, 2 px/egység |

1. Az ellenőrzött appalapról indulj külön feature ágon. Ha az appág azóta előrébb tart, ellenőrizd a közös előzményt, és az újabb kompatibilis kódból dolgozz. Javasolt név `feat/hajnal-osveny-hibrid-36-37`. Az azóta érkezett appváltozásokat integráld. A designág teljes tartalmának beolvasztása visszahozhat régi appkódot. Csak a hiányzó rajzot, ezt a dokumentumot és a hozzá tartozó képernyőtervet emeld át az adott revízióból. A 37-es forrás a repóban maradjon a fenti blobbal. Jegyezd fel a tényleges alapot és forrásrevíziókat.
2. A munka elején olvasd el a repó `AGENTS.md` előírásait, az appágon a teljes `docs/implementation/merfoldkovek/TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md` naplót és a `docs/implementation/bejarhato-osveny/` mindkét átvételi tervét. A korábbi [Ösvény-prompt](HAJNAL_BEJARHATO_OSVENY_PROTOTIPUS_PROMPT.md) lépésmodellje és a [25-ös útjegyzék](../prototypes/tarsaspalya/25-utjegyzek.md) továbbra is érvényes. Futtasd végig az architektúra- és újrahasználati ellenőrzést. A lent megadott átvételi jegyzékből készíts friss, bizonyítékokkal követett munkapéldányt.
3. Nézd meg az appág `evidence/walkable-vector/` tényleges képeit, különösen az indulásról, a hídról, a kastélyról és a 4× nagyításról készült mintákat. A 36-os látvány alapja a **v137-ben már vektorra átrajzolt** változat. A nyers 36-osban korábbi beágyazott képek is vannak. Használd a `scripts/export_walkable_path.py` és a `scripts/walk_vector_artwork.py` meglévő előkészítését, így marad meg a mostani grafika.
4. A változás a Bejárható Ösvényre korlátozódik. A bal oldali **Régi** cél, az építős játék, annak 16×16/v19 állapota, a jutalmak és a személyes mentések maradjanak érintetlenek. Nincs új adatbázis, migráció, tartós mentés, időzár, gyorsutazás vagy ajándékosztás. A két rajz a fix Alkony azonos játékszabályú változata. Minden szükséges erőforrás offline elérhető.

## 2. A felső lenyíló menü

- Első belépéskor **Klasszikus**, 0 lépés, panda a Kilátónál. A térkép teljes képernyős, a kezelőpanel a SafeArea területén belül marad. Fent visszanyíl, az élő `Ösvény · 0 lépés` felirat és a diagnosztikai gomb. A második sorban balról jobbra térképválasztó, **+1 lépés**, kicsinyítés, nagyítás. A séta és az utolsó út költségének meglévő felirata maradjon elérhető.
- 412 pont szélességen a panel maradjon két sorban alapállapotban, 8 pontos külső margóval. A mintában a második sor elemei 150 / 102 / 48 / 48 pont szélesek, 8 pontos közökkel. Használd a meglévő téma betű-, szín-, keret- és gombszerepeit, köztük a `HajnalStyle` és a `WaterVisual` megoldásait. Ezek tervméretek. Szűk nézetben és nagy szövegnél tördelj tartalom szerint, 48 pontos érintési célokat megtartva.
- A választón térképikon, az aktív név és lefelé mutató nyíl látszik. Nyitva a nyíl felfelé fordul. Alatta a térkép fölé nyíló, világos, lekerekített menü jelenik meg két sorral. **Klasszikus** és **Hegyvidék**, ebben a sorrendben. Mindkét sor elejére az adott pálya Viharkertész üvegházának előre elkészített, 40 × 40 pont méretű előnézete kerüljön. A kijelölt sor kapjon levendulaszínű hátteret és pipát. Az előnézetek megnyitása ne töltse be a másik teljes térképet. A menü nyitása nem módosítja a kamera méretét vagy helyét.
- Használd a projekt meglévő menümegoldását vagy az illeszkedő Flutter menühorgonyt. Billentyűzet, fókusz, képernyőolvasó, aktuális választás és betöltési állapot is működjön. A gomb akadálymentes neve például „Térkép kiválasztása, Klasszikus”. A visszalépés először a menüt csukja be. A külső koppintás és az aktív sorra bökés költségmentesen bezár. Egyik érintés sem érheti el az alatta fekvő utat. Csippentés vagy húzás elengedése sem lehet útválasztás.

## 3. Egyetlen játékállapot és két külön vetület

Az érintett feature a `lib/features/walkable_path/`. A jelenlegi `WalkNetwork` a szegmenshez köti a poligont és a mintapontokat, a `WalkPlan.poseAt` pedig ebből ad képi pozíciót. Ezt a kötést válaszd szét. A domain közös gráfot, logikai csúcsot és időbeli előrehaladást birtokoljon. A képi helyet a kiválasztott térkép geometriája adja.

- Tartsd meg a jelenlegi `WalkNetwork` útválasztását, stabil holtversenyét, `WalkSession` állapotgépét és az egyetlen `WalkController` írási utat. Egy képernyőhöz egy munkamenet, egy egyenleg, egy útiterv és egy sétaóra tartozik. A térképkulcs a megjelenítés része. A vetületváltás nem indíthat új játékot vagy új útkeresést.
- A két nézet egy közös, változtathatatlan gráfot használjon. Álló helyzetben a panda helyét az állomás azonosítója vagy a meglévő belső csúcsazonosító adja, például `kilato--kertmozi:5`. Menet közben őrizd meg az útitervet, az aktuális szegmens azonosítóját, irányát, az eltelt aktív időt és az abból számolt 0…1 ívhosszhányadot. Visszafelé az ellenkező irányt alkalmazd. A vetületenként előkészített ívhossztábla ugyanebből adja az adott rajz talppontját. A két kép között tilos pixelkoordinátát vagy százalékos képpozíciót átmásolni.
- Maradjon az 1 szegmens = 1 lépés, a legolcsóbb teljes áthaladás és egyszeri levonás, a választható ágak együttes jelölése, a visszaút és a 200 ms/lépés. Séta alatt a kamera és a +1 működik, új út nem kerül sorba. A +1 mozgás alatt az egyenleget frissíti, az elérhetőséget érkezéskor számold újra. Csökkentett mozgásnál marad a pályaív és a pontos megállás.
- A közös panda kinézetét, arányát, árnyékát és talppontját a v137 határozza meg. A 128 × 128-as forrásból egyszer exportált, veszteségmentes, átlátszó 512 × 512-es sprite elegendő a tervezett tartományra. A rajzméret mindkét világban 24,64 × 24,64, a talppont a bal felső saroktól (12,32 · 21,56), az eredeti forrásban (64 · 112). Azonos zoomon azonos a karakter mérete. Nincs távolság szerinti zsugorodás vagy függőleges összenyomás. Az aktív képernyőn pontosan egy panda és egy hozzá tartozó árnyék lehet.

### Váltás séta közben is

1. A menü megnyitása önmagában nem állítja át a nézetet. Másik sor kiválasztásakor érvénytelenítsd a függő pointer-sorozatot és a régi kamera lendületét, állítsd meg a gombzoomot. Az aktív sétát az utoljára megjelenített logikai fázisban függeszd fel. A már lefoglalt ár változatlan. Az utolsó teljes, éles kép maradjon látható, rövid betöltésjelzés a választóban. A váltás alatt ne lehessen véletlenül költeni.
2. A célkamerához készítsd elő a látható hátteret, utakat, jelöléseket, előteret és érintési geometriát. Az első célképhez a forrás zoomját a cél határai közé szorítva, a pandát jól látható helyre igazítva indulj. Térképenként őrizd meg a legutóbbi kamerát a munkamenetben. Visszatéréskor állítsd vissza, ha a panda látható marad, egyébként az eltárolt nagyítással igazítsd rá a nézetet. A normál sétához ne adj kényszerített kamerakövetést.
3. Csak egy kész, azonos revíziójú jelenetet cserélj be egyetlen képkockahatáron a felirattal, kamerával, találati régiókkal és pandahelyzettel együtt. Az első új, konzisztens kép után folytasd az órát az eltárolt időről. A betöltés és a háttérben töltött idő nem utazási idő. Az alkalmazás szünetelése és a váltás miatti szünet egymástól független okok.
4. Elavult aszinkron válasz nem publikálhat. Gyors egymás utáni kéréskor csak az utolsó érvényes cél nyerhet. Hibánál marad az eredeti, játszható térkép, állapot és kamera, a mozgás folytatódjon. Adj rövid magyar hibaüzenetet és újrapróbálást. Kilépéskor érvényteleníts minden függő munkát, engedd el a saját erőforrásokat. Új belépéskor a mai prototípushoz hasonlóan friss próba indul.

## 4. Pontos geometria és rétegsorrend

A két forrást egyszer, szerkesztési időben dolgozd fel. Tartsd meg a 36-os hosszú útazonosítókat és a jelenlegi belső csúcsneveket. A 36-os `numbered-road-review-contract.routes` szótára adja a megfeleltetést a 37-es `01`…`17` kulcsaihoz. Minden útnál ellenőrizd az irányt, a két végpontot, az összes lépéshatárt és a darabszámot. Hiány, duplikáció vagy eltérő topológia esetén az export jelezzen konkrét hibát. A fájlok sorrendje és az állomáspár önmagában nem azonosító.

| Ellenőrzés | Várt érték |
|---|---|
| Helyszínek, utak, szegmensek, összes logikai csúcs | 12 / 17 / 170 / 165 |
| 01–10 lépésszámai | 6, 8, 9, 6, 6, 8, 13, 14, 14, 14 |
| 11–17 lépésszámai | 7, 4, 7, 8, 20, 16, 10 |
| Főút, hosszabb befejezés, legrövidebb gyalogút | 98, 100, 78 |
| 10 és 16 | `csillagvonat--obszervatorium--main` és `csillagvonat--obszervatorium--alt`, két önálló, kétirányú él |
| 12 | Holdstég ↔ Viharkertész, négy lépés. A Holdstég látványmólója nem külön bejárat vagy átkelő. |

### Klasszikus

- A kész rajztér 1219 × 1084,2. A v137 `network.json` korrigált `nodes`, `samples` és `polygon` értékei a mérvadók. A 36-os vetítése `[1, 0, -0.078, 0.78, 108.42, 0]`, a 12-es híd járófelülete és a kastély 12 javított mezője az export része. A már vetített adatokat egyszer használd. A Kilátó talppontja (379,672 · 987,48). Az átalakítás után a visszaolvasott számok egyezzenek a bázissal, a fájlstruktúra változhat.
- A `layer-road-surface` látható szegélyét, járófelületét és a szárazföldi vágógeometriát őrizd meg. Az eredeti útfelületet válaszd le a képcsempékről. A finom kopásmintát megfelelő átlátszó fedőrétegbe exportálhatod. Maradjon meg a négy közeli hídkorlát a panda előtt. A 36-os szerkesztési fájl `look36-panda-actor` csoportja a mai exporthoz hasonlóan kimarad.

### Hegyvidék

- A 37-es 70 réteget és alréteget tartalmaz. A gyökér 2000 × 4560 kimeneti mérete exportfelbontás. A logikai tér a `network-contract` szerint 640 × 1920. A kamera és a képcsempe-manifeszt tere a `viewBox` szerinti **640 × 1459,2**. A logikai pontból a látható pont `(x, 0.76*y)`. A Kilátó talppontja (323,2 · 1384,96). A szerkesztési grafika saját 0,64-es transzformációja a látható rajz része. A gyökér méretarányát, ezt a transzformációt és a logikai vetítést tilos egymásra halmozni.
- A `network-contract` útvégei, `stationLayout.*.pawnStop`, a `road-01`…`road-17` görbék és a `step-01-01` típusú szegmensek határozzák meg a logikai helyeket. A 37-es `layer-step-cells` **nyitott Bézier-útvonalakat** tartalmaz. A 36-os négycsúcsú poligonolvasója ide nem illik. A névleges ívhossz lépésenként 32 logikai egység. A végpontokat a megadott határokon tartsd. Vetítés után ne oszd újra az egész utat egyenlő képi hosszokra.
- Mintavételezd a görbéket a maximális zoomon is ellenőrzött hibával, tartsd meg a közös végpontokat. A `projected-01`…`projected-17` már vetített ellenőrző középvonal. A szomszédos szakaszokhoz készíts közös határú íves sávokat a tényleges járószélességgel. A kijelölés, hit és panda ugyanabból a végleges vetületből dolgozzon. Ellenőrizd a `painted-road-01`…`painted-road-17` tényleges, enyhén szabálytalan széleit, az állomásbejáratokat és a hídpályákat. A rejtett mérővonalak, lépésjelek, szerkesztői számok és ajándékjelek maradjanak rejtve a normál képen.
- Hagyd ki a statikus exportból a teljes `#actor` csoportot, a benne lévő `#panda` elemmel és mindkét árnyékkal együtt. A Kilátó lámpája, korlátja, távcsöve és könyvei maradnak. Maradjon meg a sziklából kiugró Vámpírkastély a kétkarú lépcsővel, a Fordított Obszervatórium függő éggömbje, a 12-es fahíd és a 15-ös kőviadukt. A díszlépcső nem hoz létre plusz lépéseket. A `timber-crossing` és `viaduct` közeli korlátait különítsd el a járófelülettől. A közeli korlát takarhatja a panda lábát, a távoli kerüljön mögé.

### Mindkét változat közös rajzolási rendje

1. Előre összerakott, statikus alsó látvány a járóút alatt.
2. Vektoros, látható alapút, eredeti formával, színekkel és szélekkel. A változatlan kavicsok, lámpák, sziklapárkányok, hídanyagok és épületdíszek az eredeti takarási rendben, szükség szerint ritka, átlátszó fedőcsempékben. Azonos oldalon lévő statikus elemeket egyesítsd. Az út egyszer jelenjen meg, ne legyen alatta beégetett másolat, és ne vágjon át az épületeken.
3. Az elérhető szakaszokon a meglévő törtfehér–levendula vektoros jelölés, kontrasztos kontúr és lépéshatár, a hídon is a járófelülethez illesztve.
4. Egyetlen mozgó panda, majd a ténylegesen takaró közeli részletek, végül a kamera transzformációján kívüli kezelőpanel és menü.

Tartsd meg a képenként eltérő rétegsorrendet a közös rajzolási rend egyes részein belül. A 70 szerkesztői réteg önállóan szerkeszthető marad a forrásban. Futáskor csak a dinamikus határokhoz és takaráshoz szükséges síkokat tartsd külön. A pályaadatot, a képcsempéket és az előteret ugyanaz a kamera mozgassa. A vektoros út legyen előkészített, térben szűrt geometria, a képernyőn kívüli szakaszokat hagyd ki a festésből.

## 5. Hibrid megjelenítés és élesség

### Miért szükséges a refaktor

A tulajdonos v137-es, 120 Hz-es telefonos profiljában a sétának jelölt ablakban a raster p50/p95 200,33 / 525,35 ms (69 minta), húzásnál 224,43 / 410,75 ms (36 minta). Mind a 105 minta túllépte a 8,33 ms-os keretet. A meleg ablakokban 0 volt az új vektor-előkészítés, oldalépítés és elérhetőségszámítás. A `static_paint / actor_paint` arány 94/47 és 32/16. Az első számláló két külön festőt összegez, a második kameraváltozásra is nő. A művelet nevét kézzel választották. Ebből önmagában nem bizonyítható, hogy álló kameránál a panda indította az újrafestést. Azonosítható kamera- és mozgáseseményekkel különítsd el.

A mai `WalkMapPainter` kameraváltozáskor az egész háttér vagy előtér rajzparancsait adja át. A v136 egyetlen szintje térképegységenként 2 képpontot adott, ami maximális nagyításon kevés. A következő változatban a statikus rajzok képeit a csomag készítésekor állítsd elő, a kamera képernyőnyi területet kezeljen. Egy újabb `RepaintBoundary`, a `willChange` átállítása vagy a rajzrészletek elhagyása nem teljesíti a feladatot. A napló korábbi hiányzó rajzos „gyorsulása” érvénytelen kontroll.

### Export

- Terjeszd ki a reprodukálható exportot két forrásadapterrel és közös csempeíróval. Dokumentáld a futtatást és a renderelő verzióját. Minden részletszint közvetlenül a réteges eredetiből vagy annak jó minőségű nagyobb mintájából készüljön. A 2×-es képek felnagyítása, képernyőmentésből vagy előnézetből gyártott háttér tilos. Tömörítéshez veszteségmentes WebP vagy PNG, az áttetsző széleken is helyes színnel és alfával.
- Kiindulásként **1, 2, 4, 8, 16 fizikai képpont / vetített térképegység**. A szükséges sűrűség a tényleges kamera skálájának és az aktuális `devicePixelRatio` értéknek a szorzata. A mai maximális 4× kameránál 3-as kijelzősűrűséggel 12 szükséges, ezért a 16-os szintről kicsinyítesz. A 16-os plafon 4× zoomig és legfeljebb 4-es pixelsűrűségig ad natív mintafedezetet. Ennél nagyobb támogatott szorzathoz bővítsd az exportot. A zoom csökkentése és a készülék pixelsűrűségének mesterséges levágása kizárt.
- Ellenőrző méretek a 16-os szinten, felfelé kerekített fedéssel, külső ráhagyás nélkül. Klasszikus **19 504 × 17 348**, Hegyvidék **10 240 × 23 348**. Ezek virtuális kiterjedések. Dolgozz sávokban vagy blokkokban, helyes teljes világkoordinátákkal, hogy a gradiensek, árnyékok, vágások és élek a határ túloldalán folytonosak legyenek. A tört utolsó sor miatt tilos az egész képre visszaskálázni a kerekített méretet.
- Kiinduló csempemag 512 × 512 px, oldalanként a szűrőhöz elegendő, legalább 2 valódi szomszédos pixelnyi ráhagyással. A rajzhoz a ráhagyásból is mintavételezz, az átfedés csak a forrásban legyen. Kizáró, közös határú célterületeket használj. Ne kerekíts képernyőpozíciót rétegenként vagy csempénként külön. Azonos kezelést kapjon a tört zoom és az áttetsző előtér. Üres fedőcsempe ne foglaljon helyet.
- Egy verziózott katalógus írja le a közös gráfot, a közös pandát, a két térkép nevét és előnézetét, rajzterét, vetített geometriafájlját, a rétegek szintjeit és csempéit. Legyen rögzítve a mag, a forráskivágás, a célterület, a pixelméret és az ellenőrző összeg. Egyértelműen jelezd a szándékosan üres területet és külön a hiányzó adatot. Ellenőrizd az összes réteget a tényleges Flutter asset-bundle-ben. A szerkesztési fájlok és kontrollképek maradjanak ki az alkalmazáscsomagból.

### Futásidő

- Maradjon egyetlen kameratulajdonos az `InteractiveViewer` és a `TransformationController` körül. A nézetbe illesztéstől 4×-ig működjön a fókuszpont körüli csippentés, a húzás és a két gomb, séta közben is. Forgatás, méret- vagy pixelsűrűség-változás után frissítsd a látható területet, a kamera határait és a részletszintet. A Kilátó az első nézetben maradjon a panel alatt jól megtalálható. Ne lehessen a térképet teljesen kitolni.
- A legkisebb elegendő felbontást válaszd. A következő finomabb szint előkészítését kezdd el a küszöb előtt, lefelé váltáskor legyen hiszterézis. Először a képernyőn szükséges elemeket, utána a mozgásirány és a nagyítás fókuszpontja szerinti kis peremet készítsd elő. Azonos függő kéréseket vonj össze. A régi sor ne éheztesse ki az új nézetet. Készleten belüli mozgáshoz elég a transzformáció és a látható részek összerakása.
- A szintváltásnál tartsd meg a már éles képet a helyes új fedésig. A cél a folyamatos élesség mozgás alatt is. Hirtelen, még be nem töltött területre érve a másodlagos fedés megakadályozhatja a lyukat, de minden szükségesnél kisebb sűrűségű látható képkockát rögzíts minőségi eltérésként. Ne halaszd az élesítést a gesztus végére. Ne rejtsd a késést a kamera visszatartásával, erős életlenítéssel, áttűnéssel vagy alacsonyabb képfrissítéssel.
- Használd fel a `lib/core/raster_asset_cache.dart`, `raster_image.dart` és `async/serial_preparation.dart` meglévő mechanizmusait. A v136-ból hasznosítsd újra az átfedő képrészletek kezelését. A mai 24 MiB-os korlát és az összes kért elem egyidejű memóriában tartása több szinten külön méretezést igényel. A cache kulcsában legyen forrásrevízió, térkép, réteg, sűrűség, sor és oszlop. A közös panda kivétel. Méretezz a ténylegesen dekódolt bájtok, a képernyő, a részletszintváltás és a rövid ideig együtt szükséges rétegek alapján. Egyetlen korlátos keret és szabályozott dekódolási sor legyen. Az előtöltés eldobható, a kirajzolás alatt álló kép védett. Memórianyomáskor először a nem látható adatokat engedd el. Mérd a csúcsot és az ismételt váltás utáni állapotot.
- A térképváltás és a kamerafrissítés külön sorszámot kapjon. Régi térkép későn elkészült képe nem értesítheti az újat. Azonos jelenetben a továbbra is szükséges, már futó dekódolást hasznosítsd. A kész képeket képkockánként összevonva publikáld. A korábbi kép erőforrásait az utolsó felhasználó után pontosan egyszer szabadítsd fel, versenyhelyzet, hiba és megszakítás után is.
- Az előkészítést az assetadapter és a vezérlő végezze. A festő kész adatot kap. A normál képkockában nincs SVG-feldolgozás, teljes pályarajz, fájlolvasás, szinkron dekód, útkeresés, poligonépítés vagy 170 külön widget. A statikus látvány, a vektorút, a változó elérhetőség, a panda, az előtér és a kezelőpanel külön frissül. A panda tickje csak a saját pozícióját frissíti. Nyugalomban nem fut folyamatos ticker.
- A találati vizsgálathoz a rajzolás kamerájának inverzét és ugyanazt az aktuális vetületet használd. Tartsd meg a `WalkTapSequence` többujjas és platformküszöb szerinti védelmét. Pontos, inaktív mezőn át ne lehessen a szomszédos aktívra koppintani. Víz, kép, menü és tiltott mező nem vonhat le lépést.

## 6. Mérés és elfogadás

Bővítsd a meglévő sebességmérőt, a másolható jelentést és a közös `FrameTiming` feldolgozást. A „teljesen vektoros” feliratot cseréld a tényleges hibrid módra. A mérés tartalmazza a build SHA-t, a térképkulcsot, a képernyőméretet, a Hz-et, a pixelsűrűséget, a zoomot, a kívánt és használt szintet. Külön legyen az első megnyitás → első használható, teljesen fedett kép, a menüválasztás → kész új kép, a hideg területre lépés és a meleg műveletek ideje.

Mindkét rajzon külön mérhető legyen az álló kamerás séta, húzás, csippentés és húzás+séta. A panel animációját zárd ki. Az eseményszámláló igazolja a tényleges műveletet, a kevert ablakot jelöld. Legyen külön kamera-, mozgás-, alap-, út-, előtér-, panda-, oldalépítés- és elérhetőségszámláló. Azonosítható legyen a dekódolás, cache-hiány, sorhossz, elavult kérés, aktív és csúcsbájt, hiányos vagy alulmintavételezett képkocka és a leghosszabb ilyen sorozat. Kerüld a képkockánkénti naplóírást és szövegformázást.

| Helyzet | Elfogadási feltétel |
|---|---|
| Bemelegített séta, fix kamera, az indulás és érkezés között | A panda halad. Nulla új statikus festés, geometriaépítés, SVG-parse, dekód, útkeresés, elérhetőségszámítás és oldalépítés. |
| Bemelegített kameramozgás a már előkészített tartományban | Nulla új statikus tartalomépítés, SVG-parse, dekód és cache-hiány. A meglévő elemek mozgatása és festése engedett. |
| Hideg terület, gyors irányváltás, szintátmenet | Nincs üres vagy idegen csempe, villódzás, kettős él vagy varrat. Cél a nulla alulmintavételezett látható képkocka. A tényleges eltérést időtartammal együtt közöld. |
| Fizikai telefon, profile mód | UI és raster külön, mintaszám, p50, p95, keret feletti arány, leghosszabb sorozat, elveszett minták. Cél mindkét p95-re 60 Hz-en 16,67 ms alatt, 120 Hz-en 8,33 ms alatt. A szoftveres teszt és a festésszámláló önmagában nem igazolja ezt. |

### Végrehajtási és átvételi jegyzék

Források a fenti tulajdonosi kérés és rögzített rajzok, továbbá `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md` 2., 14. és 21. fejezet, `docs/HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO.md` 2., 9. és 25. fejezet. Az általános stílushoz `docs/references/source-of-truth/designnkovetelmenyek.png` és `docs/references/source-of-truth/haladas_naptar_stat.png`, a tényleges HUD-hoz a v137 és a fenti képernyőterv irányadó. A státuszok az implementáció indulására vonatkoznak.

| ID | Forrás és érintett terület | Bizonyítandó működés és ellenőrzés | Induló állapot |
|---|---|---|---|
| H01 | 1., 4. · exporter, adatok | Mindkét forrásazonosság, teljes oda-vissza megfeleltetés, 165 csúcs, 170 szegmens, gráf és 36-os vetületi regresszió. Hibás, felcserélt, hiányzó út vagy szegmens elutasítása. | NOT DONE |
| H02 | 3. · domain | 0/1/5/6 pont a 01-es út elején, Kertmozi elágazás, visszaút, összes irány ára, holtverseny és 10/16 külön út. Az összes megállóhelyről mindkét rajz ugyanazt engedi. | NOT DONE |
| H03 | 2. · WalkPage, menü | Valódi nyitott és zárt állapot mindkét névvel. Vissza, mellékoppintás, fókusz, kijelölés, képernyőolvasó, keskeny 320 × 640 / 150% és 412 × 892 normál nézet túlcsordulás nélkül. Régi belépés változatlan. | NOT DONE |
| H04 | 3. · WalkController, óra | Adj 6 pontot, menj az 5. határig, válts oda-vissza. Marad 1 pont, a következő lépés Kertmozi. Ismételd váltással a 12-es hídon fél lépésnél és a 16-os úton visszafelé. Pontos cél, egyszeri ár, nincs ugrás. | NOT DONE |
| H05 | 3., 5. · életciklus | Gyors A→B→A, azonos választás, dekódhiba, újrapróbálás, háttérbe kerülés váltás közben, kilépés folyamatban lévő betöltéskor. Késői válasz, dupla levonás, szellempanda és növekvő memória kizárása. | NOT DONE |
| H06 | 4. · kamera, hit, rétegek | Nagyított és eltolt tap, húzás aktív mezőről, pinch utáni ujjfelengedés, +1 séta közben. Appképek a Kilátó elhagyása előtt és után, híd12, viadukt15, kastélylépcső és obszervatórium. Mindig egy panda legyen az útvonalon. | NOT DONE |
| H07 | 5. · export, cache, bundle | Determinisztikus export és hash, csatlakozó szélek és alfa, minden szükséges asset offline elérhető. Méret szintenként és térképenként, APK-méretnövekmény, maximális memória, korlát és felszabadítás tesztelve. | NOT DONE |
| H08 | 4–5. · képminőség | Azonos kamerával hasonlítsd az appot a közvetlenül rajzolt helyes forráshoz. Áttekintő, tört zoom, szintváltás alatt és két oldalán, 4× közeli, 3-as és 4-es pixelsűrűség. Út, erdő, ablakok, gyűrűk és csempeélek ellenőrzése mozgás közben is. | NOT DONE |
| H09 | 5–6. · diagnosztika | Mindkét térképre külön működő hideg és meleg kontrollok, hiteles műveletazonosítás, hibás és nulla mintás mérés jelzése, v137 összevetés. | NOT DONE |
| H10 | 1–6. · határok és átadás | Célzott regressziók, architecture suite, analyze, forrásjegyzék, napló, képek, ellenőrzött jelölt. A fizikai átvétel eredménye külön sorban. | NOT DONE |

## 7. Sorrend és átadás

1. Először védd teszttel a közös logikai állapotot és a két vetületet. A legkockázatosabb részeket a 12-es híd, a 37-es ívek és a nagyított állomásrészletek valódi adataival ellenőrizd. Ezután fejezd be a teljes exportot és mindkét bejárható pályát ugyanabban a változtatásban. Egy részleges demó nem kész eredmény.
2. A `test/architecture/walkable_path_boundary_test.dart` vektoros üzemet kizárólagossá tevő ellenőrzése és a csak három SVG-t váró erőforrástesztek a régi megállapodást védik. Cseréld őket célzott hibrid szerződéstesztekre. Tartsd meg a réteghatárokat, a domain Flutter-mentességét, az izolált munkamenetet, az adatbázis- és hálózatmentességet, az összes viselkedési regressziót. A teszt tiltsa a monolitikus futásidejű háttérrajzot, a háttérbe égetett járófelületet, kijelölést vagy pandát, illetve az erőforrás-munkát a festőben. A régi módra vonatkozó tesztek egyszerű törlése vagy kihagyása nem elfogadható.
3. Végezz célzott helyi ellenőrzést és egy konszolidált végellenőrzést a projekt kiadási rendjében. A naplóban rögzítsd a v137 fenti telefonos eredményét, a mechanizmusváltást, az új jelöltet és a tényleges adatokat. Ha a terhelés megmarad, előbb különítsd el a látható rétegek rajzolását, a dekódolást, a feltöltést és a menüfrissítést. Azonos bizonyítékkal ne indíts újabb foltozási vagy buildkört.
4. Commitold és pushold az implementációt a feature ágra. A meglévő jóváhagyott HUMAN kiadási folyamatban egyetlen, mindkét pályát tartalmazó, aláírt, rátelepíthető profile teszt-APK legyen a telefonos jelölt. Ellenőrizd az engedélyezett kiadási refet, a pontos SHA-t, a szükséges draftot, a csomagazonosságot, az aláírót és az előzőnél magasabb verziókódot. A kötelező kapukat tartsd meg. Azonos forrásra ne indíts vakon ismételt futást.
5. Magyarul add át a commitot, a teszteredményeket, a két térkép tényleges appképeit, a mérési útvonalat, a csomagméretet, a workflow-linket, az ellenőrzött APK közvetlen letöltését és SHA-256 értékét. Valódi akadálynál nevezd meg a pontos okot és a még hiányzó részt. A tulajdonos telefonos próbáját jelöld függőben, amíg nincs onnan mért eredmény. A build sikere önmagában nem bizonyít akadásmentes működést.
