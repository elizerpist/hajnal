# Ösvény – teljesen vektoros tesztjelölt

A tulajdonos 2026-12-12-i kérése szerinti, HUMAN v136 (`67d4b6efd191cd3ad5d3cc837b7e8c20347c29d3`) alapú külön teszt. A korábbi raszteres előírás felülírva; nem telefonos teljesítményelfogadás.

## Tényleges runtime és forrásaudit

[Forrás- és assetazonossági jegyzék](source-audit.json). A feature bundle pontosan három SVG-t és egy hálózati JSON-t tartalmaz; ezt a teszt a Flutter tényleges AssetManifestjén és az adapter által betöltött assetutakon is ellenőrzi. Az eredeti 36-os SVG dokumentációként változatlan, nincs a runtime bundle-be kötve.

- map.svg: víz, terep, út, hidak, fák, kövek, állomások; foreground.svg: az eredeti 39 első hídkorlát-path; panda.svg: külön mozgó figura.
- 30 saját natív vektoros helyettesítés az eredeti képhatárokba transzformálva. Víz: gradiensek és hullámvonalak; fű: talajfoltok; fenyők: törzs/ágrendszer; kövek: sziklafelületek; állomások: felismerhető külön tárgyrajzok; panda: háttal ülő figura. A láthatóan használt review-donor-hegykapu kőívként megmaradt, 11 használatlan donor kiesett. A bitképek anyagtextúráit egyszerűbb rajz helyettesíti; nincs pixelazonossági cél.
- 7672 eredeti path változatlan a statikus és előtér-SVG között. Minden belső href/gradient/clip hivatkozás feloldódik. Nincs image, pattern, filter, foreignObject, data URI vagy külső függőség. A pattern tiltása lényeges: a telepített vector_graphics ezt belül képpé raszterizálná.
- Méret, csomópontok, útvonalak, összes mező/poligon/ívminta és hídkorrekció/kastélykorrekció az alaphoz képest számszerűen azonos. Geometria SHA-256: `84dcf7aa0c032f49fe9f6b32a1145b33555bd0deaf02e94888f9fa837788f5dc`.
- Betöltéskor bundle.loadString → SvgStringLoader → egyszeri vg.loadPicture, három megtartott ui.Picture. A közös RetainedPicture veszi át a tulajdont. Ez vektorparancs, nem ui.Image. Nincs toImage/drawImage vagy raszteres fallback a feature produkciós kódjában.
- A kamera mindegyik viewportméretű painter vásznán érvényesül; nincs felnagyított widgetraszter. Statikus, jelölés, panda és hídelőtér külön. A CustomPaint willChange:true az engine rasztercache-e ellen is hintet ad; a normál GPU-raszterizálást nem állítjuk le.

## Ellenőrzések

[Export 17/17](export-final.log), [vektoros adapter/app 12/12 és analyze hibamentes](vector-final.log). A tényleges SVG-kből mindhárom rajz nem üres és több színt tartalmaz; üres kép nem teljesítheti a számlálótesztet.

A [célzott regressziós kör](targeted-integration.log) teljes architecture suite-ja, a meglévő séta/model/widget/menu/resource tesztek és a külön megőrzött rasztercache-tesztek átmentek. Egy új kontrollteszt hibásan a rendezett gráf első, távoli útját választotta; ezt explicit Kilátó→Kertmozi mezőre javítottuk. A javított teljes vektoros tesztfájl ezután zöld a vector-final.log-ban. Nem változott játékszabály vagy ellenőrzés.

A korai RED logok megtartva: boundary-red.log a régi raszterfüggést fogta; actual-vectors-red.log az előre betöltött controller első-frame mérésének hibáját és a namespaced tiltott elem elutasításának hiányát. Mindkettő javítva, újraellenőrizve. Az eleji import/lint diagnózisok az analyze.log/actual-vectors-first-check.log-ban, javításuk a végső hibamentes analyze-ban látszik.

A régi Mérföldkövek, annak domainje/renderere, az adatbázis, a v19 séma, a 16×16 tábla és a személyes mentés nem változott. A régi lagrefaktort nem nyitottuk újra. A map journal teljes előzményét és a specifikációt külön read-only review is ellenőrizte; az R03-féle hiányzó artworköt tényleges appképpel és nemüres render teszttel zártuk ki.

## Appképek

Tényleges WalkPage és végső bundle-assetek, Ubuntu/proot Flutter szoftveres widget-render, 412×892. A PNG-k kizárólag bizonyítékok, nincsenek appassetként bekötve. A DEBUG szalag a widgetteszt környezetéé; a kiadás normál profil HUMAN.

- [Belépés](app-01-initial.png), [+5](app-02-plus5.png), [tényleges tap után séta közben](app-03-midwalk.png), [pontos végpont](app-04-exact-end.png).
- [Kertmozi elágazás](app-05-kertmozi-fork.png), [12-es híd](app-06-bridge12.png), [kastély](app-07-castle.png).
- [Tört zoom 0,73](app-08-wide-fractional.png), [tört zoom 1,37](app-09-close-fractional.png).
- Kért erős zoom: [út 4×](app-10-road-zoom4.png), [Fényszövő állomás 4×](app-11-station-zoom4.png).

A releváns kezdő, mozgó, végponti, hidas, kastélyos és két 4× képet közvetlenül megvizsgáltuk. A panda egyszer látható és elhagyja a kiindulópontot; a rajzok tartalmasak, a part/út/híd alakja megmaradt. Nem indult pixelhangolási sorozat.

## Elkülönített kontrollok és telefonos mérőút

A vector-final.log tényleges SVG-s, külön műveletenkénti szoftveres kontrollja:

| Művelet | Új vektorkérés / picture / hit-geometria / gráf / page build | Statikus paint | Panda paint |
|---|---|---:|---:|
| húzás | mind 0 | 2 | 1 |
| pinch | mind 0 | 2 | 1 |
| séta | mind 0 | 0 | 1 |
| húzás+séta | mind 0 | 2 | 1 |

Az állapothatár (érkezés/+1) külön gráffrissítés; nem tickenkénti munka. A három picture és a 170 hit-path belépésenként egyszer készül. A kezdő frame automatikusan rögzíti az elapsed időt és az előkészítési számlálókat, előre betöltött controller esetén is. A nyers helyi elapsed és teljes képsor számlálói a logban és az app-counters.json-ban vannak; eltérő harness/fordítócache állapotú futások, nem készülékes benchmark vagy összehasonlítás. A szoftveres engine FrameTiming n=0-ja nem sebességeredmény.

Telefonon:

1. Telepítsd rá a HUMAN APK-t. Az első megnyitás kontrolljához indítsd újra az appot, és Kezdőlap → Mérföldkövek → **Új · Ösvény**. Az első használható frame ideje automatikusan megmarad a jobb felső sebességmérő jelentésében; a bal **Régi** a korábbi mentett pálya.
2. A +1 gombbal készíts legalább öt lépést. A sebességmérőben válaszd külön a meleg húzás, meleg csippentés, meleg séta és meleg húzás+séta műveletet. Indításkor a panel bezárul. Maximum 20 másodperc, majd megnyitás → leállítás/másolás. Azonos, bemelegített területen próbáld őket.
3. Sétához koppints az aktív mezőre; a kombinált próbában húzd közben a kamerát. A +1 és zoom működik mozgás alatt, második úttap nem indít új sétát.
4. A jelentés az adott készülék/platform Hz-éhez viszonyított UI/raster mediánt, p95-öt, túlfutást és a vektorelőkészítési különbözetet tartalmazza; build SHA-val. Ez engine FrameTiming, nem fizikai input-to-present mérés.

**Fizikai Android-teljesítmény, rátelepítési és vizuális elfogadás: PENDING, USER ONLY.** Nem állítunk gyorsulást; ha a vektor lassabb, a jelölt akkor is vektoros marad.

A kiadási kapu és a tényleges letöltött APK azonossága a végső Actions futás és a Download/fluvi APK melletti verification.md jegyzék bizonyítéka lesz. A build után új mérési/tesztkör nem indul.
