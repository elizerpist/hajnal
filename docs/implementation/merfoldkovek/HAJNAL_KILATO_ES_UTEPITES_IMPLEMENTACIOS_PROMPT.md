# Hajnal · Kilátó, panda és választható útvégek

Terra, a `build/starter` aktuális fején fejleszd tovább a működő Mérföldkövek víztáblát. A játékos a kilátón ülő pandától indít egy ösvényt. Egy T-elágazásnál látnia kell mindkét folytatást, szabadon át kell tudnia váltani közöttük, és pontosan azt a lapkát kell letennie, amelyet az előnézetben lát. A végleges lerakás gombja **„Lerakom a lapkát”**.

## 1. Kiindulás és képi források

A terv alapjául szolgáló Flutter-verzió az `1a1537e36a8e` commit. Az akkori `WaterPage` érintésből a `WaterController.tap → place` láncot hívja. A mezők képernyőolvasós művelete közvetlenül a `place` hívásra van kötve. Mindkét bemenetet vezesd át ugyanarra a célválasztásra. A `+1 lapka` fejlesztői gomb a kiválasztott típusból ad. A v0-ban ez és az offline mentés már működik.

- A játékos lépéseit és a teljes képernyő geometriáját kövesd a két telefonos referencián. A két képernyő ugyanazt a mentett táblát mutatja az ágválasztás előtt és az alsó ág kijelölése után. [Játékszabály](kilato/utepites-mechanika.md) · [Ágválasztás](kilato/Hajnal-agvalasztas.png) · [Kanyar az alsó ágon, jóváhagyás előtt](kilato/Hajnal-ut-elonezete.png)
- A rajzok beillesztéséhez nyisd meg a nagyítást és mindkét szerkeszthető SVG-t. [Kilátó, panda, kezdőállás](kilato/Hajnal-kilato-es-panda.png) · [lookout_start.svg](../../../assets/artwork/milestones/sea/lookout_start.svg) · [panda.svg](../../../assets/artwork/milestones/sea/panda.svg)
- Az általános keretet az `AGENTS.md`, a Flutter-specifikáció 2., 4–5. és 14. szakasza, a korábbi részletes specifikáció 2., 6., 9. és 25. szakasza és a repó képi forrásai adják. A korábbi HTML `progress-milestones` galériája és a v0 szabad lerakása történeti előzmény. A főmenü kompakt belépője, a visszanavigálás, a tiszta napok dobozának húzása és a reflexió elérése már működik. Ennek a fejlesztésnek az egyetlen játszható tere a tengeri pálya. A szigetek kiosztása, a képi és naptári jutalmak, a lépésmunka, a lerakott utak szerkesztése, a dátumzár és a panda mozgása későbbi feladat. [Flutter-specifikáció](../../HAJNAL_FLUTTER_SPECIFIKACIO.md) · [A v0 átvételi jegyzéke](VIZTABLA_V0_ACCEPTANCE.md)

## 2. Kezdőlapka és szereplő

A meglévő 7 × 7-es víztábla koordinátája `(oszlop, sor)`, nullától kezdve, jobbra és lefelé növekszik. A kilátó helye `(1,3)`, vagyis a felületen a 4. sor 2. oszlopa. Egyetlen kijárata keletre nyílik. Az első lehetséges cél `(2,3)`. A kezdőlapkát a pálya adja. A friss telepítés nulla lerakott útlapkával és három nulla készletszámmal indul. A kilátó foglalja a mezőjét, és mindig ugyanabban a tájolásban áll.

| Réteg | Kirajzolás |
|---|---|
| Kilátó | A `lookout_start.svg` teljes 128 × 128-as lapka, saját homokkal. Egyszer rajzold ki közvetlenül a víz fölé. A 24 egység széles keleti ösvény középvonala a `(128,64)` pontban éri el a szélét. |
| Panda | A `panda.svg` önálló, átlátszó szereplő. Saját 128 × 128-as vásznán a talppont `(64,112)`. A kilátó koordinátáiban mérete 72 × 72, a talppont a terasz `(53,59)` pontjára essen. Ennek megfelelő bal felső sarok `(17,−4)`. A teljes elrendezést a valós mezőmérettel arányosan skálázd. |
| Út | A meglévő `WaterTileView` fix homokalapját és negyedfordulatokkal forgó útrétegét használd a táblán, a készletben és az előnézetben is. A panda külön rajzolható szereplő, elhelyezése most kizárólag a kilátóhoz tartozik. |

A kilátó felirata a mintán látható kis címke. A felirat és a panda engedje át az érintést az alattuk lévő célmezőnek. A képek arányait a csomagolt SVG-ből vedd. A `pubspec.yaml` már felveszi az egész `assets/artwork/milestones/sea/` könyvtárat, a projektben a `flutter_svg` is rendelkezésre áll.

## 3. Melyik ágra lehet építeni?

Legyen egy közös, tiszta Dart-szabály a `lib/features/milestones/domain/` alatt. Ugyanaz adja az előnézet célpontjait, a lehetséges tájolásokat és az adattári jóváhagyás eredményét. A kilátó a bejárás gyökere. A kezdőlapka statikus pályaadat, a felület és az adattár ugyaninnen vegye.

| Alaphelyzet | Nyitott oldalak | Maszk, ha É=1, K=2, D=4, Ny=8 |
|---|---|---:|
| Kilátó | K | 2 |
| Egyenes | Ny és K | 10 |
| Kanyar | Ny és É | 9 |
| Elágazás | Ny, K és D | 14 |

1. A négy negyedfordulat a kirajzolással megegyezően jobbra léptet, É → K → D → Ny → É. Azonos nyíláskészlet egy lehetséges tájolásnak számít. Alaphelyzetből indulva a legkisebb illeszkedő negyedfordulat az első. A régen mentett, vizuálisan egyenértékű tájolás eredeti értékét meg lehet tartani.
2. Indulj a kilátóból. Két oldalirányban szomszédos foglalt mező között akkor járható az út, ha mindkettő egymás felé nyílik. Járd be a teljes elérhető hálózatot, a már látott mezők nyilvántartásával. Minden kifelé nyíló végnél nézd meg a szomszédos üres, táblán belüli mezőt. Azonos koordinátára egy céljel kerül. A szélre kifutó út ott véget ér.
3. Próbáld ki az adott típus különböző tájolásait. Legalább egy nyílása csatlakozzon az elért hálózathoz. **Minden foglalt oldalszomszédnál** egyezzen az érintkező két él állapota. Nyitott érjen nyitotthoz, zárt zárthoz. Átlós érintkezés nem hoz létre utat. Egyetlen lerakás egyszerre két vagy három ághoz is kapcsolódhat. Eredményként mezőnként az összes illeszkedő tájolás álljon rendelkezésre.
4. A lerakás után az egész hálózatból számold újra a célokat. A korábban kihagyott T-ág továbbra is használható. Ha egy konkrét előnézet megerősítése az utolsó lehetséges építést is lezárná, még a gombnyomás **előtt** jelenjen meg az „Ezzel lezárod az utolsó útvéget.” jelzés. Ehhez próbáld ki a tábla előnézettel kiegészített állapotát mindhárom formával, készletkorlát nélkül. A játékos ettől még jóváhagyhat, vagy másképp folytathatja.

## 4. Mi történik egy koppintásra?

Felül visszanyíl és „Mérföldkövek” cím, rögtön alatta a négyzetes, lekerekített víztábla láthatatlan cellákkal. Utána rövid súgósor, majd „Készlet”, összesített darabszám és jobbra egy kompakt **„+1 lapka”**. Alatta három típuskártya saját darabszámmal. Legalul balra **„Forgatás”**, jobbra a szélesebb **„Lerakom a lapkát”**. A meglévő témát, vízhátteret és görgethető elrendezést használd. A platform státusz- és navigációs sávja a rendszeré.

| Helyzet vagy művelet | Célmező, gombok és készlet |
|---|---|
| Friss kezdés | Az Egyenes típus kijelölt. A kilátó és a panda már látszik. A „Kérj egy lapkát a kezdéshez.” sor megmondja a következő lépést. A forgatás és a lerakás inaktív. |
| Típusválasztás és „+1 lapka” | A nulla darabos típus is kiválasztható. A gomb mindig az aktuális típusból ad egyet. A beszerzéstől az összesítő és a típuskártya frissül. Az első kapott lapkánál az egyetlen alkalmas hely automatikusan előnézetet kap. Több alkalmas hely esetén kis lila „+” mutatja mindegyiket, és a játékos választ. |
| Cél kiválasztása | A teljes cella érinthető. Egy „+” megérintésére az adott mezőben megjelenik az áttetsző, helyes tájolású útlapka és a **lila szaggatott, lekerekített keret**. Az összes többi használható „+” a táblán marad. Másik „+” megérintése áthelyezi az előnézetet. Ismételt koppintás ugyanarra a cellára nem véglegesít. |
| Forgatás vagy típusváltás | A „Forgatás” az adott cél legalább két különböző illeszkedő tájolása esetén aktív, azokat járja körbe. A típuskártya és az előnézet egyezzen. Típusváltáskor a korábbi cél megtartható, ha az új típus készlete pozitív és illeszkedik. Egyébként töröld a jelölést, és mutasd az új típus elérhető végeit. Nulla készlethez nem tartozik aktív előnézet. |
| Jóváhagyás | Csak pozitív készlet és érvényes előnézet esetén aktív. Egy gombnyomás rögzíti a látott típust, cellát és tájolást, és abból a típusból egy darabot fogyaszt. Sikeres mentéskor töröld az előnézetet. A következő lerakáshoz új célválasztás kell, akkor is, ha egyetlen „+” maradt. |
| Egyéb érintés, kilépés, újranyitás | A kilátó, foglalt mező, távoli víz, tábla szélén levágott sarok vagy görgetés nem változtat a készleten vagy a táblán. A függő előnézet kilépéskor elengedhető. Újranyitáskor a ténylegesen lerakott utak és készletek töltődnek vissza. |

A szöveg igazodjon a tényálláshoz. Több célnál „Válaszd ki, melyik ágon folytatod.”, forgatható előnézetnél „Forgathatod, vagy lerakhatod a lapkát.” szerepel a referencián. Különböztesd meg az elfogyott készletet, a kiválasztott alakhoz hiányzó helyet és a teljesen lezárt táblát. Képernyőolvasóval is ugyanazt az ágat lehessen kiválasztani, forgatni és a külön gombbal jóváhagyni. A szemantikus címke különböztesse meg a kilátót, a foglalt mezőt, a választható útvéget és az előnézetet, egytől számozott sorral és oszloppal. Egy mezőhöz egy hozzáférhető cél tartozzon.

## 5. Mentés és rátelepítés a szabad építésű v0-ra

A `WaterController` kezelje a kiválasztást, a pillanatnyi lerakási szándékot és annak folyamatban lévő mentését. A `WaterBoardStore` határán és a `WaterBoardRepository` meglévő Drift-tranzakciójában ugyanaz a szabály érvényesüljön. A véglegesítéskor olvasd be a tényleges készletet és foglaltságot, ellenőrizd újra az adott koordinátát és tájolást, majd együtt mentsd a lapkát és a készletcsökkentést. Részleges hiba mindkettőt görgesse vissza. Ugyanazt az előnézetet dupla koppintásból vagy két egyidejű hívásból csak egyszer fogadd el. Elavult cél esetén töltsd vissza az állapotot és a tényleges útvégeket. A hiba után legyen ismét használható a felület. Az előnézet, a kis „+” jelek, a kilátó és a panda megjelenítése származtatott állapot.

**A jelenlegi v13-as séma elegendő.** A `water_tiles` tárolja az oszlopot, sort, típust és negyedfordulatot, a `water_inventory` a három készletszámot. Ebből az adatok olvasásakor eldönthető, megfelel-e egy korábbi tábla az új szabályoknak.

- Üres vagy már illeszkedő v0-tábla esetén őrizd meg az összes elhelyezést, eredeti tájolást és készletszámot. Az illeszkedéshez a kilátó helye legyen szabad, az összes régi lapka legyen a táblán belül, a foglalt szomszédok érintkező élei egyezzenek, és a kilátóból mindegyik elérhető legyen.
- Ha például régi próbalapka ül a kilátó helyén vagy egy különálló sarokban, az első érintett megnyitáskor mutasd a **meglévő elrendezést**, majd egy rövid döntést. „A korábbi próbatábládon N útlapka van. Mind visszakerülhet a készletedbe, hogy a kilátóból építkezhess. Ekkor a régi elrendezés megszűnik.” Az `N` helyén a darabszám áll. A két gomb felirata **„Később”** és **„Visszaveszem a lapkákat”**. A „Később”, a Vissza és a panel bezárása őrizze meg a régi táblát és készletet, és vezessen vissza a főmenübe. A Mérföldkövek legközelebbi megnyitásakor újra lehet dönteni.
- Kizárólag a játékos kifejezett jóváhagyására, egy tranzakcióban olvasd vissza a régi elrendezést, típusonként add a lerakott darabokat a meglévő készlethez, majd ürítsd a régi lapkapozíciókat. Ha a megmutatott elrendezés időközben változott, frissítsd a döntést. Az új aktív tábla így a kilátóból indul. A már átváltott, üres vagy kompatibilis tábla ismételt jóváhagyása nem írhat jóvá újabb darabot. Ezt a döntést kizárólag össze nem illő régi mentésnél jelenítsd meg. A régebbi Drift-migrációk és a napló tulajdonosi szabályai önálló folyamatok.

## 6. Átvétel és átadás

Mielőtt implementálsz, vedd fel az alábbi tételeket a v1 átvételi jegyzékébe az érintett forrással, saját bizonyítékkal és valós státusszal. A v0 ellenőrzései az akkori verzió történetéhez tartoznak.

| ID | Hol és mit kell igazolni? | Induló státusz |
|---|---|---|
| UT-01 | Widget és valódi képernyőkép. Kezdéskor egy kilátó, rajta pontosan egy panda, szabad keleti kijárat, három nulla készlet. A szereplő és a homok illeszkedik a nagyított forráshoz. | NOT DONE |
| UT-02 | Tiszta Dart. Az összes alak és negyedfordulat élkészlete, régebbi T-ág, több bejövő oldal, hurok, közös céljel, ütköző szomszéd, sarok, él, foglalt és pályán kívüli mező. Az utolsó vég figyelmeztetése mindhárom alakot megvizsgálja akkor is, ha éppen csak egyből van készlet. | NOT DONE |
| UT-03 | Widget és két referenciával párosított képernyőkép. Kilátó `(1,3)`, egyenes `(2,3)`, T `(3,3)` nyugati bekötéssel. Választható a keleti `(4,3)` és a déli `(3,4)`. Készleten egy egyenes és két kanyar. Válaszd a déli ágat, forgasd a kanyart É+K állásba. A másik „+” és a `Kanyar ×2` megmarad. Egy megerősítés után `Kanyar ×1`. | NOT DONE |
| UT-04 | Korábban kihagyott ág és záródás. Térj vissza a keleti `(4,3)` célra egy Ny+D kanyarral. Kérj még egy kanyart. A két útvég egyetlen `(4,4)` jelet ad. Ott csak a Ny+É kanyar illeszkedik, a forgatás inaktív. A lezárási jelzés jóváhagyás előtt látható. | NOT DONE |
| UT-05 | Adattár és vezérlő. Előnézetváltás, forgatás, megszakítás és érvénytelen kérés nulla költés. Dupla jóváhagyás, két mező versenye az utolsó darabért, mesterséges írási hiba és újranyitás után helyes készlet és helyes tábla. | NOT DONE |
| UT-06 | v13 fájlon három állapot. Üres és kompatibilis mentés automatikusan folytatható. Össze nem illő mentésen halasztás után az adatok megegyeznek. Jóváhagyás után minden típus darabszáma megmarad a készlet és a letett elemek együttesét tekintve. Ismétlés és megszakadt tranzakció sem dupláz. Egy meglévő napi reflexió tartalma mindegyik esetben megmarad. | NOT DONE |
| UT-07 | Fizikai és szemantikus cellaérintés egyaránt csak kiválaszt. Keskeny kijelzőn, nagyobb betűvel is elérhető az alsó gombsor. A dashboard belépője, húzása és a reflexió megnyitása működik. Képi bizonyíték az ágválasztásról és az előnézetről. | NOT DONE |
| UT-08 | Aláírt Android-rátelepítés és ismételt indítás. A natív próba valós UI-ból választ és külön véglegesít, olvassa vissza a várt koordinátát, típust, tájolást és készletet. Átadáskor az ellenőrzött commit nyilvános HUMAN APK-ja közvetlenül letölthető. | NOT DONE |

**Még az első kiadási push előtt** igazítsd az új szabályhoz a `test/milestones/` érintett Dart-, Drift-, widget- és képernyőképpróbáit, és tartsd meg a `test/architecture/milestones_boundary_test.dart` réteghatárait. Az Android `StarterSmokeTest.kt` fájlban a `verifyUpgradeAndCorrect` ma a „7. sor, 7. oszlop, üres” mezőre koppintva már mentést vár, a `verifyCorrectedRelaunch` pedig ugyanott ellenőrzi a foglaltságot. Mindkettőt írd át a kilátó melletti tényleges, jóváhagyott lerakásra, és bizonyítsd azt is, hogy az előnézet alatt még nincs új adatbázissor. Őrizd meg a meglévő rátelepítési és adatmegőrzési ellenőrzéseket. Használd a repó `scripts/ci_verify.sh` ellenőrzését és az aláírt Android-próbát a szokásos futtatási helyén.

A kész implementációt egységben commitold és pushold a `build/starter` ágra. Kövesd a hozzá tartozó HUMAN-futást a publikálásig. A `human-apk` mérési és képi bizonyítékát ténylegesen nézd meg, és a repóban meghatározott módon add át az ehhez a jelölthöz tartozó `visual-review.json` fájlt a `publish-reviewed` lépésnek. A végén add meg a commitot, a futást, a ténylegesen ellenőrzött állapotokat és a pontos commitot tartalmazó, rátelepíthető APK közvetlen, kipróbált letöltési linkjét.
