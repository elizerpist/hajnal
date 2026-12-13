# Hajnal · Napi reflexió V3 finomhangolás

## Kiindulás és hatókör

A v141 forrása `699a88126d48b0a52a2efaea4e19285d742a4a72`; a ráépülő átadási journal `8e5a136269b2e9393e2933f8a211fcfa44210953`. A telefonos észrevételekhez nem áll rendelkezésre külön igazolt telepített SHA. A v141 javította az elérhetetlen harmadik oldalt, de a mostani tünet más: a 3. oldal megnyílik és aktív gyakorlat mellett is azt írja, hogy nincs. A korábbi tapos lépésjelzőt a tulajdonos visszavonta. A billentyűzetes fókuszrajzot jóváhagyta. Meglévő háttér és stílus referenciák a `docs/prototypes/napi-reflexio/v2/` mappában, különösen `Hajnal-Reflexio-04-hangmemo-menu.png` a hangfelvételekhez. A képek vizuális irányt adnak, nem pixelpontos átvételi kritériumok.

Ne nyisd újra az Ösvényt, onboardingot, biometrikus szabályokat vagy a kész hangmemó-átnevezést. Tartsd meg a Hajnalra korlátozott Android backup és eszközköltöztetési tiltást, a kézi export/importot, a szöveg nélküli hangreflexiót, a dátum-/időszak-szabályokat és a meglévő mentés/jutalom eseményeket. Az összes alkalmazásadat teszteléséhez szintetikus mentéseket használj.

## 1. Aktív gyakorlat látható a 3. oldalon

Kövesd végig a Gyakorlat képernyő által mutatott aktív rekordtól az adott napi reflexió megnyitásán, állapotán és gyakorlat-pillanatképén át a renderelésig. A v141 `ReflectionRepository.open` a ma, még aktív időszakban, befejezetlen és üres snapshotos draftot megnyitáskor kezeli; az ID szerinti megnyitás, a már nyitott wizard és a más útvonalon újranyitott mai draft ettől eltérhet. Ezek hipotézisek, nem a telefonon igazolt okok. Először készíts hibázó integrációs tesztet a valódi aktiválási és megnyitási útvonalon; ne több új próbafixet egyben.

Mai, befejezetlen reflexióban a releváns aktív gyakorlat címét, tartalmát és válaszlehetőségeit mutasd. Fedj le aktív gyakorlatot már nyitáskor, illetve a draft után aktivált gyakorlatot újranyitással és, ha a felület engedi, ugyanabban a munkamenetben. A már válaszolt snapshotot és a lezárt/régebbi reflexió történetét ne írd át; a hiányzó aktív gyakorlat üres nézete és a befejezés maradjon elérhető. Mentés/aktiválás közbeni hiba ne legyen összetéveszthető a valódi üres állapottal.

## 2. Vízszintes lapozás slide animációval

A jelzőcsíkok vizuálisak és nem kattinthatók. Balra húzás a következő oldalt jobbról hozza be, az előző balra fut ki; jobbra ennek fordítottja. Kicsi vagy visszafordított húzás térjen vissza ugyanarra az oldalra. A CTA-s oldalváltás is ugyanazt a konvencionális átmenetet használja, megtartva a meglévő mentési/skip jelentést. Egy gesztus csak egy oldalt léptethet. Ne konkuráljon függőleges görgetéssel, az editor kijelölésével, a rail görgetésével vagy rendszer-visszagesztussal. Felvétel vagy folyamatban lévő mentés esetén maradjanak a meglévő őrök. Az animáció ne remountolja az editort, ne váltson duplán és ne hozzon létre kész reflexiót, eseményt vagy jutalmat puszta lapozásra. A csökkentett mozgás rendszerbeállítását tiszteld.

## 3. Billentyűzetes fókusznézet és réteghatárok

Ugyanaz a jegyzet, ugyanaz a szerkesztő, két megjelenés. Nem külön route és nem a billentyűzet takarja el az elemeket.

- **Billentyűzet nélkül:** marad a jóváhagyott teljes oldal: fejléc, dátum és jelzőcsíkok, nagy szerkeszthető cím, kérdésajánló, bekeretezetlen szöveg, hangmemók, mikrofon-FAB, alul „Mentés és tovább” és „Kihagyom”.
- **Írás közben:** egy keskeny fejléc (vissza, „Napi jegyzet” vagy a beírt cím, jobbra „Kész”), alatta a szabad írófelület; közvetlenül a billentyűzet fölött egyetlen formázósáv. A dátum/navigációjelző, a kérdésajánló, hangmemók, FAB és alsó CTA-blokk ténylegesen kikerül a helyfoglalásból és a fókuszsorrendből. A színpaletta csak kérésre nyílik a rail fölé. „Kész” a gépelést zárja le: nem ment explicit módon és nem lapoz. A piszkozat, kurzor/kijelölés, IME-kompozíció és értelmes görgetési pozíció maradjon meg.
- Egy komponens koordinálja az adott ablak IME-insetjét, látható nézetét és safe area-ját; ne legyen két, egymással versengő resize/eltolás. Az editor, képernyőváltás és billentyűzet fölötti rail legyen elkülönített, stabil réteg; a dísz ne mérje újra képkockánként a szerkesztőt. A sáv kövesse a rendszer tényleges mozgását le- és felfelé, csukáskor ne tapadjon meg az alján és ne tűnjön el egy képkockával később hirtelen. Az alsó CTA és memók csak a visszatérő helyre ússzanak be; ne utazzanak külön állandó gombblokként az IME tetején. Ne dupla insetből vagy fix billentyűzetmagasságból számolj. Flutter kiinduló dokumentáció: https://api.flutter.dev/flutter/widgets/MediaQueryData/viewInsets.html . Ha a célplatform csak végértéket közöl és így telefonon megakad, itt használj az adott platformon dokumentált rendszeranimációt; ne állíts tökéletes szinkront csak widgettesztből.
- Ellenőrzés: gyors oda-vissza nyitás, rendszer Back/gesztus és „Kész”, hosszú jegyzet, cím→törzs fókuszváltás, palette megnyitás, keskeny viewport/nagyobb betű, eltérő Android IME és iPhone. A hardveres billentyűzet ne ragadjon bele a virtuális IME-állapotba. Ne hagyd eltűnni biztonsági felvételvezérlést aktív felvétel közben.

## 4. Közös artwork az íróoldalon is

A Hangulat és Gyakorlat már témázható hajnal SVG-jét használd a Napi jegyzeten. Lágy, közös háttér, nem külön doboz és nem fehérre levágott footer. A teljes nézetben az alsó CTA mögé is olvadjon bele; fókusznézetben csak finoman látszódjon az írófelület alsó részén, megfelelő szövegkontraszttal, ne kússzon be a billentyűzet rétegébe. Ne süss új fix színkészletet az assetbe.

## 5. A Napi jegyzet saját mentett címe

A címsor szövege helyben szerkeszthető: tap → kurzor és szövegbevitel, ne külön átnevező dialógus. Azonos címet használjon normál és fókusznézet, és visszanyitáskor ugyanez látszódjon; a Történetem meglévő reflexiós címhelyén is az egyéni cím jelenjen meg, ha van. Üres/whitespace esetén a `Napi jegyzet` alapcím látszik, ne mentsd bele automatikusan a törzsbe; régi bejegyzéseknél a jelenlegi címfallback működjön. A reflexió rekordjához tartozik, nem a hangfelvételhez. Hosszú címmel se boruljon a fejléc. A cím ne változtassa meg a jelenlegi teljesítési/jutalom feltételeket.

Vizsgáld meg előbb a meglévő támogatott perzisztencia- és backup-modellt. Ne rejtsd a címet formázott törzsbe, idegen mezőbe vagy naplófájlba. Ha külön oszlop szükséges, dokumentáld és kérj jóváhagyást a szűk additív migrációra még a kiadás előtt; ne állj meg emiatt a többi hét ponttal. Megtartandó a v20 fixture; a migrációt elfogadás esetén szintetikus nem üres v20 adatokkal, mentés/visszanyitás, régi fallback, export/import és CI schema-gate ellenőrzéssel vezesd át. A migráció vagy az új title round trip nélküli buildet ne állítsd be teljes V3-ként.

## 6. Színindikátorok

A betűszín és a kiemelés ikon alatti csík külön-külön az adott formátum érvényes színét mutatja, nem csak a legutóbb megnyitott paletta színét. Palettaválasztásra azonnal frissüljön. Kijelölés/kurzormozgás, formátum törlése, alapértelmezett vagy vegyes kijelölés esetén se maradjon stale szín: semleges/vegyes állapot és elérhető jelentés. A paletta felfelé nyílik, és megőrzi a kijelölést.

## 7. Appváltó adatvédelmi takarás

Az egész Hajnalra érvényes, nem csak a Reflexióra. Az appváltó pillanatképén kizárólag témához illő appháttér + középen áthúzott szem ikon legyen, ne spinner, ne elmosott vagy egy képkockára felvillanó napló. A meglévő lock/obscured mechanizmus és PIN/biometrikus szabály marad; a takarás jelenjen meg már az OS-mintavétel előtt, visszatéréskor csak az érvényes belépési feltétel mellett oldódjon. A brand-takaró réteg nem helyettesíti a hitelesítést.

Androidon és iOS-en ellenőrizd a natív lifecycle/snapshot határt, ne csak a Flutter késői paused eseményére bízd. Android API 33+ recents-only screenshot tiltás és a theme fallback megfontolható, de launcherfüggő, valódi Recentsben tesztelendő; ne ígérj tetszőleges thumbnailt minden launcherre. Régebbi verzión/egyéb fallbacknél az adatvédelem első, az OS semleges takarása jobb, mint a tartalom. Ne kapcsold le indokolatlanul az előtérbeli képernyőképet; ha valamelyik fallback ezt is érinti, dokumentáld még az átadás előtt. iOS-en a tényleges scene snapshot előtt natív fedés, helyes scene/ablak tulajdonlással. Teszt: gyors appváltás írás és nyitott billentyűzet alatt, visszalépés, lock ki/be és biometrikus ablak; ne villanjon tartalom, ne legyen örökre rajta a fedés. Források: https://developer.android.com/reference/android/app/Activity#setRecentsScreenshotEnabled(boolean) és https://developer.apple.com/library/archive/qa/qa1838/_index.html .

## 8. Hangmemókártyák és menü

A `Hajnal-Reflexio-04-hangmemo-menu.png` legyen a vizuális referencia. Világos, jól lekerekített, a ⋮ gombhoz igazodó popup, vékony elválasztó az Átnevezés és Törlés között, lila ceruza és tompa bordó törlés sor; ne a default szögletes Material-menüt használd változatlanul. A kártyákon finom levendula→halvány rózsaszín gradient a jelenlegi színprofilban, a szerepszínek máshogy témázhatók. Megmarad a hullámdísz, lejátszás/időtartam, név és a két meglévő művelet. A menü keskeny képernyőn és nagy betűvel is kifér vagy áthelyeződik, a törlés meglévő megerősítése változatlan.

## Ellenőrzés és átadás

Futtass célzott widget/SQLite/integrációs teszteket a fenti kétféle practice belépésre, a mentett címre, érintés és lapozás állapotmegőrzésére, valamint IME/safe-area elrendezésre és popupra. Rövid képernyőfelvétel vagy egymást követő frame-ek mutassák a billentyűzet fel/le és a slide irányt; az appváltót külön ellenőrizd fizikai eszközön. A szimulált insets/Flutter render eredményt ne címkézd fizikai Android/iPhone ellenőrzésnek. A képi referencia ne okozzon pixeligazítási hurkot.

A munkát külön feature ágon pushold, a journalból legyen kideríthető a pontos build, a javított/nyitott nyolc pont és ami telefonon még nem volt mérhető. Csak az egyeztetett teljes kör és zöld gate után egyetlen aláírt, rátelepíthető HUMAN APK-t adj, az új build commitjával, APK SHA-256-tal, elérhető letöltési linkkel és journal linkkel. Ha kiadási blocker van, a pontos hiba és Actions-link elég; ne indíts sorozatos buildet.
