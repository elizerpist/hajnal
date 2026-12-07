# Hajnal R04 – Pályarajz, gyors belépés és egyetlen térképnapló

## Cél

A Mérföldkövek a Kezdőlapról gyorsan nyíljon meg. Mentett és frissen lerakott állomás vagy útlapka jelenjen meg a térképen, léptetéskor is folytonos utakkal. A debugpanel egyetlen görgethető naplóterületet és egyetlen **Másolás a vágólapra** gombot adjon. A tulajdonosnak elég legyen megnyitnia a térképet, elvégeznie néhány műveletet, majd a panelből kimásolnia az eredményt.

A normál alkalmazás belépési útján dolgozz. Az alap a `build/starter` aktuális feje, a telefonon vizsgált APK [`3b499eb`](https://github.com/elizerpist/hajnal/commit/3b499eb99a1167488c50d0c87f94180ebe25bb4a). Olvasd végig a [vizsgálati naplót](TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md). A [korábbi R03 ellenőrzés](../../../evidence/r03-acceptance.md) megmutatja, mit fedtek le a helyi próbák. A tartós jutalomállapot és a rétegek szerződését az [alkalmazásspecifikáció 5. és 14. fejezete](../../HAJNAL_FLUTTER_SPECIFIKACIO.md) adja.

## Folytatás a meglévő munkafában

A helyi `.worktrees/erdo-v6` munkafában, a `feat/map-r04` ágon használd a megkezdett `evidence/r04-acceptance.md` jegyzéket, és kezdd el az implementációt. A korábbi helyi bizonyítékokat őrizd meg. Az R04 részfeladatait egymás után végezheted el, és helyben rögzítheted az elkészült munkát a folytatáshoz. Ez az `AGENTS.md` munkaszakaszokra vonatkozó szabálya szerinti engedély a részfeladatok azonnali megvalósítására a teljes R04 részeként. A kész jelöltben együtt szerepeljen a pályarajz, a gyors belépés és az egyetlen térképnapló.

Kezdd az éles rendererrel. A közös festő kapja meg az adott pályaelemhez már elkészült képet, és azon az útvonalon legyen mérhető a valódi rajz is. Erre építsd a belépés előkészítését és a műveleti naplót. A részfeladatokhoz az átvételi jegyzék kész. A tesztcsomagot és a HUMAN-buildet a kész változtatásnál futtasd összevontan.

## 1. Pályarajz helyreállítása

- Tartsd meg a közös, 128 egység/cellás talajrajzot, a kamera vetítését, a cella-, él- és sarokrészek összeállítását, valamint a mentés utáni együttes publikálást. A mentett világ, az állomások helye és a készlet továbbra is az egyetlen meglévő tranzakciós úton változhat.
- A [`20eae24` javítása](https://github.com/elizerpist/hajnal/commit/20eae243df0abcc065048f9e3bcee59396f339bb) a bundle-ből a hívó oldalon olvas, és csak SVG-szöveget ad a dekódolónak. Tartsd meg ezt az izolátumhatárt. Az asset olvasó a bundle és a feloldott asset azonosítóját kezeli. Az izolátum bemenete értékadat, amely nem tart magával Flutter-környezetet vagy cache-t. A futó képeknek életciklussal rendelkező megjelenítési tulajdonosa legyen, a kompakt és teljes képernyős nézet ugyanazokat az előkészített képeket érje el.
- A látható pályarajz függőségeit az aktuális `BoardFrame` alapján kérd. A közös renderer egyetlen úton oldja fel a valóban szükséges talaj-, út- és állomásképeket. Szűnjön meg az aktuális föld-SVG kétszeri előkészítése a vektoradat-cache és a megtartott képkatalógus között. A kártyakép, álló dísz, mozivászon vagy egy másik állomás készültsége külön kezelhető. Egy feloldatlan mellékasset mellett a többi kész útnak és állomásnak meg kell jelennie. A régi mentéshez rendelt hiányzó pályaképnek legyen rövid, azonosítható hibaállapota és célzott újrapróbálása.
- Az előkészítés legyen assetenként összevonható. Közben haladó kameránál vagy új revíziónál csak a még aktuális eredmény válhat láthatóvá. Tartsd életben az aktuális képkocka képeit az új erőforrások feloldásáig. Távozás és módváltás esetén érvénytelenítsd az elavult publikálást, és szabadítsd fel a ténylegesen már nem használt képeket. Alaprajz, előnézet és kész lapka ugyanazt a kapu- és koordinátaszerződést használja. Az illesztési próba továbbra is a tényleges útszínt ellenőrzi.

## 2. Belépés a Kezdőlapról

A `Dashboard` Mérföldkövek akcióját az app `_openWater` metódusa fogadja. Létrehozza a vezérlőt, majd nyitja a route-ot. A belépés műveletazonosítója és kezdőidőpontja a Kezdőlap akciójánál, a vezérlő létrehozása előtt keletkezzen, és a route-on keresztül kerüljön a mérés többi pontjához. Ugyanez a mérés kövesse a route indulását, az első használható felületet, az első pályaállapotot, a szükséges geometria és képek készültségét, majd az első tartalmas rajzot. A párhuzamos szakaszok időbélyegei maradjanak külön, hogy az egymással átfedő időket ne adjuk össze.

A hideg út jelenleg a `WaterBoardView._loadForest` hívásból szinkron `ForestBlockCache.prepare` munkát végez. Az adott katalógus 2480 sablonkulcsot jár be, többek között útvonalmetszésekkel és kontúrmintavétellel. Utána egy teljes képcsoport feloldására vár. A nehéz, katalógustól függő geometriát az assetek előállításakor generáld a meglévő katalógusból. A csomagba verziózott cella- és peremadat kerüljön. A futó app a látható jelenethez szükséges részeket olvassa és illeszti össze. Az előállító használja az eddigi geometriai szabályokat. A generált adat újra előállítható legyen, és a build ellenőrizze az aktuális katalógushoz tartozását. A mentett seedből származó világhelyi változatosság a jelenet összeállításakor maradjon meg.

A route váza, a vissza gomb és a kezelők az assetektől függetlenül reagáljanak. Az első tartalmas rajzhoz csak az adatállapot és a látható, szükséges pályaelemek kerüljenek az elsőbbségi sorba. Meleg visszalépés és kompakt–teljes képernyős váltás használja újra az előkészített adatot és képeket. A napló jelezze az üres, még betöltődő, hibás és tartalmas pályát. Csak az adatállapotból igazoltan üres pálya zárulhat sikeresen nulla elemmel. A gyártási cél a gyors, használható belépés és a gyors első pályarajz is.

## 3. Egy művelet a koppintástól a rajzig

Egy elfogadott gesztus vagy billentyűs akció egy műveletazonosítót kapjon. Az érintés kezdetének ideje opcionális külön mező. A késés alapja a koppintás felengedése, billentyűs vagy akadálymentes aktiválásnál az akció időpontja. A benyomva tartás hossza ne növelje az alkalmazás késését. A napló a Kezdőlaptól a teljes térképszerkesztési, képnéző- és panelútvonalat lefedi.

| Hol keletkezik a mérőpont? | Mit jelentsen? |
|---|---|
| Kezdőlap vagy térképi kezelő | Elfogadott bemenet, művelettípus, cél. A handler kezdetéig külön idő mérhető. |
| Vezérlő és repository | Szerkesztés vagy kamera alkalmazva, lerakásnál tranzakció és állapotpublikálás. Műveletazonosító, világ-, kamera- és szerkesztési revízió, út- vagy állomásazonosító. A repository csak a saját részidejét jelenti. |
| Erőforrás-előkészítés | Az adott művelethez szükséges asset és geometria kész, gyorsítótár-találat vagy konkrét hiba. A már kész képnél ne legyen mesterséges várakozási szakasz. |
| Térképi festő | Az egyező célon, egyező revízióval, a látható területen a megfelelő út- vagy állomásgrafika rajza sikeresen be lett adva. A `ForestPictureCatalog.draw` tényleges eredményét használd. Lerakásnál a mentett lapka számít, kijelölésnél és forgatásnál az érvényes előnézet, léptetésnél az új kamerával rajzolt tartalom. |
| Megjelenítő felület | A panel első használható képkockája, a kép első tartalma, illetve a kép bezárása után az első látható, érintést fogadó térkép. A route befejezése külön időpontként jelenhet meg. |

A `world_boundary`, a látható cellák listája és a `targetVisible` alapján következtetés helyett a rajzot kiadó réteg jelentsen. A festő képkockánként a függő műveletekhez gyűjtsön csak, és a kész képkocka végén egyszer zárja le a saját jelzését. Az állomásrajzot különböztesd meg a talajtól vagy a címkétől. A gyors, összevont, felülírt vagy elutasított műveletek kapjanak egyértelmű eredményt. A cél kikerülése a nézetből, az assethiba és a hiányzó rajz eltérő állapot. Lejárathoz csak függő művelet használhat egyszeri ébresztést. A hiba sorában az utolsó elért szakasz látszódjon. A megérkezett, de elavult jelzés a régi műveletet se írja át utólag sikerre.

A rövid exportban az alkalmazás monoton óráján mért **Koppintás → rajz beadva** idő és a releváns részidők szerepeljenek. A GPU raszterizálása akkor kerülhet egy művelet mellé, ha közös képkocka-azonosító ezt tényleg igazolja. A fizikai panel megjelenését csak arra alkalmas platformmérés állíthatja. A normál diagnosztika sem teljes képkockát, sem minden festést nem olvas vissza. A vizuális ellenőrzés a pixelpróbában és a tulajdonos telefonján történik.

## 4. A térképnapló felülete és másolása

A meglévő terminálgomb egy **Térképnapló** című párbeszédablakot nyit. A cím mellett a bezárás, alatta egyetlen görgethető műveleti lista, alul rögzített **Másolás a vágólapra** gomb. A korábbi fülek, szűrők és másolási útvonalak kikerülnek. A lista a tényleges művelet nevét, eredményét, teljes idejét és legfeljebb az arra jellemző részidőket mutatja. Művelet hiányában az üres állapot szövege jelenik meg. Másoláskor ugyanaz a lista kerül a vágólapra, rövid fejléccel és szövegként, a megnyomás pillanatában kimerevítve. Az eredményről rövid **Másolva** visszajelzés jár. A [minta](terv/r04-terkepnaplo.png) a felületet mutatja szemléltető időkkel.

A telefonos diagnosztikát támogató build az első belépéstől automatikusan megtartja a térkép utolsó műveleteit memóriában. Ehhez külön rögzítésindítás, leállítás vagy időablak választása nem kell. Üresjáratban a kamera animációja, álló HUD, képkocka vagy újrafestett panel nem ad sort. A napló egészét csak kész művelet vagy valódi eredményváltozás frissíti. A közös `DiagnosticFrameTimings` segéd más funkciókban használható marad, ennek a panelnek az exportjából kikerül a párosítatlan képkockaáram és a HUD-eseménypuffer.

A javasolt korlát **32 lezárt művelet és legfeljebb 8 KiB UTF-8**. A legutóbbi belépés teljes sora maradjon meg ezen belül, ha a többi régebbi művelet már kikerült. A korábbi sorok kiesett darabszáma szerepeljen a fejlécben. A még függő művelet egyszer, a másoláskori állapotával szerepelhet. Az export rekordhatáron rövidüljön. A build SHA, rövid sémaverzió, képernyőmód, cél, részidők és rövid hibakód elegendő. Személyes adatok, teljes stack trace és ismétlődő `unknown` mezők kikerülnek. Egy 10–20 másodperces próba eredménye egyszerre beilleszthető.

## Rétegek és átvétel

A `BoardDiagnostics` vagy a belőle kivált kis műveleti napló tulajdonosa a mérés életciklusának és a szövegformátumnak. A Kezdőlap navigációs rétege adja át a belépés azonosítóját, a vezérlő és a repository a meglévő parancsokat és tranzakciókat használja, a renderer az erőforrások és a képkocka tényét jelenti. A debugpanel a kész modellt olvassa és a meglévő vágólapadaptert használja. Domainkódba asset, UI vagy diagnosztikai megjelenítés nem kerül.

| ID | Átvétel a kész jelöltön | Státusz |
|---|---|---|
| R04-1 · Pályarajz | A csomagolt, éles assetútvonalon indul egy mentett pálya. Megjelenik az állomás és az út. Friss lerakáskor a mentett lapka látszik, léptetéskor a valódi útpixelek illeszkednek Basic és Extended módban, lapos és perspektivikus nézetben. Mellékassethibánál a többi rajz megmarad. Egy natív belépési próba csomagolt assetbundle-lel fut a meglévő ellenőrzésben. | Tervezve |
| R04-2 · Hideg és meleg belépés | Egy vezérelt hideg belépés a Kezdőlap valódi gombjáról méri az első felületet és a tartalmas első rajzot. Üresjárat után meleg visszanyitáskor érvényesül a cache. A képernyő és a lapkaműveletek útján a teljes sablongyártás hívásszáma nulla. | Tervezve |
| R04-3 · Műveleti jelút | Egy lapka és egy állomás a normál parancstól az egyező rajzig kap eredményt. A hibás asset, üres vászon vagy csak HUD-festés esetén hiányzik a sikeres rajz visszajelzése. | Tervezve |
| R04-4 · Egy másolás | Egy logterület, egy másoló gomb. Tétlenség és háttér-újrafestés alatt a sor- és bájtszám változatlan. Az export a listát adja, legfeljebb 8 KiB. Gyors egymás utáni akciók vagy bezárás közben a megmaradó sorok a tényleges eredményt jelzik. | Tervezve |

A [`d111c1f` Android-futása](https://github.com/elizerpist/hajnal/actions/runs/47723105231) az egyszeri `+1 lapka` készletellenőrzésnél állt meg. A teszt a felirat alapján talál, majd ellenőrzi az engedélyezettséget és a képernyőn belüli helyet. A felirat külön szemantikai elem is lehet, ezért a feliraton látott `clickable=false` önmagában kevés a hiba megállapításához. Az egyszeri koppintás előtt keresd meg a ténylegesen működtethető vezérlőt, és ellenőrizd a kiválasztott lapkatípust. A koppintás után a handler, az `add` parancs és a megfelelő készletsor változása mutassa meg, hol szakad meg a jelút. A próba továbbra is egyetlen koppintásra pontosan egy tartós növekményt kérjen. Ennek megállapításai a kész jelölt összevont ellenőrzésébe tartoznak, a pályarajz megvalósítása közben lehet haladni.

A kész változtatás ellenőrzéséhez használd az érintett meglévő próbákat. A kiadásra szánt commit kerüljön a `build/starter` ágra, ahol a normál push indítja a HUMAN-futást. A jelölt átadásakor add az előző verzióra telepíthető, aláírt HUMAN APK közvetlen letöltését vagy fájlját, az alkalmazás SHA-ját, az APK SHA-256-át és az Actions-linket. A fizikai átvétel a tulajdonosé. Ő nyitja meg a Mérföldköveket, ellenőrzi az állomásokat és lapkákat, elvégez egy lerakást és léptetést, majd az egyetlen gombbal kimásolja a naplót. Ezt követően kerülnek az eredmények a közös journalba.
