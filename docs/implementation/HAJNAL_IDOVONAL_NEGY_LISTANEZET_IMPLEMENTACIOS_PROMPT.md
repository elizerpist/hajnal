# Hajnal · Történetem: négy teljes idővonal-listanézet

**Feladat:** implementáld mind a négy választható listanézetet, ne válassz helyettünk egyet. A jelenlegi lista maradjon meg változatlan alapértelmezésként. Az idővonal külön feladat: ne módosítsd a térképet, assetjeit, a v19 migrációt vagy a kiadási kapukat.

**Bázis:** `dd113190ad7859151db34cc45987059785dff578` (az idővonal ekkori kódja és a legutóbbi 16×16 jelölt forrása). A design ág ezt örökli. Az implementációhoz új feature ág induljon a starterben megadott, tervet is tartalmazó commitról.

## Források és prioritás

- [Az eredeti A/B/C képernyőterv](../prototypes/HAJNAL_IDOVONAL_A_B_C_MINTA.png) a három új nézet vizuális referenciája. Nyisd meg. A valódi appfotó jellegű kép **terv**, nem működő appból vett bizonyíték. A szerkezet, a vizuális hierarchia és a három változat megkülönböztethetősége kötelező; a képpontos pozíció, betűméret, mintaszöveg, dekorvonal és az A képen látszó hónapsáv-nyíl nem szerződés. A képen még nincs rajta a most kért nézetválasztó. A meglevő stílustokenek és az alábbi viselkedés az irányadók.
- Olvasd az `AGENTS.md` vonatkozó részeit és a [jelenlegi idővonalszűrés specifikációját](HAJNAL_IDOVONAL_SZURES_IMPLEMENTACIOS_PROMPT.md). A Flutter-specből csak a Történetem részt, a kódból az érintett `lib/features/history/` prezentációt és alkalmazási réteget, `lib/core/theme/history_visual.dart`-t, valamint a releváns `test/history/` teszteket nézd át. Ne auditáld újra a térképet vagy a teljes projektet.
- A meglévő szerződés forrása: `HistoryController.visibleEvents(period)` és `toggleFilter`; `HistoryPage` + `_HistoryChapter` (hero, időszak, váltó); `HistoryEventList` (lista és kártyaműveletek); `HistoryCalendar` (külön naptárútvonal és napválasztás); `HistoryEventAppearance` (ikon, szín, felirat). A jelenlegi Flutter tesztek az eddigi működés kontrolljai.

## Hero: Lista elrendezése

A **Történetem hero** területén legyen egy külön, kompakt, menüt nyitó gomb, csak az Idővonal módban. Kapjon egyértelmű „Lista elrendezése” címkét (szűk helyen ikon és tooltip/semantics is jó), és a felugró menü mutassa a kiválasztott elemet:
1. **Eredeti**
2. **Hónapsáv**
3. **Dátumgerinc**
4. **Hónapmutató**

A jelenlegi Idővonal/Naptár kétállású váltó, vissza gomb, „Számokban” és a szűrők maradjanak külön vezérlők. A választás a megnyitott Történetem képernyőn közös az időszakok között, naptárba és vissza váltáskor megmarad. Első megnyitáskor Eredeti; ehhez ne vezess be tartós preferenciát, új DB-mezőt vagy migrációt. Elrendezésváltás ne válasszon másik időszakot és ne törölje a szűrőt. A függőleges lista indulhat a tetejéről, ha eltérő szerkezetre vált; ne másolj nyers pixel-offsetet a különböző méretű listák közé. Ne vezess be emiatt új görgetéspozíció-tárolót.

## A négy nézet

**Eredeti:** a jelenlegi egybefüggő lista, bal oldali vonal, körikonok, kártyánkénti dátum. Ne alakítsd át napcsoportos listává, és ne változzon a meglévő elrendezése azon túl, amennyi helyet a hero menü igényel.

**A · Hónapsáv:** kompakt, lilás, egyértelmű év+hónap sáv a lista elején; az aktuális hónap sávja a lista görgetési tartományának tetején marad, és a következő hónap leváltja. Egy naphoz egy könnyen olvasható fejléc (pl. „Január 14. · kedd”), alatta annyi külön eseménykártya, ahány esemény van. Az ikonok és kártyák megtartják a jelenlegi jelentésüket; a nyomtatott dátumot nem kell minden kártyán megismételni. A hónapsáv nem második menü.

**B · Dátumgerinc:** hónapcím választja el a hónapokat. A bal oldali keskeny sávban nagy napszám és rövid hétköznapnév; a jobb oldalon a kártyák. Ugyanaz a nap csak egyszer szerepel a gerincen, a finom vonal/kapocs kapcsolja hozzá az aznapi kártyákat. Nem kell a vonalat pixelenként a képhez igazítani; a közös naphoz tartozás legyen egyértelmű. Keskeny kijelzőn inkább a gerinc egyszerűsödjön, ne tűnjön el az esemény címe vagy az ikon.

**C · Hónapmutató:** A-hoz hasonló napcsoportok, év+hónap címek, a jobb szélén külön keskeny hónap-index. Normál görgetéskor kövesse, melyik hónap van a nézet tetején. Húzással és koppintással közvetlenül a kiválasztott hónap első látható eseményéhez/fejlécéhez ugorjon **ugyanebben a teljes listában**. Legyen hosszan görgethető natív lista, ne szűrj hónapra, ne lapozz külön hónapképernyőre, és ne nyisd meg a naptárt. A fogantyú vagy aktív jelzés teljes, helyi hónapnevet (és szükség esetén évet) mutasson; ne az ismétlődő kezdőbetű legyen az egyetlen jelzés. Készítéskor a stabilan látható keskeny sáv jó, nem kell automatikus eltűnést, animációt vagy saját fizikai görgetést építeni. A sáv ne fedjen kártyát vagy kártyagombot. Rövid listán egy elérhető hónapnál nincs értelmetlen húzás; többéves időszakban az index ne vágja le az éveket: év-hónap kulcsok, hosszú időszaknál az aktuális év hónapjai és egy kompakt évválasztás, vagy ezekkel egyenértékű elérhető megoldás. A jelölés a szűrés után meglévő hónapcsoportokra mutasson; találat nélküli hónap ne legyen téves ugrás célja. A sáv használható legyen képernyőolvasóval is (a hónapválasztásnak legyen névvel ellátott művelete).

## Adat, állapot és lusta render

- Mind a négy nézet ugyanazt a már rendezett `visibleEvents(period)` listát kapja. Az év-hónap és nap szerinti megjelenítés csak fejlécet/rendező vizuális sort ad: nem válogat eseményeket, nem rendezi át az azonos napi kártyákat, nem vonja őket össze. Az app meglévő naptári napértelmezését használd, ne csoportosíts UTC string vagy lefordított hónapnév szerint. Az évhatár sem moshat össze két januárt. Kezdő- és zárójelölők ugyanúgy látszanak, mint régen.
- Az aktuális egytípusos szűrő, ikonról kapcsolás, törlés, időszakokon át megmaradó scope, a szűrt eseményszám és a teljes időszakot számoló „Számokban” összesítés változatlan. Üres szűréshez a meglévő üres állapot kerüljön, ne üres fejezetek. A naptár UI, napválasztás/ugrás, jelölések és szűrt naplista szerződéséhez ne nyúlj.
- Egy közös, meglévő kártya- és műveleti komponens: az eseményrészlet, szerkesztés, gyűlés megnyitása, törlés/visszavonás, típusikon és állapot ne legyen négyszer lemásolva. Csak azt emeld ki a `HistoryEventList`-ből, ami közös, és őrizd meg a naptár meglévő hívását. A rendezett eseménytípus + forrás-ID maradjon stabil kulcs; a jelölőknek és a fejléceknek is legyen ütközésmentes kulcsuk.
- A/B/C számára készíts egyszerű, közös sorleírást és hónap→első sor indexet, adatrevízió/szűrés/időszak változásakor. Könnyű adatsorok előállítása rendben van; kártya-widget, dialog/body vagy rich-text fölösleges előépítése nem. `ListView.builder`/`SliverList` vagy egy ezekkel egyenértékű indexelt lazy viewport. A napi blokk ne legyen előre kirenderelt `Column` az összes aznapi kártyával sem. A vízszintes `PageView.builder` maradjon lazy, és csak a kiválasztott variáns legyen mountolva. Nincs új SQL, újraszűrés/csoportosítás, tömeges GlobalKey vagy teljes listabejárás görgetési képkockánként.
- C: a hónapugrás valódi logikai sorindexet célozzon változó sor- és fejlécmagasság mellett is; ne fix pixelbecslésből számoljon vagy egy még nem felépült kártya contextjétől függjön. Használd a projekt meglévő mechanizmusát, ha tényleg alkalmas. Ha nincs, egyszerű indexelt, lusta megoldás vagy indokolt, kis körű prezentációs függőség fér bele; ne húzz be rendszerszintű refaktort és ne építs saját görgetőmotort. Húzás közben csak hónapváltáskor küldj ugrási szándékot. Frissült adatoknál ne maradjon érvényben régi index.

## Minimális ellenőrzés és stop

| ID | Elfogadási feltétel | Bizonyíték |
|---|---|---|
| T1 | Négy választható lista, Eredeti indul; a naptár, a szűrő, az időszak és a meglévő kártyaműveletek megmaradnak | Célzott widget/regressziós tesztek a valódi Történetem belépési ponton |
| T2 | Több esemény egy napon: egy napjelölés és külön kártyák; A hónapfejléce tapad és leváltódik, B a napgerinchez kapcsol, C a változó magasságú éves listában előre és vissza is helyesen ugrik | Widgetteszt ugyanazon fixture-rel, szűrt és évhatáron átnyúló esettel |
| T3 | Hosszú lista lusta; induláskor nem épül fel a teljes év, távoli sor csak megközelítéskor/ugráskor épül; a szűrő és ugrás nem duplikál eseményeket | A meglévő nagy scroll-fixture vagy determinisztikus nagy tesztadat; a felépített sorokat ellenőrizd, ne pusztán a képernyőn látható widgeteket |
| T4 | A/B/C felismerhetően követi a képi koncepciót; keskeny vagy nagybetűs nézetben kezelhető, nincs érdemi levágás/átfedés | Egy képi ellenőrzés nézetenként ugyanazzal a mintával, plusz egy keskeny/nagybetűs kontroll |

Egy célzott fejlesztési kör a T1–T4 kapukra, azután egy összevont helyi ellenőrzés (format/analyze és az érintett tesztek) a jelöltön. Nem kell új 21 részes handoff, külön screenshot-mátrix, pixel-diff, több teljes helyi regresszió vagy egymást váltó dizájnkör. Ha viselkedési hiba van, javítsd és a releváns próbát ismételd; **ízlésbeli párpixeles eltérés miatt ne kezdj újabb kört**. Ha valódi akadály marad, nevezd meg konkrétan a hibát és állj meg, ne változtass más funkción. Commitold és pushold az implementációt, és add meg a commitot, a T1–T4 státuszt és a bizonyítékokat. Ez a feladat nem kér APK-buildet vagy kiadást; azt csak külön felhasználói kérésre indítsd.
