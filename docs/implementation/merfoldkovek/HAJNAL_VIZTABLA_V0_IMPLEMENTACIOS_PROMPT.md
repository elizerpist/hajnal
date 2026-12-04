# Hajnal · Implementációs prompt · Víztábla v0

Terra, valósítsd meg a Hajnal első játszható lapkapróbáját a `build/starter` aktuális fején. A telefonos próba teljes menete három mozdulatból áll. A játékos megnyitja a „Mérföldkövek” menüt, megnyomja a „+1 lapka” gombot, majd a víz egy tetszőleges pontjára koppint. Ott rögtön megjelenik az első lapkája.

**A v0 egyetlen, kezdetben teljesen üres víztábla.** A hatóköre a lapkakészlet, a forgatás, a szabad lerakás és ezek helyi mentése. A kikötő, a szigetek, a szigetkiosztó algoritmus, az útvonalak elérhetősége, a valódi mérföldkő- és reflexiójutalmak, valamint a képi ajándékok későbbi feladatok. Az előző szigetjáték-jegyzet a hosszú távú tervet írja le. Ebben a verzióban az üres víz az elvárt működő kezdőállapot.

## 1. Belépés és képernyő

- **Főmenü.** A tiszta napok doboza fölött, hozzá középre igazítva jelenjen meg az ikonból és a „Mérföldkövek” feliratból álló, tartalomszélességű gomb. Javasolt térköz 8 dp. A meglévő kártya helyzetét a `DashboardLayout` adja, ehhez igazítsd a belépőt. Őrizd meg a doboz méretét, húzógesztusát és a jobb oldali „Napi reflexió” érintési területét. A játék külön útvonal, a Vissza művelet a főmenübe visz. [Belépő a főmenüben](fomenu-belepo.webp)
- **Játékmenü.** Felül egyszerű vissza nyíl és „Mérföldkövek” cím, közvetlenül alatta a négyzetes víztábla. A táblát egyetlen, a következő műveletet megnevező rövid sor, majd a Készlet követi. A készletben három típus saját darabszámmal, alul a „Forgatás” és a dedikált „+1 lapka” gomb. Az első megnyitásnál mindhárom darabszám nulla, az Egyenes típus kiválasztott. A főmenü-belépő és a lapkaadás a telefonon tesztelt HUMAN buildben is elérhető legyen. [A játékmenü kezdőállapota](viztabla-v0.webp)
- **Táblakép.** Pasztell vízfelület, finom hullámok és lekerekített külső szél tölti ki a játékteret. A cellák határa láthatatlan. A méretet a készülék szabad szélessége adja, a négyzet mindkét oldala azonos. Keskeny vagy alacsony kijelzőn a menü tartalma függőlegesen görgethető. A játékasztal egyben látható, saját kameramozgatás nélkül. Az egész menü natív Flutter-felület, a WebP-fájlok képernyőreferenciák.

## 2. A 7 × 7 mező működése

A próbaméret **7 × 7**, összesen **49 önálló építési hely**. A méret egyetlen pályabeállításból származzon. Egy mezőn üres víz vagy egyetlen lerakott egyenes, kanyar vagy elágazás látható. Minden lerakott elemhez típus és negyedfordulat tartozik. A játékos a sarkokban és egymástól távol eső helyeken is építkezhet, az elhelyezés szomszédoktól független.

A bal felső mező oszlopa és sora (0, 0), az utolsóé (6, 6). Az oszlop jobbra, a sor lefelé nő. A kirajzolás és az érintésfelismerés ugyanazt a belső négyzetet és osztásszámot használja. Ha a négyzet oldala `L`, és a koppintás helye a bal felső sarokhoz képest `(x, y)`, akkor

- `0 ≤ x < L` és `0 ≤ y < L` esetén az oszlop `floor(x × 7 / L)`, a sor `floor(y × 7 / L)`. A kódban a 7 helyén a közös pályaméret szerepeljen.
- A jobb és alsó külső határ már a táblán kívül van. A belső pontos osztóvonal a jobb, illetve alsó mezőhöz tartozik. A térképen kívüli és a lekerekítésnél levágott területet hagyd figyelmen kívül.
- A lapka téglalapját az `i × L / N` és `(i + 1) × L / N` határokból származtasd mindkét tengelyen. Így a széleken sincs felhalmozódó kerekítési hiba. A 128 × 128 az SVG rajzi koordinátarendszere, a készüléken egy teljes mező méretére kell skálázni.

## 3. Egy lapka útja

| Játékosi művelet | Pontos eredmény |
|---|---|
| Típus kiválasztása | Egyenes, Kanyar és Elágazás közül választhat akkor is, ha az adott készlet nulla. A kiválasztás közös a lapkaadáshoz és a lerakáshoz. Típusváltáskor az előnézet alaphelyzetbe kerül. |
| „+1 lapka” | Egy nyomás a kiválasztott típus készletéhez ad pontosan egyet. A készletszám rögtön frissül. A lapka helyét a következő táblakoppintás határozza meg. Két külön gombnyomás két lapkát ad. |
| „Forgatás” | Ha van a kiválasztott típusból, az előnézet 90°-ot fordul jobbra. A forgatás készletfogyasztás nélkül működik. Lerakásig a mintakép mutatja a választott irányt. A már letett lapkák megőrzik a tájolásukat. |
| Koppintás üres mezőre | Pozitív készletnél **ez az egy koppintás a végleges lerakás**. A lapka a megérintett mezőhöz igazodik, a kiválasztott készlet eggyel csökken. A típus és a tájolás megmarad a következő lerakáshoz. |
| Koppintás foglalt mezőre vagy nulla készlettel | A tábla és a készlet értéke azonos marad. Rövid visszajelzés mondja meg, hogy a mező foglalt, vagy előbb lapkát kell kérni. Egy teljes táblán minden további lerakás ugyanígy viselkedik. |

A felület saját fő művelete a „+1 lapka”. A táblamezők végzik a lerakást. Akadálymentes használathoz a mezők kapjanak sorral, oszloppal és foglaltsággal azonosítható szemantikus műveletet, amely ugyanazt a lerakási parancsot hívja. A görgetéshez használt húzást a Flutter érintéskezelése különböztesse meg a koppintástól.

## 4. A négy kész SVG

A források az [assets/artwork/milestones/sea](../../../assets/artwork/milestones/sea/) könyvtárban vannak. Vedd fel ezt a pontos könyvtárat a Flutter assetlistájába. A projekthez már tartozik `flutter_svg` és `vector_graphics`.

| Fájl | Használat |
|---|---|
| [sand_base.svg](../../../assets/artwork/milestones/sea/sand_base.svg) | A lerakott lapka alsó homokrétege. Tájolása állandó. Üres vízmezőn csak a víz látszik. |
| [road_straight.svg](../../../assets/artwork/milestones/sea/road_straight.svg) | Az egyenes alaphelyzetben balról jobbra fut. |
| [road_curve.svg](../../../assets/artwork/milestones/sea/road_curve.svg) | A kanyar alaphelyzetben a bal és a felső oldalt köti össze. |
| [road_tee.svg](../../../assets/artwork/milestones/sea/road_tee.svg) | Az elágazás alaphelyzetben balra, jobbra és lefelé nyílik. |

Egy közös Flutter-lapkarajzoló tegye ugyanabba a négyzetbe a homokos alapot és fölé a választott útréteget. Csak a felső réteget forgasd a középpont körül. Ugyanezt használd a készlet mintaképein és a táblán. A négy forrást egyszer töltsd be és használd újra. Üres cellákhoz elég a közös vízháttér. A képernyőreferenciából kivágott lapkák helyén mindig az eredeti SVG szerepeljen.

## 5. Egy adatút az érintéstől a mentésig

- **Integráció.** Olvasd el az `AGENTS.md`-t, a Flutter-specifikációt, és nyisd meg a két fenti képernyőreferenciát. Nézd át a tényleges belépési pontot a `lib/features/dashboard/presentation/dashboard.dart`, a `dashboard_layout.dart` és a `lib/app/hajnal_app.dart` fájlokban. A közös stílus, gombok és kártyák a `lib/core/theme/` alatt, a szolgáltatások összekötése a `lib/app/app_services.dart` fájlban található.
- **Felelősségek.** A tiszta Dart-logika tulajdona a pályaméret, a koordináta, a típus és tájolás, valamint a lerakhatóság. A Flutter-képernyő kezeli az átmeneti típusválasztást és forgatást. Egyetlen vezérlőn és adattáron menjen át a lapkaadás és a lerakás. A felület a sikeresen mentett állapotot jelenítse meg. Ehhez a feladathoz a Flutter és a projekt jelenlegi csomagjai elegendők.
- **Offline Drift.** Tárold a három készletszámot és csak a foglalt mezőket, egyedi sor–oszlop párral. A készlet mindig legalább nulla. Egy lapka lerakása egy tranzakcióban rögzíti az eddig szabad koordinátát és csökkenti a megfelelő készletet. Sikertelen foglalás vagy írás mindkét változást visszagörgeti. Két gyors koppintás ugyanarra a mezőre egy lapkát fogyaszthat el. Egyetlen megmaradt lapkára két külön mező felől érkező kérésből is csak az egyik sikerülhet. Képernyő-újraépítéskor és újraindításkor a mentett állapotot olvasd vissza.
- **Meglévő telepítés.** A `lib/core/database/hajnal_database.dart` az ellenőrzött kiinduló állapotban a 12-es sémát használja. Implementációkor az aktuális verzióról készíts additív migrációt a meglévő mintával, a generált Drift-fájlokkal és a sémapróbával együtt. Régi telepítésen az új játékrész üresen indul, a meglévő naplóadatok megmaradnak. A tábla az app helyi játékállapotához tartozik. A szerkeszthető tisztasági kezdődátum és a napi reflexió önálló funkciók.

## 6. Átvétel és átadás

Az alábbi státuszok a Flutter-implementáció induló állapotát jelzik. A bizonyítékot és a tényleges státuszt a projekt szokásos átvételi rendje szerint frissítsd.

| ID | Felhasználói követelmény és érintett rész | Ellenőrzés és kész állapot | Státusz |
|---|---|---|---|
| VIZ-01 | Főmenü-belépő, játékmenü, két képernyőreferencia | Widgetpróba és képernyőkép. A kompakt gomb a doboz fölött áll, normál visszanavigálással. A doboz húzása és a reflexió elérése működik. | NOT DONE |
| VIZ-02 | Üres, képzeletbeli 7 × 7 rács | Első indításkor 49 mező, nulla lerakott lapka és nulla készlet. A képernyőképen összefüggő vízfelület látható. A szélső mezők közepe, a belső osztóvonal két oldala és a külső határ több táblaméreten helyesen adódik. | NOT DONE |
| VIZ-03 | Dedikált lapkaadás és egyérintéses lerakás | A kezdőállapotból „+1 lapka”, majd koppintás a jobb alsó mező közepére egy Egyenest tesz a (6, 6) mezőre és nullára csökkenti a készletét. Új lapkát a szemközti sarokba is le lehet tenni. | NOT DONE |
| VIZ-04 | Három típus, SVG-rétegek és forgatás | Mindhárom típus kipróbálható. Forgatás után egyezik a mintakép és a lerakott elem. A homok árnyéka azonos irányú. A készlet a megfelelő típusnál változik. | NOT DONE |
| VIZ-05 | Érvénytelen és egyidejű műveletek | Foglalt vagy táblán kívüli koppintás, üres készlet, ugyanarra a mezőre érkező kettős lerakás és két mező versenye az utolsó darabért. A mentett készlet és foglaltság mindegyik próbában konzisztens. | NOT DONE |
| VIZ-06 | Helyi mentés és rátelepítés | Menübe visszalépés és app-újraindítás után egyeznek a koordináták, típusok, tájolások és készletszámok. Meglévő adatbázis migrációja megőrzi a korábbi bejegyzéseket. | NOT DONE |

Futtasd a célzott Dart-, widget- és Drift-próbákat, valamint a repó `scripts/ci_verify.sh` ellenőrzését. Készíts képernyőképet az üres vízről és egy olyan állapotról, amelyben két távoli mezőn különböző lapkák állnak. Az elkészült **alkalmazásmódosítást** a szokásos `build/starter` HUMAN-kiadással add át. A fejlesztői jelentésben legyen ott a commit, a futás, a közvetlenül letölthető, commitazonosítós és rátelepíthető APK, valamint a ténylegesen végrehajtott ellenőrzések eredménye.
