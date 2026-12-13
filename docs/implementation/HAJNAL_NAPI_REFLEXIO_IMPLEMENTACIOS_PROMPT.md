# Hajnal · Napi reflexió vizuális finomítás

## Referencia és határ

A jóváhagyott PNG-k a vizuális irány és az információs hierarchia referenciái: [1. Hangulat](../prototypes/napi-reflexio/Hajnal-01-hangulat.png), [2. Írás](../prototypes/napi-reflexio/Hajnal-02-iras.png), [2. Írás billentyűzettel](../prototypes/napi-reflexio/Hajnal-02-iras-billentyuzettel.png), [3. Gyakorlat](../prototypes/napi-reflexio/Hajnal-03-gyakorlat.png). A billentyűzet illusztráció; a felhasználó saját billentyűzete marad. A PNG-kből ne készíts teljes képernyős háttérképet. A natív méretezés, a meglévő komponensek és a betűméret alkalmazkodhat. Nincs pixelpontos átvétel, golden-egyezési kényszer vagy pixelhangolási ciklus. A működés és adatkezelés tekintetében a jelenlegi app a kiindulás.

A meglévő **Hangulat → Írás → Gyakorlat** folyamatot finomítsd a választott appalapon. Ne építs új szerkesztőt, ne változtass adatbázissémát, meglévő rekordokat, idővonal-eseményeket, gyakorlatválaszok jelentését vagy jutalmazási logikát. Maradjon a választott dátum, a visszalépés és a lépések kihagyásának jelenlegi mentési szemantikája. Ne nyúlj a térképhez, appzárhoz, onboardinghoz vagy más szerkesztőképernyőkhöz.

## Három képernyő

1. **Hangulat.** Kompakt közös fejléc és haladásjelző. Balra zárt cím, öt egyforma magasságú, teljes sorban tappolható hangulatválasztó. A kiválasztás szín mellett alakjellel is látszódjon. Maradjon a Tovább és Kihagyom. A finom gerincmotívum az alsó szabad térben legyen, ne fedjen címkét vagy vezérlőt; helyszűkében a dísz engedjen a tartalomnak.
2. **Írás.** Közvetlenül a lapra lehessen írni, doboz, háttérillusztráció és külön üres hangmemópanel nélkül. A szöveg használja ki a fejléc és a keskeny editor rail közti helyet, hosszú tartalomnál görgessen, és a kurzor maradjon a billentyűzet és a rail felett. A dátum és a „Mentés és tovább” legyen könnyen elérhető nyitott billentyűzettel is. Üres szöveggel is lehessen továbblépni a már meglévő szabályok szerint; a csak hangmemót tartalmazó reflexió ne vesszen el.
3. **Gyakorlat.** A gyakorlat neve legyen a fő elem egy egyszerű címke alatt, ne legyen egymásba csomagolt kártya. A meglévő válaszok egyenként teljes sorban tappolhatók. „Hozzáfűzök valamit” nyitja a válaszhoz tartozó opcionális jegyzetet; meglévő nem üres jegyzet ne legyen elrejtve betöltéskor. Maradjon a Befejezés és Kihagyom, illetve a meglévő nincs-aktív-gyakorlat viselkedés.

## Írásindítók

Alaphelyzetben szabad írás. Egyetlen „Adj egy kérdést” nyit opcionális indítót; egyszerre egy kérdés, cserélhető és elrejthető. Példák: „Melyik pillanathoz térsz vissza fejben?”, „Mi segített ma akár csak egy kicsit?”, „Volt valami, amire igent vagy nemet szerettél volna mondani?”. A kérdés nem része a mentett szövegnek. Toggolás vagy csere sose állítsa vissza a kurzort vagy a dokumentum tartalmát. A meglévő bejegyzéseket akkor is változatlanul nyisd meg, ha a korábbi indítók logikája más volt; emiatt nincs migráció.

## Hangfelvétel az editor railben

- Balra fix, feliratos mikrofon: **Hangmemó**. Jobbra fix **Aa** gomb a meglévő formázóeszközökhöz. Keskeny nézetben a formázóeszközök alkalmazkodjanak, a felvétel ne kerüljön a vízszintesen görgethető gombok mögé. A Hangmemó nyitott és csukott billentyűzettel is elérhető. Nem azonos a billentyűzetes vagy appon belüli diktálással.
- A meglévő hangrögzítési, jogosultsági és mentési utat használd. Felvétel alatt a rail jelezze az állapotot, és legyen egyértelmű leállítás. Megtagadott engedélynél vagy megszakításnál maradjon meg az írt szöveg; ne keletkezzen üres memó, és ne induljon párhuzamos felvétel. A mentés és hátralépés aktív felvételnél a meglévő biztonságos lezárást kövesse; ne dobjon el csendben felvételt.
- Csak létező memók jelenjenek meg kompakt lejátszósorban a bejegyzés részeként, a meglévő lejátszási/eltávolítási lehetőségekkel. A hangállapot és a billentyűzet változása ne hozza létre újra a szövegszerkesztőt, és ne fedje el a kurzort.

## SVG és későbbi színprofilok

A jóváhagyott formából készült [hangulat](../../assets/artwork/reflection/reflection_mood_dawn.svg) és [gyakorlat](../../assets/artwork/reflection/reflection_practice_dawn.svg) dísz átlátszó vektor. A lap színét a téma adja. A `sky-haze`, `ridge-far`, `ridge-near`, `dawn-light` szerepek külön újraszínezhetők; az alapértékek a [palettajegyzetben](../prototypes/napi-reflexio/SVG_PALETTA.md) vannak. Válassz az aktuális Flutter assetfolyamattal kompatibilis megoldást; nem kell most profilválasztó vagy per-frame SVG-újrafeldolgozás. Ne színezd egyetlen filterrel egyszínűre az egész motívumot. Az íróoldalra egyik SVG se kerüljön. A dísz ne vegyen fel érintést vagy képernyőolvasó-fókuszt.

## Ellenőrzés és átadás

Fókuszált teszt: három lépés és kihagyások, hosszú szöveg keskeny képernyőn és nagy betűmérettel nyitott billentyűzet mellett, kurzor/mentés, indítók cseréje, hangmemó felvétel–leállítás–lejátszás, csak hanggal mentés, megtagadott engedély és meglévő bejegyzés szerkesztése. Ellenőrizd a meglévő idővonalra kerülést és a nem mai dátumot. Mutass appképet mindhárom lépésről és egyet nyitott billentyűzettel; a valódi Android billentyűzet/mikrofon ellenőrzéséről ne állíts többet, mint ami ténylegesen megtörtént. A lényeg a kényelmes írás és az ép workflow. Célzott ellenőrzés után commitolj és pusholj; APK-t csak külön kérésre indíts.
