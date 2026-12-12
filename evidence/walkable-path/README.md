# Bejárható Ösvény – technikai és képi ellenőrzés

Appalap: `0fb3ecf3b54cee319e951c0d222a5c283d927562` (HUMAN v135, 16×16/v19). A külön feature nem olvas és nem ír játékmentést. [Követelményjegyzék és architektúra](../../docs/implementation/bejarhato-osveny/TERV_ES_ATVETEL.md).

Artwork: `82dbdfe5239dbf79309af78184664704f7ae8641`, a [36-os SVG](../../docs/prototypes/tarsaspalya/36-alkony-eredeti-kilato.svg) blobja `fe3fd4443d720c975ae60051c86075f5ef184dac`. A [forrás-review](source36-review.png) megtartja az 01–17 szerkesztői számozást; a runtime nem tartalmazza ezt vagy a statikus pandát. A [híd12](source36-bridge12-geometry.png) és [kastély](source36-castle-geometry.png) geometriai ellenőrzése ugyanazon exportból származik, mint a hit és a mozgás.

## Automatizált bizonyíték

- 12 csomópont / 17 út / 170 szegmens, főút 98; modelltesztek a valódi JSON-on, minden alapcsomópontból minden elérhető célszegmens minimális árával és folyamatos vetített útjával.
- 25 tile + külön panda + 4 kis, forrásból kivett közeli hídkorlát. Egy raster legnagyobb oldala 520 px; runtime összesen 3 524 376 bájt. A 24 MiB cache-be a teljes legkisebb zoomon ténylegesen látható készlet is belefér, nincs előre teljespálya-dekódolás.
- [Bájtra azonos ismételt export és fájlonkénti SHA-256](source36-export-verification.json); [72 átfedés: nulla eltérő pixel](source36-seam-check.json). Az exporter hibaágai és a generált JSON/ellenőrzött raszterek frissessége a normál CI részei.
- A widgetpróbák normál CI-ben, képrögzítés nélkül is futnak: 412×892; külön 320×640 és 150% szöveg; valós köztes és célpont, kétujjas sorozat, aktív útról drag, újabb tap tiltása, +1 séta közben, transzformált hit, pause/resume, csökkentett mozgás, pop/re-entry, diagnosztikai görgetés.
- Külön regresszió védi az inaktív szegmensbe átnyúló hitet, a nagy zoom melletti pan-korlátot, az elavult viewport készültségét, a cache bájtkeretét és megszakítását.
- A scheduler, raszterdekóder és medián/p95 számítás közös core tulajdonost kapott; a régi API/kimenet és játéklogika változatlan. A teljes boundary csomag és a meglévő logger kontrolljai is ellenőrzöttek.

Naplók: [export](export-tests.log), [modell/menü/korábbi belépés célzott ellenőrzése](final-targeted.log), [review regressziók](review-regressions.log), [végső átvételi tesztek](acceptance-final.log), [teljes boundary + régi diagnosztika](boundary-diagnostics-final.log), [teljes analyze](analyze-final.log), [utolsó változások analyze](review-analyze.log). A korábbi nyers naplóban előforduló új font/radius boundary hibákat közös témaszereppel javítottuk; ellenőrzést nem gyengítettünk. A végső teljes regresszió az exact SHA HUMAN workflow-jában fut, nem ismételtük meg helyben a teljes app-tesztkört.

## Appból rögzített állapotsor

Ezek valódi Flutter widget/painter képek Ubuntu/proot szoftveres rendererből, valódi raszter-assetekkel; nem asset-előnézetek és nem fizikai telefonos eredmények.

[Indulás](app-01-initial.png) → [+5, aktív darabok](app-02-plus5.png) → [koppintás utáni áthaladás](app-03-midwalk.png) → [pontos cél, 0 maradék](app-04-exact-end.png).

[Kertmozi: előre/két elágazás és vissza](app-05-kertmozi-fork.png), [Holdstég: 12-es híd](app-06-bridge12.png), [kastélyemelkedő](app-07-castle.png), [0,73× tört kamera](app-08-wide-fractional.png), [1,37× tört kamera](app-09-close-fractional.png). A panda csak egyszer szerepel és elhagyja a Kilátót. [Képhám naplója](visual-capture.log), [szoftveres számlálók és első használható](app-counters.json).

A meleg műveletek külön n=1 widgetkontrolljai (nem engine-idők): drag, pinch, séta és drag+séta alatt SVG parse/statikus képépítés/dekód/cache-miss/overlay-számítás/page-build egyaránt **0**. Séta alatt statikus festés is 0; kameránál a meglévő képek újrafestése természetesen szükséges. Az új terület első belépése cache-miss; ezt nem számoljuk a meleg kontrollba. Az érkezés utáni új elérhetőségi számítás szándékos, külön állapotváltás.

## Telefonon futtatható kontroll

1. Főmenü → jobb **Új · Ösvény**. A bal **Régi** a meglévő mentéses játékot nyitja. Az új képernyő 0 pontról indul; kilépés/újrabelépés friss session.
2. **+1 lépés** ötször; egy aktív darabra koppintás. A kamera közben húzható/zoomolható, +1 adható, második úttap nem indít új sétát.
3. Jobb felső sebességmérő → válaszd a műveletet, ellenőrizd a platform által jelzett Hz-et és a frame-kerethez választott értéket → **Mérés indítása**. A panel bezárul. Maximum 20 mp; utána ugyanitt leállítás/másolás. Az új ablak felülírja az előzőt, előbb másold ki.
4. Külön ablak: bemelegített húzás; csippentés; hosszabb séta; húzás+séta; új terület első megnyitása. Meleg kontroll előtt egyszer járd be ugyanazt a kameraterületet. A decode/cache-miss külön számláló; a séta megérkezési overlay-frissítését ne értelmezd tickköltségnek.
5. A jelentés: teljes build SHA, első használható képkocka, UI/raster n/p50/p95, választott Hz kerete feletti arány és leghosszabb sorozat, eldobott timingok és számláló-delták. A 4096 mintás puffer és a 20 mp ablak korlátos; nincs állandó mérő ticker vagy fájlírás.

60 Hz célkeret 16,67 ms; 120 Hz 8,33 ms. Az engine FrameTiming művelethez nem párosított és nem fizikai input-to-present mérés. A tényleges fizikai Android profile p50/p95, jankarány, indítás és simaság **PENDING, USER ONLY**. A régi szoftveres kameraeltérés nyitott kockázata változatlan; ez a feature nem a szüneteltetett lagrefaktor.
