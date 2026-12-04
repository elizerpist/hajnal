# Hajnal · Kertmozi V3 · Implementációs prompt

Valósítsd meg a működő Mérföldkövek képernyőn a választható szigetméretet, az átjárható kertmozit, a térképen megnyitható képet és a kapcsolható RTS-kamerát. A játék Dart/Flutter-alapú, offline. A csomag kész terveket és rajzi forrást tartalmaz. Az alkalmazáskód, az eszközpróbák és az APK a most induló fejlesztés feladatai.

## 1. Mit kap a játékos?

| Művelet vagy állapot | Amit a képernyőn lát és tehet |
|---|---|
| A lerakás előtt | A lent lévő **Méret · 1×1** gomb minden érintéssel 1×1 és 2×2 között vált. A mellette lévő **Kertmozi lerakása** osztja ki a kiválasztott méretet. Az első alapérték 1×1. |
| A kertmozi megjelent | A sziget egyetlen helyszín, a nagy változat négy mezőt foglal. A méretgomb az aktív méretet mutatja, a következő méretválasztásra a meglévő pályareset után van lehetőség. A **Kertmozi mutatása** a teljes szigetre igazítja az ablakot. |
| Az út még épül | A mozivásznon lerakástól látszik a **valódi Rambópanda-fotó** szürkeárnyalatos arckivágata. A sziget, a lámpák és a nézőtér színesek. A térképi kép ekkor zárolt. Koppintás, billentyűzet, képernyőolvasó vagy a lapka előnézetének forgatása sem nyithatja meg. A sziget saját útvégei még inaktívak. |
| A játékos jóváhagyja az utolsó összekötő lapkát | Sikeres mentés után **ugyanaz a kivágat ugyanazon a vásznon színesre vált**. A kamera a táblán marad. A játékos a képre koppintva nyitja meg a meglévő, teljes kijelzős, álló Rambópanda-képet. Visszalépve ugyanott folytatja az építést. |
| Építkezés az elért mozin túl | A szabad, szabályosan használható **kijáratok külső szomszédmezőjén** megjelenik a lila szaggatott keret és a `+`. A játékos célt és lapkát választ, szükség szerint forgat, majd a **Lerakom a lapkát** gombbal helyez. A régi T-elágazásokon is folytathatja az utat. |
| Nézetváltás | A térkép feletti külön **Nézet · 2D / 3D** gomb bármikor a másik kamerát választja. A sík képen a jelenlegi felülnézet látszik. A 3D állásban a víz és a talaj hátrafelé rövidül, a partnak oldalfala van, a vászon, a fák és a panda állnak. |

Pálya közben a kamera módja, a fókusz és a kijelölt világmező egymástól független. Változatlanul a 14×14-es világ 7×7-es, azonos fizikai méretű ablakát látjuk. A négy nyíl világkoordinátában egy-egy mezőt léptet. A reset a v2-ben jóváhagyott művelet. A kiosztást és a lapkakészlet növelését itt továbbra is fejlesztői gombok indítják.

## 2. Bemenetek és elhelyezés

A vizsgált alap a `build/starter` ág `d50b06a4d368a8bb4ba35b9e9986e32b4d5b4060` commitja. Induláskor olvasd el a friss ág `AGENTS.md` fájlját, a Flutter-specifikáció 2., 4–5., 7. és 14. fejezetét, valamint a v2 átvételi lapját. Nyisd meg az aktuális térképképet, a v3 képernyőterveket és az AGENTS-ben felsorolt hét vizuális referenciát. A korábbi mozi automatikus képátadása helyébe ennél a játéknál a játékos koppintása lép. Ezt a módosítást a mérföldkőjáték nézetén és annak átadási útvonalán végezd.

- [V2 átvétel](KERTMOZI_V2_ACCEPTANCE.md), [működő V2 képernyő](verification/kertmozi-utan.png), [V2 teljes képernyős néző](kertmozi/04-jutalomkep.webp).
- [V3 méretválasztó](kertmozi-v3/meretvalasztas-2x2.webp), [2D, zárolt](kertmozi-v3/2x2-2d-zarolt.webp), [3D, elért](kertmozi-v3/2x2-3d-elert.webp), [a vászon és a kijáratok közelről](kertmozi-v3/vaszon-es-kijaratok.webp).
- [Mindkét méret, mindkét kamera és a részletes átvétel](KERTMOZI_V3_ACCEPTANCE.md), [pontok, színmátrix és reprodukálható példaadatok](kertmozi-v3/palya-geometria.json).

A fejlécben marad a visszalépés, a „Mérföldkövek” cím és a Reset. A térkép fölött a rövid sor balra a pályaméretet, jobbra a kameragombot mutatja. A térkép alatt marad a minitérkép, a koordináta- és nyílsor, a helyzetjelzés, a készlet, a három lapkatípus és a lerakás. Ezek alatt a méret- és a kertmozigomb egymás mellett áll. A már megszerzett képet a meglévő **Rambópanda** gombbal is vissza lehet nézni. A magyar feliratokhoz, vezérlőkhöz és fókuszjelzéshez a Hajnal meglévő stílusát használd. Keskeny kijelzőn vagy nagy betűméretnél a sorok törhetnek és a képernyő görgethető. A gombok érintési területe legalább 48 logikai pixel, az ablak mérete a rendelkezésre álló szélességet követi.

## 3. Egyetlen szabály a szigetre és az útra

A jelenlegi `domain/path_rules.dart` a kilátót és az útlapkákat teszi a bejárható gráfba. A `targets` kihagy egyetlen `cinema` koordinátát. Az `arrives` külön felismeri a kertmozi elérését. A `compatible` emiatt egy, kizárólag a mozin át elérhető utat régi, visszaveendő táblának tekintene. A változtatást a meglévő szabálytulajdonosnál végezd el.

1. A `milestone_definition.dart` az egyetlen `garden_cinema` és `rambo_panda` kulcshoz két változatot rendeljen. A kiosztott példány északnyugati horgonyt és méretet hordoz. Legyen közösen használható a foglalt cellák halmaza, a pontos bejáratlista és a külső szomszédok képzése. A belső 2×2-es négyzetben a lapkalerakás minden esetben foglaltat kap.
2. A kilátóból induló bejárás az útlapkákon a két szembeforduló nyitott élt követi. A kertmozit **egyetlen belső csomópont** képviseli négy, adott külső élhez kötött kapuval. Az első valódi kapcsolat eléri ezt a csomópontot, innen mind a négy kapuhoz van belső út, külön lapkaköltség nélkül. A sziget önmagában nem új kezdőpont. Az elérést a gráf vezeti le a ténylegesen lerakott lapkákból.
3. A célmezők minden elért útlapka és elért sziget összes kifelé vezető éléből származnak. Szűrd a pályán kívüli és foglalt cellákat és a szabálytalan forgatásokat, az azonos mezőhöz tartozó jogszerű lehetőségeket vond össze. Csak akkor kínálj forgatást, ha az új lapka legalább egy elért forráshoz valós éllel visszaköt, és minden mellette lévő út/kilátó élmaszkjával illeszkedik. A kizárólag a moziból kínált célhoz ezért feltétlenül vissza kell néznie az egyik nyílásnak a mozi megfelelő kapujára.
4. A part kapu nélküli része vagy egy kapu mellett zárt oldallal elhaladó út egyszerű szomszédság. A továbbvezetett v2-es út szabályos marad, ha máshonnan kapcsolódik. Az ilyen szomszédság, az átló és a 2×2 belső cellahatára önmagában nem nyitja ki a képet. Külön teszteld azt az esetet, amikor az utolsó lapka érinti a mozit, de rossz irányba néz.
5. Ugyanezt a topológiát használja a `compatible`, `targets`, `arrives`, `closes`, a kiosztás, a mentéskori ellenőrzés, az inkompatibilis régi táblák visszavétele és a vezérlő. A lezárás előnézetéhez a tervezett lerakás utáni gráfot vizsgáld, beleértve az azzal megnyíló kijáratokat. A `WaterController.add` első automatikus célválasztása, a `fullyClosed`, a `canPlace` és a készlet nélküli céljelzés is ezen az úton fusson.

**A kapuk helye.** Az origó a bal felső sarok, az x jobbra, az y lefelé nő. Egy mező 128 rajzi egység. Minden útszáj 24 egység széles. A 2×2-es mozi oldalanként egy kaput kap, a hozzá tartozó cella élközepén. A belső hálózat a négy kaput köti össze.

| Oldal | 1×1 helyi cella és rajzi pont | 2×2 helyi cella és rajzi pont |
|---|---|---|
| Észak | (0,0) · (64,0) | (0,0) · (64,0) |
| Kelet | (0,0) · (128,64) | (1,0) · (256,64) |
| Dél | (0,0) · (64,128) | (1,1) · (192,256) |
| Nyugat | (0,0) · (0,64) | (0,1) · (0,192) |

## 4. A kiosztómotor

A v2 szabálya szerint kiosztáskor a legrövidebb megépíthető csatlakozás **pontosan három új útlapka**. Ezt mindkét méretnél a már lerakott teljes, elérhető építményből és a tényleges kapu felől mérd. A kilátó és a meglévő hálózat használata nulla új lapka, az egyes legális elhelyezések költsége egy. A pillanatnyi készlet nagysága a fejlesztői kiosztástól független.

- Csak teljes terjedelmében táblán belüli, üres horgonyt vizsgálj. A footprint minden cellájára alkalmazd az ütközésvizsgálatot. Őrizd meg a v2 szabad vízszegélyét az addig megépített kilátó és utak felé, az érvényes kijelölt előnézetet és az eddig felépített útvégek használhatóságát. A sziget utólag sem foglal le jövőbeli útkorridort.
- A jelölt teljes footprintjét a távolságpróbában is foglaltnak tekintsd. A keresés sikere az első olyan legális új elhelyezés, amely **kívülről**, megfelelő irányban, deklarált kaput ér el. A zárolt szigeten keresztül nem lehet rövidíteni. Járd be a tényleges útalakokat és egyedi forgatásokat három lerakás mélységéig, jegyezd meg a legkisebb költséget. A Manhattan-távolság használható alsó korlátnak. Azonos végcellához eltérő útalak és elfoglalt cellák tartozhatnak. Ezeket csak ekvivalens folytatások esetén vond össze.
- A jelöltek sor/oszlop szerinti stabil listájából a meglévő injektálható véletlenválasztó sorsol. A kiosztást csak lerakási szándékra futtasd. Ismételt koppintás a meglévő szigetet mutatja. Ha a 2×2 nem fér el szabályosan, a méret kiválasztva marad, és a játékos visszajelzést kap. A tábla, a készlet, az előnézet és az adatbázis ilyen kísérletnél az eredeti állapotban marad.
- A minitérképen a jelölő mind a négy foglalt mezőt fedje nagy szigetnél. A „mutatása” a lehető legkisebb kameramozgással tegye láthatóvá a teljes szigetet. Mindkét tengelyen a világ széleinél is helyes legyen a korlátozás.

## 5. Kép, érintés és tartós állapot

A `water_milestones.reached` az aktív telepítéshez, a `water_rewards` rekord és a `shown` az egyszer megszerzett képhez tartozik. A térképi kép akkor aktív, ha **a jelenlegi szigetet ténylegesen elérő él** és az ahhoz sikeresen mentett elérés/jogosultság is fennáll. A reset után a korábban megszerzett kép a Rambópanda gombból továbbra is megnyitható. Az új telepítés vászna ismét szürke és zárolt, amíg az új pályán meg nem érkezik az út.

- A vászon tartalma a mellékelt `assets/artwork/milestones/rewards/rambo_panda_preview.webp`. Ez a 1440×3200-as eredeti PNG (240,845) pontból induló 1056×460-as arckivágata, 528×230-ra mintavételezve. Mindkét állapot és mindkét méret ugyanazt a textúrát mintavételezi a teljes vászonnégyszögre. A zárolt képen az sRGB-csatornákból számolt világosság `0.2126R + 0.7152G + 0.0722B` kerül mindhárom kimeneti színcsatornára, az alfa változatlan. A szűrőt csak a fotó rajzolására alkalmazd. A kép a kereten belül legyen, a jóváhagyás után pontosan azonos kivágással és helyzettel. Töltsd elő a kicsi offline textúrát a tábla megjelenítéséhez. A teljes PNG dekódolása a képnéző feladata.
- A v2 `water_page.dart` buildből meghívott `_showPendingReward()` automatikus átadását váltsa fel az explicit tap. A régi `_openReward` csak a globális `rewardEarned` bitet nézi. A vászon és az archív gomb eltérő feltételét a megfelelő belépési ponton ellenőrizd újra. Újraindítás, build, képernyőváltás és a korábbról függő `shown=false` önmagában nem nyithat teljes képet. Dupla koppintás egyetlen nézőt nyisson. A `shown` csak a ténylegesen látható, sikeresen betöltött teljes kép első megjelenése után legyen igaz és újranyitáskor maradjon idempotens. Sikertelen betöltéskor lehessen újrapróbálni.
- A fotó vetített négyszöge a tap elsődleges célja. A kis 1×1 vászon kapjon nagyobb, szigetre korlátozott érintési és szemantikai területet, amikor a látható felület 48 dp-nél kisebb. Egymást fedő találatoknál az elsőbbségi sorrend a látható `+` saját célmezője, a látható vászon, a vászonnak fenntartott kibővített szigetrész, végül általános mezőérintés. Ugyanazon érintés egyetlen műveletet indítson. A vetített vízről vagy a szomszéd útmezőjéről ne lehessen véletlenül képet nyitni. Zárolva az akadálymentes címke „Kertmozi, a kép zárolva”, megnyitási művelet nélkül. Elérve „Kertmozi, Rambópanda megnyitása”. A `+` címkéje kapjon világmezőt és a kapu irányát. Nagyítás, betűméret és képernyőolvasó mellett a műveletek elkülöníthetők legyenek.

## 6. A választható 3D kamera

A térkép szándékosan az RTS-referencián látható, közel vízszintes parti utat és a nézőtől távolodó sorokat követi. A táblát egyetlen invertálható **projektív leképezés** írja le. Az irányítás, a domain és az adatbázis továbbra is az eredeti egész világkoordinátákat használja.

1. A 7×7-es ablak sarkait helyi koordinátákon normalizáld egységnégyzetre. A kimenet a tényleges négyzetes táblakeret arányában értendő. 2D-ben legyen identitás. A 3D célnégyszög sorrendben bal fent `(0.13, 0.19)`, jobb fent `(0.87, 0.19)`, jobb lent `(0.99, 0.78)`, bal lent `(0.01, 0.78)`. A gépileg olvasható tizedespontos adatok a JSON-ban vannak. Számold ki a négy pontpárból a síkhomográfiát és inverzét. Minden cella mind a négy sarkát ugyanez a transzformáció vetítse. A szomszédos lapkák közös oldalának végpontjai számszerűen azonosak legyenek.
2. Víz, homokpad, utak, szigetalap, előnézeti lapka, szaggatott célmező ugyanazt a vetítést használja. A színt és az SVG-textúra koordinátáit a transzformáció homogén osztásával vagy azzal ellenőrizhetően egyező megoldással képezd le. Egyetlen azonos trapéz, soronkénti `scaleY`, az egész képernyő megdöntése vagy két, egyszerűen affin textúrázott háromszög varratot és hibás érintést eredményez. A renderer útvonalát Androidon és iOS-en ellenőrizd. Új játékmotor-függőség ehhez nem szükséges.
3. A 3D-s útlapka feltárt partélein a fent és lent vetített partél közti poligon adja az oldalfalat, körülbelül 0,085 lapkaszélesség képernyőbeli magassággal. Szomszédos partok/összeérő utak közös élén ne keletkezzen keresztfal. A nagy sziget szabálytalan partvonalát kövesd. Az aljzat, út, talajárnyék a talajsíkhoz tartozik.
4. A függőleges objektumokat talpponttal illesztett rajzi síkokon rajzold. Egy `p` rajzi pont képe `H(anchor + pin/128) + k × (p - pin)`, ahol `k` a talppontnál mért, egy mezőre eső vetített vízszintes szélesség osztva 128-cal. A `screenPin`, `foregroundPin` és a kilátó teraszának pontjai a JSON-ban szerepelnek. A rétegeket a világmélységi talppont szerint hátulról előre rendezd, egyenlő mélységnél stabil kulccsal. A kertmozi vászonképe a saját keretével azonos transzformációban legyen. Az előtér és a távolság miatt ne húzódjon össze függőlegesen a panda. A kilátó pandájának lába a jelenlegi fedélzeti pontra üljön.
5. A térképfeliratok és a `+` jelek olvasható képernyősíkú jelölők a vetített horgonyon. A szaggatott célmező a talaj poligonját követi. Ugyanabból a geometriából származzanak a rajzi határok, a képnéző találati felülete és a szemantikai téglalapok. A talaj érintését a keret és a térképpoligon vizsgálata után `H⁻¹` alakítsa vissza világmezővé. Tartsd meg a lekerekített sarok és a külső vízmeder korábbi érintéskizárását. A ténylegesen látható, a talaj fölé nyúló tárgy saját tapfelületét külön vizsgáld. A minitérkép és a HUD sík kezelőszervek maradnak.
6. A nézetváltás azonos origót, kijelölést, forgatást, készletet és nyitott kijáratokat őriz. A kameramód helyi, tartós beállítás, régi telepítéseknél 2D az alapérték. A kamerát és a HUD-fókuszt ne kösd a játékrevízióhoz. A `showFootprint` a foglalt cellák mellett vegye figyelembe a vetített rajz láthatóságát. A táblakereten túlnyúló tárgyakat a képernyő kerete vágja.
7. Tartsd a költséget a ténylegesen látható csempék és az oda benyúló objektumok számához kötve. A forrásvektorok és a két előnézeti állapot erőforrásait használd újra. A talppont szerint takarásban lévő elemek helyes sorrendjét kameraél vagy átlógó dekoráció mellett is ellenőrizd. Profilozd a szűkös mobilképernyős váltást, léptetést és célválasztást. A kiosztás és az eredeti PNG dekódolása nem futhat rajzolási ciklusonként.

## 7. Rajzok és adatok

A források a `assets/artwork/milestones/sea/` könyvtárban szerkeszthető, önálló SVG-k. A Flutter asset-regisztrációját ellenőrizd a tényleges csomagolással. A rajzok méretét és talppontját ne becsüld a kép átlátszó szegélyéből.

| Elem | 2D | 3D |
|---|---|---|
| Kis kertmozi | Eredeti `garden_cinema.svg` és az eredeti vászon négyszögére helyezett kép | `garden_cinema_1x1_ground.svg`, `_screen.svg`, a kép, majd `_foreground.svg` a közös talppontadatokkal |
| Nagy kertmozi | `garden_cinema_2x2_ground.svg`, `_screen.svg`, a kép, majd `_foreground.svg` ugyanabban a 256×256-os keretben | Ugyanezek a szerkeszthető rétegek, talajsíkkal és külön felállított díszlettel |
| Kilátó és panda | Meglévő `lookout_start.svg` és `panda.svg` | `lookout_ground.svg`, `lookout_structure.svg` és az eredeti `panda.svg` a teraszon |
| Út és homok | Meglévő `sand_base.svg` és három úttípus | Ugyanazok az SVG-k a talajra vetítve |

A `WaterBoardRepository` marad az egyetlen tartós játékmódosító. Az olvasott állapot a foglalt területet, változatot, aktív elérést, történeti `earned/shown` állapotot és revíziót konzisztens pillanatképként adja vissza. A `WaterBoardStore` és a `WaterController` adja át a felhasználói szándékot. A kiválasztott méretet, előnézeti mezőt és revíziót a koppintáskor rögzítsd az aszinkron művelethez.

- A megvizsgált Drift-séma v14. A következő szabad verzióban mentsd az aktív sziget méretét, például egész `size` mezővel, `DEFAULT 1`, `NOT NULL` és 1/2 értéktartomány mellett. A horgony és az egész sziget maradjon világon belül. A régi sor automatikusan 1×1-es. Egyedi sziget- és jutalomkulcs marad. A migráció őrizze meg a koordinátákat, lapkákat, készletet, revíziót, elérést és a globális jutalom mindkét állapotát. A v13→v14 egyszeri koordináta-eltolást v14-es adaton ne ismételd meg. Futtasd a meglévő séma-generálást és az offline mentés-visszaállítás releváns próbáját.
- A lerakás tranzakcióban olvassa vissza a revíziót és a teljes foglalást, ugyanazzal a topológiával ellenőrizze a forgatást, majd együtt írja a lapkát, a készletlevonást, az új elérést, az egyszeri jutalomjogot és a revíziót. A kirajzolás a sikeres commitot kövesse. Verseny, hiba vagy ismételt intent ne okozzon részleges színezést, kettős kiosztást vagy fogyást. A régi tábla visszavételénél az állapotot a tranzakcióban is ellenőrizd a mozival együtt.
- A reset jóváhagyása visszaadja a ténylegesen lerakott lapkákat és eltávolítja az aktív szigetet mind a négy foglalt cellájával. A korábbi képjog, bemutatottság és a kamerabeállítás megmarad. A „Mégse” mindent helyben hagy. A fejlesztői dátum és a valódi tisztasági időszak független ettől a játéktól.

## 8. Bizonyítás és átadás

Kezdd az átvételi mátrixszal. Építsd meg a domain-, adattár- és vezérlőrészt, a közös képernyőgeometriát, majd a nézetet. A meglévő `water_page.dart` mezőnkénti `Stack/Positioned` útvonalát és a vetített interakciót egyetlen megjelenítési modellen keresztül vezesd. Az oldal kompozícióját, a kamerát/táblaelemet és a képnézőt válaszd szét a v2 átvételében jelzett határon. Őrizd a feature és a Drift közötti architekturális határt.

A célzott regressziós esetekhez bővítsd a meglévő `test/milestones/` és natív teszteket. A `StarterSmokeTest.kt` jelenlegi jutalompróbája automatikus `shown=1`-re vár. Az első megszerzéskor az utolsó lapka lerakása után a tábla látszik, és `shown=0`. A próbában koppints a vászonra, ellenőrizd a teljes képernyős nézőt és a `shown=1` értéket, lépj vissza, majd építs a mozi túloldalán. Korábban megszerzett kép esetén a `shown` korábbi értéke marad mérvadó. A célpontokat találd meg világkoordinátás szemantikával vagy az ellenőrzött látható vászonnal. A régi automatikára váró tesztet ne hagyd bent időtúllépésként.

Készíts képernyőképet az appból ugyanazon a rögzített pályán, az átvétel szerint. Hasonlítsd össze a két állapotban a tényleges vászonpixeleket, a színes környezetet, az összekötő lapkát és a három szabad kijáratot. Az eredményhez tartozzon tényleges futási bizonyíték. A csomag WebP-képei tervek. Futtasd a repó meglévő teljes ellenőrzését (`scripts/ci_verify.sh`), a projekt szokásos aláírt HUMAN-kiadási és vizuális ellenőrzési folyamatát az implementáció commitjára. Az eredményt magyarul add át a commit és a nyilvános, közvetlenül letölthető, rátelepíthető APK linkjével.
