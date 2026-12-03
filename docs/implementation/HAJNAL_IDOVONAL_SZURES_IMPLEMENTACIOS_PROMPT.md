# Hajnal · Idővonal, eseményikonok és görgetési próba

Implementáld ezt a feladatot a `build/starter` ág aktuális HEAD-jéről. Dolgozz a meglévő Flutter-appban. Őrizd meg a munkakönyvtárban talált, feladaton kívüli módosításokat és a voice-to-text külön ágát. A tervezési alap a `1082be8211dd` kódállapota.

## Források és határok

- Olvasd el az `AGENTS.md`-t, a `.agents/skills/structuring-apps/SKILL.md`-t, a hozzá tartozó architecture checklistet, a `ponytail` és a `ponytail-review` skillt. Kötelező a rétegek és határok szabálya.
- A termékspecifikáció aktuális részei a `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md` 6. és 9. fejezete. Kövesd a repó referenciaellenőrzését. Ehhez a feladathoz különösen releváns a `docs/references/source-of-truth/haladas_naptar_stat.png` és a `designnkovetelmenyek.png`.
- Nyisd meg a `html-prototypes/app-shell/index.html` fájlt. Nézd meg a `.history-number-icon`, `.history-event-node`, `renderHistoryMetricCards`, `renderHistoryTimelineEventMarkup` és `toggleHistoryEventFilter` tényleges megjelenését és viselkedését. A `docs/implementation/HISTORY_ACCEPTANCE.md` a meglévő idővonal elfogadási feltételeit tartalmazza.
- A Drift repository birtokolja az adatolvasást, az idővonal controllere a rendezést és a szűrőállapotot, a presentation réteg a renderelést. Az idővonal a már mentett tartalmakra hivatkozik. Az ikonok és színek egy közös esemény-megjelenítési definícióból jönnek, a vizuális tokenek a meglévő HistoryVisual/stílusrétegbe kerülnek.

## Felület és működés

1. A napi reflexió kapjon levendulaszínű kört holdikonnal, a pánikjegyzet rózsaszín kört szívikonnal. A két jelölő lezárt időszakban is maradjon megkülönböztethető. A lezárt időszak hero képe és az idővonal kezdő- és zárójelölése kövesse az eddigi vizuális szabályokat. Az eseménysor tartalma a meglévő részletmegnyitást használja.
2. A felső **Számokban** kártya a HTML-hez igazodó, lekerekített négyzetes ikonokkal mutassa a két típust. Az ikonhoz tartozzon típusnév és tényleges darabszám az aktuálisan megnyitott időszakból. Az összesítő számai szűrés közben is a teljes időszakot mutatják. A kibontási viselkedés és a kártya többi része a meglévő helyén marad.
3. Az eseménysor körikonja és a statisztika négyzetes ikonja ugyanazt a típusszűrőt kapcsolja. Egy típus választható egyszerre. Az aktív ikon újabb megérintése vagy a feloldógomb visszahozza a teljes listát. Szűrés alatt az adott típus eseményei látszanak, a kezdő- és zárójelölések kimaradnak. A naptárjelölések és a kiválasztott nap eseményei ugyanazt a szűrőt követik. Időszakváltáskor a szűrő maradjon aktív, találat nélkül jelenjen meg üres állapot. A tapcélok és a szűrőállapot képernyőolvasóval is legyenek használhatók.

## Adatfolyam és teljesítmény

- Ellenőrizd a `HistoryRepository` lekérdezését. A két eseménytábla párhuzamos LEFT JOIN-ja nagy adathalmaznál összeszorozza a találatokat. Tervezd át egy reaktív, konzisztens pillanatképre, például `UNION ALL` lekérdezéssel, külön ággal az időszakoknak, a pánikjegyzeteknek és a befejezett napi reflexióknak. Ellenőrizd, hogy a pánikjegyzetek, a reflexiók és az időszak lezárása után az idővonal azonnal frissül. Az azonos időpontra eső rekordok sorrendje legyen stabil.
- A függőleges főlista meglévő lazy mechanizmusát tartsd meg vagy igazítsd `ListView.builder`/`ListView.separated` vagy `SliverList` használatára, határolt görgetési területtel. Csak a megjelenítéshez szükséges sorwidgetek épüljenek fel. A rendezett lista előállítása adatfrissítéskor, a szűrt nézet számítása adat- vagy szűrőváltozáskor történjen. A sorépítés és a görgetés közben nincs új SQL-lekérdezés, teljes rendezés vagy teljes listaépítés. Használj stabil sorkulcsokat. Ellenőrizd a naptár jelöléseinek költségét is.
- A megoldás közös Flutter/Drift kódot használjon Androidon és iOS-en. A próbaadatok miatt külön séma, új csomag vagy natív kód nem szükséges.

## Próbaadat a HUMAN APK-ban

Az új, aláírt HUMAN build egyszer hozzon létre az alkalmazás saját adatbázisában egy **LEZÁRT TESZTIDŐSZAK** fejezetet. A tesztév 2025. január 1-jén indul és 2026. január 1-jén zárul. Legyen benne 100 pánikjegyzet és 100 rövid, befejezett napi reflexió. A két típus napjai rögzített seed alapján, egymástól függetlenül szóródjanak az évben, egy típuson belül ismétlődő dátum nélkül.

Használd a meglévő tartalomtáblákat, saját stabil tesztazonosítókkal. A beszúrás egy tranzakcióban fusson, meglévő telepítés frissítésekor is. Többszöri induláskor ne duplikálódjon. Az alkalmazás teljes resetje távolítsa el a mintát is, ugyanazon telepítés következő indításakor ne jöjjön vissza. A tesztadat létrehozását és idővonalbeli megjelenítését külön buildflag kapcsolja, alapból kikapcsolt állapotban. A próbaidőszak megnyitása a **Történetem** menüből, a korábbi időszakok felé lapozva legyen elérhető. A minta ne váltsa le vagy módosítsa a felhasználó aktív időszakát.

## Elfogadás és kiadás

| ID | Ellenőrzés |
| --- | --- |
| H1 | A két eseménytípus különböző ikonnal és körszínnel jelenik meg. A kinyitott statisztika négyzetes ikont és valódi darabszámot mutat. Vess össze egy renderelt képet a HTML-lel. |
| H2 | A kör és a statisztika ikonja azonos eredményt szűr. Minden szűrő 100 mintaeseményt ad. Feloldáskor a próbaidőszak 202 sort mutat a kezdő- és záróeseménnyel együtt. Az esemény részlete továbbra is megnyitható. |
| H3 | A teszt 202 sorral ellenőrzi a részleges widgetépítést és a görgetést. A repository tesztje ellenőrzi a valós eseményszámokat és az új mentés utáni frissítést. Az Androidos profile buildből ellenőrizd a nagy időszak görgetését, ha az eszköz elérhető. |
| H4 | A próbaadat egy valódi lezárt évet fed le. Az ismételt indulás, frissítés és reset nem okoz duplikációt vagy adatvesztést. A normál build nem mutatja a mintát. |

Először készüljön el a teljes változtatás. Futtasd az érintett Flutter-, adatbázis- és réteghatárteszteket, majd a repó normál helyi CI-ellenőrzését. A referenciaellenőrzést és a teszteket egyben végezd. Csak ezután legyen implementációs commit és push a `build/starter` ágra, hogy egy GitHub-futás ellenőrizze a teljes változást. Egy CI-hiba esetén a konkrét okot diagnosztizáld és javítsd, majd a szükséges legkisebb körben futtass újra. Ismétlődő hiba esetén nevezd meg a blokkot, és kerüld a spekulatív javítási ciklust. A helyi implementáció célideje legfeljebb 90 perc, a CI várakozása külön mérendő.

A meglévő aláírt HUMAN kiadási útvonalat használd, beleértve a vizuális ellenőrzést és a korábbi APK-ra rátelepítési próbát. A fájlnév tartalmazza a commitazonosítót. Ellenőrizd a nyilvános, közvetlen letöltési linket és a megújuló letöltőoldalt. Az átadásban add meg a commitot, a futáslinket, az ellenőrzött APK-linket, a próbaidőszak elérését és a ténylegesen nyitott ellenőrzéseket.
