# Hajnal R02 – A mérföldkőtérkép teljes refaktora

## Megbízás és munkamegosztás

Valósítsd meg egyben a Hajnal meglévő Flutter mérföldkőtérképének refaktorát a normál alkalmazásban. A kész jelöltben legyen benne a tartós adatút, a terep és az előnézet szétválasztása, a kamera, a kártyák és a kezelők frissítése, a jutalomkép megnyitása és bezárása, valamint az alább meghatározott telefonos naplózás. Add át az előző HUMAN-ra rátelepíthető, aláírt APK-t.

**Én, a megrendelő vagyok a fizikai tesztelő. A telepítést, a telefonos próbát és a logok rögzítését én végzem. Az új logokat én küldöm az APK átadása után.** A te munkád a teljes implementáció, az összevont technikai ellenőrzés és a telepíthető APK kézbesítése. A következő mérés eredményéről az új logjaim alapján döntünk. Az R02 fejlesztés közben végigvihető saját telefon, ADB-kapcsolat vagy új tőlem kapott adat nélkül.

| Szakasz | Ki végzi? | Mikor tekinthető befejezettnek? |
|---|---|---|
| Refaktor és műszerezés | Coding agent | Az összes lent leírt felelősség működik a valódi térképen, mindkét képernyőelrendezésben. |
| Technikai ellenőrzés és build | Coding agent és a meglévő CI | A kész változtatást egyben ellenőrizted. Egy kiadásra szánt alkalmazáscommitból előállt és azonosítható az aláírt APK. |
| Fizikai átvétel | Megrendelő | A telefonon kipróbáltam az interakciókat, és visszaküldtem a fagyasztott naplót és a tapasztalatomat. Ez az APK átadását követi. |

A lentebb felsorolt részek ugyanannak a kiadásnak a feladatai. Kódold végig őket. **Közben ne indíts lépésenként teszt–javítás–újramérés ciklusokat, részenkénti APK-kat vagy emulátoros teljesítménymérést.** A teljes suite gazdája a meglévő CI. A végső technikai ellenőrzés, a tényleges hibák kezelése és a leállási feltétel az *APK-átadás* részben szerepel. A starterben megkapod a megrendelő jóváhagyását ehhez az architektúrához.

## Mért alap

Az aktuális `build/starter` ágról dolgozz. Az alábbi Android profile felvétel kódja `5f9587f94176b7d432c6fc115a4486701a0834c7`. A telefonos tapasztalatom szerint a navigáció, a lapka kiválasztása, forgatása és lerakása, valamint a képnézegető mindkét irányú átmenete akadozik. A 2D-s nézetben ugyanezt érzem. Az R01 külső festési határát tartsd meg. Az izolált próbán ez már meggátolja, hogy egy kizárólag külső újrafestés az álló térképet is újrafesse. [R01 átvétel](https://github.com/elizerpist/hajnal/blob/5f9587f94176b7d432c6fc115a4486701a0834c7/evidence/r01-acceptance.md#L7-L11)

Az R01 megőrzött felvételében három elfogadott lerakás van. Mindhárom fullscreen, 3D, Extended módban történt, látható kártyákkal és három állomással. A két bemásolt JSON azonos. A rögzítő 1000 részletes rekordot őrzött meg, 1401 korábbit elengedett.

| Lerakás | Kezelő indulása → új pálya első naplózott festése | Tranzakció eltelt ideje | Teljes visszaolvasás | Visszaolvasás vége → festés |
|---|---:|---:|---:|---:|
| 4 · ív | 324,44 ms | 148,38 ms | 6,07 ms | 169,72 ms |
| 5 · egyenes | 187,50 ms | 22,06 ms | 5,18 ms | 159,89 ms |
| 6 · egyenes | 170,01 ms | 25,11 ms | 4,54 ms | 140,07 ms |

A 4. műveletnél az előnézet eltűnése után még a régi pályarevízión 48,77 ms-os teljes terepépítés futott. A mentett lapkával az új revízión újabb 68,51 ms-os építés következett. Az első a tranzakcióval időben átfedett. A teljes megőrzött szakaszban 12 geometriakeresésből 11 teljes építés történt, 48,76–77,04 ms között. A kártyaelrendezés mind a 19 hívásnál használta a tartalékkeresést. Az egyedi művelethez nem párosított 264 képkocka raszteridejének mediánja 2,90 ms, p95-e 148,40 ms. A napló az alkalmazás festési pontját méri. Az egyes forgatások, a 2D-s tapek és a képbezárások időtartama ebből az exportból külön nem állapítható meg. Ezeket a kész build már külön rögzítse.

## Architektúra és állapottulajdon

Íráskor a képernyő a felhasználó szándékát adja át az alkalmazási koordinátornak. A koordinátor a játékszabályokat és a repository szerződését használja, a tranzakciót a Drift-adapter végzi. Sikeres mentéskor az alkalmazás egyetlen következetes állapotot publikál. Az egyes térképrészek csak a számukra releváns változásokra iratkoznak fel.

| Tulajdonos | Saját adata és feladata | Mi válthat ki munkát? |
|---|---|---|
| Játékszabályok | A `PathRules` kezeli a foglaltságot, kapukat, forgatási lehetőségeket, az útgráfot és az elérhető állomásokat. Tiszta domain-adatokkal dolgozik. | A topológia módosulása. A célmező és az aktuális típus az előnézethez a meglévő szabályeredményből kér választ. |
| Tartós világ és alkalmazási koordinátor | A Drift a hiteles tartós állapot. A koordinátor kezeli a műveletek sorrendjét, a megerősítés életciklusát és a commit publikálását. | Sikeres parancs, új munkamenet vagy a hiteles állapot visszaállítása. Elkülönítve továbbítja a topológia, a készlet, a jutalmak és a beállítások módosulását. |
| Szerkesztési munkamenet | Lapkatípus, célmező, elfordítás, már lerakott elem kijelölése, függőben lévő lerakás. | Kiválasztás, forgatás, visszavonás, megerősítés eredménye. Ezeket az előnézet és az érintett gombok figyelik. |
| Világkoordinátás terep | A megjelenítő birtokolja az előkészített grafikát, a lokális szárazföldet, partot, objektumokat és a megtartott rajzolási adatokat. | A megváltozott lapka vagy állomás, annak tényleges szomszédsága, illetve a megfelelő grafika vagy stílus változása. |
| Kamera és képernyőre vetítés | Egyetlen `BoardCamera` / `BoardProjection` modell adja a transzformációt, a láthatóságot és az inverz találatvizsgálatot. | Kamera, zoom, vetület, elrendezési méret vagy a tényleges HUD-kitakarás változása. |
| Kártyák és kezelők | A kártyák elhelyezése, a jogosultság szerinti színezés, a minimap és a HUD saját bemenetekből épül. | Az elhelyezés, a megjelenés és a gombnyomás külön esemény. |
| Jutalomnézegető és diagnosztika | A nézegető a kép és a route életciklusát kezeli. A napló a már megtörtént állapotváltozásokat figyeli. | Képbetöltés, megjelenés, visszalépés, illetve felhasználó által elindított felvétel. |

A képernyő fájljai maradjanak a megjelenítés és az érintés határán. A controller ne függjön widgettől, `BuildContext`-től vagy konkrét adatbázistól. A domain ne kezeljen Flutter-grafikai objektumot. A repository ne adjon ki `Path`-ot, `Picture`-t vagy képernyő-koordinátát. A GPU- és képerőforrásokat az őket létrehozó komponens szabadítsa fel. A normál és teljes képernyős elrendezés, valamint a 2D, 3D, Basic és Extended nézet ugyanazt a szabály- és kameramodellt használja. Az adott grafikai stílus terepelőállításának egy gazdája legyen. Vezesd át az éles hívási helyeket erre az adatútra, és távolítsd el a kiváltott, párhuzamos frissítési útvonalakat. A meglévő alkalmazási határtesztek továbbra is fedjék a termékkódot.

## Terep, előnézet és rajzolási sorrend

A mai `WaterBoardView` a forgatható előnézetet hozzáfűzi a végleges `ForestPiece` listához. A `ForestGeometryCache` egyetlen világkulcsa ezért egyetlen elfordításkor is megváltozik. Az új megoldás alapegysége a cella, a közös él és a közös sarok. A tartós világot kis térbeli blokkokban tárold és rajzold újrahasználhatóan. A 14×14-es táblához a 4×4 cellás blokk kézenfekvő belső felosztás. A blokkhatár a tárolást és a frissítést szervezi, a képen folytonos terep látszódjon. [A jelenlegi közös lista](../../../lib/features/milestones/presentation/water_board_view.dart) · [A geometria előállítása](../../../lib/features/milestones/presentation/forest_geometry.dart)

1. Az asset-katalógus geometriáját variánsonként és grafikai verziónként készítsd elő újrahasználható formára. A kereszteződés, a szomszéd felé nyitott vízkivágás és a négy cella találkozása egy közös él- és sarokszabályt kövessen. Az él tulajdonjoga, a világkoordinátás mintavétel és a seed legyen determinisztikus. Az eredmény őrizze meg a hullámos partot, a hidakat, a 3D oldalfalakat és az állomások saját nyílásait.
2. Egy lerakás vagy törlés érvénytelenítési területe az érintett elem teljes lábnyoma és a tőle függő szélek, sarkok, blokkhatárok és díszek. A többcellás állomásokat, a blokkhatáron átnyúló tárgyakat és a magas objektumok látható kiterjedését is vedd figyelembe. Belső blokkhatárra ne rajzolj partvonalat vagy dupla árnyékot.
3. Az előnézet ugyanazzal a lokális terepelőállítóval készül, külön, átmeneti eredményként. Az érintett területen a próbaállapot a végleges rész rajzát helyettesíti, így a próbalapka egy korábban látható partszakaszt el is tud takarni. Célmezőváltáskor a régi és az új hely környezete is frissül. Forgatás vagy kijelölés közben a végleges világ teljes építéseinek száma nulla. A ténylegesen lerakott variáns, seed és forgatás egyezzen az elfogadott előnézettel.
4. A talaj és a stabil grafika megtartott rajzolási adataiból a kamera a látható részt jelenítse meg. Az álló díszek, az állomások tárgyai és az előnézet a blokkhatáron is őrizzék meg a közös mélységi sorrendet. A `RepaintBoundary`-k helyét az egymástól függetlenül frissülő rétegek határozzák meg. A pan, a tap és a forgatás azonnal fogadjon inputot, és a rétegek teljes grafikai részletességgel rajzoljanak.

## Tranzakció és állapotközlés

A `WaterController.confirm()` ma a mentés előtt törli a célt és általános értesítést küld. A repository a lerakás és az elérhetőség frissítése során is világállapotot olvas, majd a közös `_enqueue` az írás után teljesen újraolvassa a táblát. Válts típusos műveleteredményre az érintett, éles parancsoknál. [Controller](../../../lib/features/milestones/application/water_controller.dart) · [Repository-szerződés](../../../lib/features/milestones/application/water_board_store.dart) · [Drift-adapter](../../../lib/features/milestones/data/water_board_repository.dart)

| Helyzet | Elvárt adatfolyam |
|---|---|
| Kiválasztás vagy forgatás | A szerkesztési tulajdonos frissít. A vizuális visszajelzés azonnal ütemezhető. Tartós írás és teljes táblaolvasás nincs. Gyors egymás utáni forgatásoknál minden elfogadott szándék számít. |
| Megerősítés | A látható előnézet mentés közben a helyén marad. A függő művelet megakadályozza a dupla fogyasztást. Egy tranzakció ellenőrzi a várt revíziót, készletet, foglaltságot és a szabályokat. Ugyanott történik az írás, a készletváltozás, az elérhetőség és a jutalmak rendezése. |
| Sikeres commit | A repository visszaadja az előző és az új revízióhoz köthető eredményt, benne a ténylegesen lerakott elemmel, készlettel, megváltozott állomásokkal és jutalmakkal. A koordinátor egy konzisztens változást publikál. Az előnézet a commit látványával ugyanabban az átmenetben cserél helyet. A normál sikeres út utólagos teljes táblaolvasásainak száma nulla. |
| Elutasítás, hiba, konkurens állapot | Tartsd meg a már érvényes világot. A függő állapot oldódjon fel. Revízióütközés vagy bizonytalan kimenet esetén a hiteles repository-állapotból egyeztess. Eltérő vagy régi bázisra ne alkalmazz részváltozást. Újrapróbáláskor sem duplázódhat a lapka, készletfogyás vagy jutalom. |
| Bontás, állomás, reset, visszatérés | A lokális terepváltozás és a globális gráferedmény külön adat. Egy út bontása távoli állomást is leválaszthat. Őrizd meg a már megszerzett jutalmak szabályait. Reset, első betöltés és valódi teljes állapotcsere indokolhat teljes építést. Az előző munkamenetből későn érkező aszinkron eredményt a megfelelő munkamenet és revízió alapján szűrd. |

Az írás alatt a szabályellenőrzés és az elérhetőség számítása egy közös, revízióval ellenőrzött topológiai állapotot használjon. A tranzakció a készletet, a megváltozott rekordokat és a szükséges előfeltételeket célzottan olvassa. Ugyanazon parancson belül a segédfüggvények se töltsék vissza ismét a teljes pályát. A meglévő mentések, a `boardSeed`, a `placementSerial`, a variánsok és a korábbi pályák helyreállítása maradjon kompatibilis. A megjelenítés változásjelzései élhetnek memóriában. Az ütközésvizsgálat és az adatintegritás az SQLite/Drift tranzakcióban marad.

## Kamera, kártyák és felület

A megtartott `BoardFrame` következetes olvasási pont legyen. A kamera és a vetület összehasonlítása a tényleges értékeken alapuljon. Egy azonos paraméterekkel létrejövő új kameraobjektum, egy gomb lenyomása vagy egy panel fókusza önmagában ne indítsa újra a terepképzést. A minimap, pluszgomb, útvonal, rávetített állomás, tap és képernyőolvasós cél ugyanabból a publikált képkockából kapjon koordinátát. Pan és zoom során a vetítés, a látható tartomány és az érintett képernyőelemek frissülnek. A terep stabil marad. Őrizd meg az öt zoomállást, a kamera korlátozásait, a 3D vetítés inverzét, az állomáskijáratokat és a HUD-kitakarást. [BoardFrame](../../../lib/features/milestones/presentation/board_frame.dart) · [BoardCamera](../../../lib/features/milestones/presentation/board_camera.dart)

Kameramozgáskor a már felvett rajzot transzformáld, ahol a vetület ezt megengedi. Ha a 3D mélységi sorrend miatt új összeállítás kell, dolgozz a látható elemek megtartott világgeometriájával. A képernyőméret változása csak a vetületfüggő adatokat érvénytelenítse. A mozdulatlan háttértérkép a HUD és a képnézegető animációja alatt is újrahasználható maradjon.

A jutalomkártyák elhelyezését a kamera, viewport, tényleges kitakarás, akadályok, látható állomások és kártyacsoportok határozzák meg. Tartsd meg a stabil eredményt ezek változásáig. A megnyitási jogosultság vagy a szín önállóan frissülhessen. Valódi új elrendezéskor a közeli jelöltek után determinisztikus távolsági sorrendben járd be a tartalék helyeket, az egész viewport rácsának állomásonkénti újragyártása és rendezése nélkül. A választott téglalapot a rajz, az interakció és az akadálymentesítés közösen használja. Az elfogadott kártyapozíciók, előtér-háttér viszonyok és érintési méretek maradjanak helyesek. [Kártyaelhelyezés](../../../lib/features/milestones/presentation/station_card.dart)

## Jutalomkép megnyitása és bezárása

A mobilnézegető saját route-on jeleníti meg a teljes képet. A 96×96-os kártya és a teljes képernyős kép külön erőforrás. A teljes kép betöltése csak a kiválasztott médiát érintse. A dekódolási méret a fizikai viewporthoz, képarányhoz és a `BoxFit.cover` kivágásához igazodjon, az eredeti kép részletességének és a szegélymentes megjelenésnek a megőrzésével. A képcache legyen korlátos. Gyors bezárás vagy másik kép kiválasztása után elavult képbetöltés ne értesíthesse az új nézetet. [Képnézegető](../../../lib/features/milestones/presentation/reward_page.dart)

A jelenlegi „megtekintve” művelet általános parancsként teljes pályavisszaolvasást is előidézhet. A megfelelően megjelent kép első megtekintését célzott, idempotens jutalomírás kezelje. A jogosultság, a megszerzés és a megtekintettség külön állapot. Hiba vagy korai visszalépés esetén a jelenlegi láthatósági feltételek érvényesek. A Kilátó azonosító nélküli képéhez nincs megtekintési írás. Egy már látott, kulcsos kép ismételt megnyitásához sem kell újabb írás. A route visszafelé lejátszott átmenete a már élő térképhez térjen vissza ugyanazzal a kamerával, kijelöléssel és grafikai erőforrásokkal. Változatlan pályán nyitás és zárás közben nulla teljes terepépítés és nulla teljes táblaolvasás az elvárt eredmény.

## Naplózás a tulajdonos telefonjára

A tulajdonosnak átadott HUMAN APK-ban a meglévő terminál egyetlen fagyasztott, másolható exportja elegendő legyen a következő elemzéshez. A panel becsukása mellett folytatódjon a rögzítés. A diagnosztika kikapcsolt állapotában a gyakran futó kód ne készítsen részletes rekordokat. A már meglévő megfigyelőket bővítsd. [BoardDiagnostics](../../../lib/features/milestones/application/board_diagnostics.dart) · [BoardMetrics](../../../lib/features/milestones/presentation/board_metrics.dart)

- Önálló műveletazonosítót kapjon a pan, zoom, típusválasztás, célmező- és lerakottelem-kijelölés, forgatás, lerakás, képnyitás és képzárás. Rögzítendő a build SHA, nézetmód, kamera, világ- és szerkesztési revízió, műveleti eredmény és a látható jelenet mérete. A képnyitásnál a képazonosító és az ismert cache-állapot is legyen elérhető.
- Egy műveleten belül különüljön el az első érintési visszajelzés, a helyes tartalom első festése, a tranzakció és a visszatérő térkép első ismét használható képkockája. Képnyitásnál külön esemény a route indulása és az első képtartalom. Zárásnál a képernyőgomb és az Android rendszer-visszalépés ugyanazt az életciklust mérje. Legyen külön számláló a teljes és a helyi terepépítésre, a kártyaelrendezésre és a teljes DB-visszaolvasásra. A megfigyelő kövesse a művelethez tartozó revízió tényleges kirajzolását vagy a megtartott réteg felhasználását. A mérés kedvéért ne kényszeríts ki extra festést.
- A befejezett műveletek rövid összefoglalói kapjanak saját korlátos tárolót. A HUD-festések külön, összesíthető részletfolyamba kerüljenek. Egy ismétlődő HUD-sor ne szoríthassa ki a friss lerakás eredményét. A kiesett részletek, megszakítások és összevont képkockák legyenek jelölve. A Flutter engine-időt csak megbízható képkocka-azonosítóval párosítsd. A fizikai megjelenés ideje maradjon ismeretlen, ha nincs ilyen mérőpont.

## Szerkezeti átvétel és APK-átadás

Az alábbiak a kész implementáció ellenőrizhető tulajdonságai. Nem külön fejlesztési futamok. Az érintett normál útvonalak és a meglévő automatizált próbák legyenek bekötve a végső állapotba.

| Felhasználói művelet | Mit kell helyesen produkálnia a kész buildnek? |
|---|---|
| Kiválasztás és forgatás | Látszik az új kijelölés, variáns és fordulat. Az érintett partillesztés helyes. Nulla végleges teljes terepépítés, nulla DB-írás. |
| Léptetés és zoom | A térkép és a tapcél együtt mozdul. A stabil terep újrahasználható. Változatlan kártyaelhelyezési bemenetek esetén nulla új elrendezés. |
| Lerakás | Az előnézetből közvetlenül a mentett lapka jelenik meg. Egy tranzakció, egy végleges világváltozás, helyes készlet és állomáselérés. A régi világ köztes újraépítése nulla. |
| Képnyitás és -zárás | A hideg nyitás, a meleg nyitás és a visszatérés külön azonosítható. Ugyanaz a kamera és kijelölés tér vissza. A megtekintettség önállóan frissül. |
| Nézet, rétegrend és kompatibilitás | 2D/3D és Basic/Extended alatt működik a kompakt és fullscreen felület. Megmaradnak a szürke/színes jutalomkártyák, a meglévő grafika, a többcellás lábnyomok, a pluszgombok, a találati területek és a korábbi adatok. |

**Egy összevont technikai ellenőrzés a kész változtatáson.** Használd a meglévő, a réteghatárokat, a kamerát, a terepgeometriát, a kártyákat, az adatbázist és a jutalomkép életciklusát vizsgáló próbákat. Csak olyan konkrét regresszióra egészítsd ki őket, amelyet még nem fednek le. Formázd az érintett kódot a kész változtatáson. A normál CI futtassa a repó teljes technikai ellenőrzését. Helyben csak a kész csomag gyors, célzott ellenőrzését végezd, ha szükséges. Hagyd ki a teljes CI helyi megismétlését, a saját benchmarkmátrixot, a Perfetto-köröket és a képernyőfelvétel-sorozatokat. Az APK elkészülhet és átadható a telefonos p95 értékelése előtt. A tényleges sebességről az átadás után a tulajdonos ad visszajelzést.

**Egy alkalmazásjelölt.** A teljes termékkód-változás menjen a `build/starter` ágra normál, CI-t indító push-sal. Használd a meglévő aláírási, verziózási és publikálási folyamatot. A szokásos CI automatikus smoke- és rátelepítési ellenőrzései futhatnak. Egy konkrét, a refaktor által okozott fordítási vagy funkcionális blokkolót egyszer javíts célzottan, majd csak a szükséges ellenőrzést és a szabályos kiadást ismételd. Ha ugyanaz a hiba fennmarad, állítsd le az újrafuttatásokat. Add meg a konkrét hibát, a SHA-t és a jelölt tényleges állapotát.

**Kezeld külön a kézbesítést és a hivatalos publikálást.** Az R01 `build-human` lépése sikeresen elkészítette és rögzítette az aláírt APK-t. Az utána futó emulátoros smoke a `+1 lapka` gombnál bukott el. Ez ismert kiadási előzmény. Ha az R02-nél ismét ilyen hiba látszik, a hibahely és a jelölt állapota alapján döntsd el, van-e új funkcionális regresszió. Egy már elkészült, a megrendelő számára hozzáférhető, ellenőrzött aláírt APK-t tesztjelöltként add át akkor is, ha a hivatalos publikálást a régi független hiba vagy külső review blokkolja. Ehhez a meglévő kiadási kapuk módosítása fölösleges. [R01 smoke-futás](https://github.com/elizerpist/hajnal/actions/runs/47668612160/job/146146652269) · [A jelölt és a hash tárolása](../../../scripts/stage_human.sh) · [Kiadási workflow](../../../.github/workflows/hajnal-ci.yml)

**Átadáskor** add meg a letölthető, commitazonosítós `.apk`-t, a teljes alkalmazás-SHA-t, az APK SHA-256-át és az Actions-futást. Publikált release-nél ellenőrizd a közvetlen letöltés bájtjait. Privát draft esetén az adott SHA rögzített APK-ját és a `candidate.json` hash-ét használd. A tulajdonosnak közvetlenül elérhető fájlt vagy ellenőrzött letöltést adj, a publikáció státuszával. A draft várható publikus URL-je és egy Actions ZIP-link nem telepíthető átadás. Ha az aláírt fájl tényleges kézbesítése is blokkolt, nevezd meg az akadályt.

Az APK és az azonosítók átadásával az agent köre véget ér. A tulajdonos ezután telepíti a jelöltet, saját telefonján tesztel és visszaküldi a naplót. A következő változtatásról ő dönt.
