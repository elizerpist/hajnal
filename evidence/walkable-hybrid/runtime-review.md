# Ösvény hibrid – futásidejű szerződés és kódminőség review

Mit változtat ez a csomag: a két rajz egy közös játékállapotot kap, a statikus rétegek többfelbontású képcsempék, az utak és a mozgás külön maradnak. A vezérlő előkészített jelenetet cserél képkockahatáron, a közös rasztercache kezeli a képek élettartamát.

**Review-határ:** a `runtime-review-package.diff` és a vele összekötött aktuális RasterAssetCache, RasterImage, serial_preparation, WalkCatalog, WalkCameraView, WalkTiles, WalkViewData, WalkController, BundleWalkAssets, WalkPage/WalkPainters és `_openWalk` route-tulajdonos. Forrás: `HAJNAL_OSVENY_HIBRID_36_37_PROMPT.md` §3, §5–6; H04/H05/H07 és a mérési H09 részek. A repó ponytail-review skillje alkalmazva. Feltételezett terhelés: offline telefon, 412×892 körüli nézet, 1–4 DPR, legfeljebb 4× kamera, gyors kamera-/térképváltás, memóriajelzés és route-bezárás.

Vizsgált diffcsomag SHA-256: `08e07e0babe8faa10807e1dc4faf1d758aea85ee3f0f7c66dfbe3735176c9eaf`.

Ez olvasásos review. Új tesztet nem futtattam, produkciós vagy tesztfájlt nem módosítottam. A korábbi végső **18/18** resource/controller teszt bizonyítékát felhasználtam; a 30/30 domain/projection kör a mozgásmodell és valódi 36/37 geometria korábbi bizonyítéka. Ezek a most felsorolt, még nem védett helyzeteket nem helyettesítik.

## Kiadás előtt javítandó

1. **P1 – A visszalépés túl korán felszabadítja a még festett képeket.** `lib/app/hajnal_app.dart:340`, kapcsolódik `walk_controller.dart:638` és `walk_painters.dart:41`.
   - Mi ez: a Navigator.push eredményfutamának lezárásakor rögtön `controller.dispose()` fut, és az összes cache-kép/út-picture felszabadul.
   - Hibahelyzet: `pop` után a MaterialPageRoute visszafelé animációja még kirajzolhatja a WalkPage-et. A festők eközben a már felszabadított ui.Image/picture objektumokat olvassák; a rasteres snapshotok ezt közvetlenül érintik. A mostani közvetlen-controller dispose tesztek nem járnak végig valódi route-átmenetet.
   - Legkisebb javítás: a pop elfogadásakor külön zárási állapot állítsa meg az órát és érvénytelenítse az új kéréseket. A handle-ek csak a route `completed` állapota és a widget eltűnése után szabaduljanak fel, egyszer. A tulajdonost ne a festőbe helyezzük.
   - Ha kimarad: visszalépés közben érvénytelen képhasználat, villanás vagy engine-assert lehetséges. Regresszió: valódi Navigator pop fél reverse-transition után még élő, a transition végén pontosan egyszer elengedett képek.

2. **P1 – A kamera változhat az előkészítés és a frame-commit között.** `lib/features/walkable_path/application/walk_controller.dart:452`.
   - Mi ez: a betöltési ciklus a 442. sorig ellenőrzi `_cameraRevision` értékét, a később futó frame-visszahívás viszont csak `_switchRevision` értéket vizsgál.
   - Hibahelyzet: a switch Future már visszatér, majd az első commit-frame előtt forgatás, átméretezés, DPR- vagy kamerafrissítés történik. `updateViewport` növeli a kamera revízióját, de `switching` miatt nem készít új célképet. A commit mégis a régi targetView/snapshot értékét írja be, felülírva az új méretet vagy kivágást.
   - Legkisebb javítás: a commit is ellenőrizze a rögzített kamera-revíziót. Eltéréskor a változatlan switch-kéréshez új célkamera/fedés készüljön; a régi teljes kép maradjon a képernyőn.
   - Ha kimarad: helytelen kamera, fedéshiány vagy ideiglenesen rossz részletszint jelenhet meg forgatáskor/váltáskor. Regresszió: sikeres prepare → új viewport → pump commit.

3. **P1 – A memóriahatár a tényleges dekódolási csúcsot és a választott LOD igényét nem korlátozza.** `lib/core/raster_asset_cache.dart:48`, `lib/features/walkable_path/application/walk_controller.dart:279`, `walk_catalog.dart:99`.
   - Mi ez: a teljes ui.Image előbb létrejön, és csak utána történik helyfelszabadítás/keretvizsgálat. A `peakBytes` is csak a már bent tartott képeket méri. A katalógus látja, de eldobja a képek pixelméretét; a controller kerete csak a viewport×DPR szorzatától függ.
   - Konkrét határhiba: egy tele, 128 bájtos tesztcache mellé a következő 64 bájtos kép már létrejön, mielőtt az eviction fut. A valódi pillanatnyi 192 bájt nincs a mérőszámban. A codec saját munkamemóriája ezen felül van.
   - Valós támogatott tartomány: 412×892, DPR=3, scale=1,34 mellett a választott szint 8, a jelenlegi keret 122 618 368 bájt. A megadott 512-es mag és 2 pixeles perem rácsán a `hegykapu--kockavolgy:12` állapothoz igazított nézet mindkét térképen 72 alapréteg-csempét metsz; teljesen rajzolt csempékkel ez 76 681 728 bájt/térkép, együtt 153 363 456 bájt, még a dísz-/előtérrétegek és panda előtt. A jelenlegi tényleges LOD1 manifest minden szükséges fallback rétegének további 22 849 868 bájtja van. **Ez rács-/méretszámítás a valódi 36/37 csúcspontokkal, nem a még készülő végső LOD8 csomag Flutter-mérése.** A kettes LOD-lépcső és a csempe-szélek túlterítése nincs a DPR-only képletben.
   - Legkisebb javítás: a katalógus tartsa meg a várt dekódolt bájtokat. A cache a dekódolás előtt foglalja le/ellenőrizze a következő kép keretét, és a keretméretezés az aktív, lecserélendő és célfedés tényleges csempéiből induljon. Az opcionális előtöltés még a dekódolás előtt eldobható legyen; ne egy módosított szorzóval rejtsük el a csúcsot. A peak tartalmazza a futó foglalást is. A megtartott aktív-térképes LOD1 biztonsági fedés költsége külön, teljes egészében szerepeljen a szükséges keretben; ne keverjük az eldobható prediktív előtöltéssel. A leváltott térkép baseline-védelme az első új frame után járjon le. A lent dokumentált baseline-döntés elfogadható, nem kérek hiányos fedést memóriamegtakarításért.
   - Ha kimarad: szabályos zoom/váltás is kerethibával visszafordulhat, és a jelentés a tényleges memóriaigénynél kisebb csúcsot mutat. Regresszió: a loader indulásakor már számolt foglalás; valós méretű két-jelenetes LOD-határ, DPR3/4; lefelé változó keret ellenőrzése is kell, mert a `maximumBytes` egyszerű átírása önmagában nem ürít.

4. **P2 – Nyugodt térképváltás után a régi jelenet védelme nem jár le.** `lib/features/walkable_path/application/walk_controller.dart:454`, `walk_controller.dart:499`.
   - Mi ez: a commit hozzáadja a régi tile-kulcsokat `_retiredKeys` értékéhez. Ezt csak `_publishTiles` saját post-frame visszahívása üríti a 371. sornál.
   - Hibahelyzet: normál A→B után nincs kameramozgás vagy új dekód. A page új scene-hez futó post-frame `_cameraChanged` hívása még `switching=true` mellett érkezik; `updateViewport` így a 232. sorban visszatér. `confirmFrame` csak a switching állapotot kapcsolja le, a régi kulcsokat nem engedi el. A `memoryPressure()` újra védi ugyanezeket a rejtett A-képeket, így nem tudja kidobni őket.
   - Legkisebb javítás: a cél első igazolt frame-jének lezárásakor ugyanaz a közös régi-frame-elengedés fusson, mint a normál tile-publikálásnál; utána csak az aktuális/célként még szükséges képek maradjanak védettek.
   - Ha kimarad: feleslegesen védett memória marad a váltás után, a memory-pressure ág nem az elvárt rejtett adatot engedi el. Regresszió: A→B → confirmFrame → memoryPressure új kameramozgás nélkül; A-only képek felszabadulnak, B képei élnek.

5. **P2 – A minőségi eltérést csak alapréteg-festéskor számoljuk, időtartam nélkül.** `lib/features/walkable_path/presentation/walk_painters.dart:24`, `lib/features/walkable_path/application/walk_controller.dart:512`.
   - Mi ez: a hiányos/alulmintavételezett állapot számlálóját kizárólag a base painter hívja. A `longest...` érték festéshívások sorozata, nem megjelenített képkockáké vagy időtartamé.
   - Hibahelyzet: hideg területre érve egy kicsinyített fallback kirajzolódik. Utána a kamera megáll, a panda több frame-en mozog, az alapréteg RepaintBoundary-ja pedig helyesen nem fest újra. A rossz kép tovább látszik, de a minőségi számláló nem nő; egy hosszú várakozás és egyetlen rossz frame ugyanazt az értéket adhatja.
   - Legkisebb javítás: az éppen látható minőségi állapotot és annak monoton kezdő/záró időpontját a frame/jelenet tulajdonosa tartsa. A teljes és leghosszabb rossz intervallum ideje is kerüljön a jelentésbe; a paint counter maradjon külön. Ez nem igényel nyugalomban új render-tickert.
   - Ha kimarad: a §5–6 szerinti alulmintavételezett képkockák és időtartam nem hitelesek. Regresszió: változatlan alulmintavételezett háttér + több actor-only frame + később éles fedés, illetve háttérbe kerülés ne számítson látható hibának.

6. **P2 – A váltási és hideg-fedési idő nem az első tényleges kész képet méri.** `lib/features/walkable_path/application/walk_controller.dart:466`, `walk_controller.dart:313`.
   - Mi ez: `recordSwitch` a frame transient commit-visszahívásában fut, még a build/paint előtt. A cold-watch pedig a teljes `cache.prepare({...required,...extra})` végéig vár, az opcionális következő LOD/perem munkájával együtt.
   - Hibahelyzet: lassú build/raster frame-en a „kész új kép” minta már véget ért a valódi új kép előtt. Másik irányban a szükséges fedés már látszik, de a hideg minta/első usable állapot még az opcionális előtöltés végét várja.
   - Legkisebb javítás: a switch mérőórája a cél jelenetazonosságával együtt a target első post-frame/paint igazolásakor záruljon. A szükséges fedés készenléte és az opcionális előtöltés külön legyen; az utóbbi ne tolja a first-usable/cold-fedés végpontját. A jelölés mondja ki, hogy ez Flutter frame-igazolás, nem fizikai display-present mérés.
   - Ha kimarad: a nyitás/váltás/hideg terület mérései más végpontot jelentenek, így a v137 összevetés sem megbízható. Regresszió: prepare készen, még nincs pump/paint → nincs switch minta; első célframe után pontosan egy minta; megakasztott opcionális prefetch mellett a szükséges kép használható.

7. **P2 – A kamera minden frissítése végigjárja a teljes részletszint csempelistáját.** `lib/features/walkable_path/application/walk_controller.dart:266`.
   - Mi ez: `_needed` teljes `level.tiles` listát szűr, többször egy viewportfrissítésben. A már meglévő `WalkTileLevel.tilesIn(visible)` indexet csak a kompozíció használja.
   - Hibahelyzet: a Klasszikus 16-os szintjén rétegenként 39×34=1326 cella van. A szükséges/perem/következő szint keresése egy meleg kameraeseményre is ezreket vizsgál és halmazokat épít, noha csak a látható kis téglalap szükséges. A 120Hz-es költség a fő isolate-on van.
   - Legkisebb javítás: a látható és peremkérések használják az ugyanebben a csomagban már meglévő `tilesIn` keresést. Ha a teljes LOD1 fallback szándékosan marad, annak egyszer előállított kulcsait újra kell használni; ne minden pointerfrissítés szkennelje újra.
   - Ha kimarad: a runtime munkája a teljes pálya részletességével nő a viewport helyett; fizikai p95 nélkül ennek költsége továbbra is nyitott. Nem állítok ebből mért lagot.

8. **P2 – Hibás road-bounds után egy frissen betöltött picture tulajdonos nélkül marad.** `lib/features/walkable_path/application/walk_controller.dart:169`.
   - Mi ez: `loadVector` visszaadja a picture-t, majd a `WalkRoadChunk` konstrukciójában fut `rect(row['bounds'])`.
   - Hibahelyzet: hiányos, negatív vagy nem véges bounds miatt a rect validálása dob. Az új picture még nincs benne a `roads` listában, ezért a catch csak a korábbi road képeket szabadítja fel; az utolsó handle elvész.
   - Legkisebb javítás: a bounds és az egyéb manifestadatok validálása a drága resource betöltése előtt fusson. Utána a megszerzett picture azonnal bekerülhet a már meglévő tulajdonosi listába.
   - Ha kimarad: sérült offline road-manifest hibájánál a „pontosan egyszer elengedés” szerződés sérül, retry esetén ismétlődhet. Regresszió: hibás bounds → nincs képkérés, vagy minden létrejött képre egy dispose; nincs fallback.

## Szigorítandó adat-szerződés

9. **P2 – A katalógus elfogad tört LOD-azonosítókat, amelyekkel a renderer később nem tud dolgozni.** `lib/features/walkable_path/application/walk_catalog.dart:123`.
   - Mi ez: a kötelező 1/2/4/8/16 ellenőrzés `density.toInt()` eredményét hasonlítja, a tényleges density értéke változatlan marad.
   - Hibahelyzet: 1.5/2.5/4.5/8.5/16.5 szintek átmennek a katalóguson. A controller viszont pontos `density == 1/2/4/8/16` alapján keres; `_needed.firstWhere` találat nélkül dob. Ez a `_prepareActive` try-blokkja előtt van, ezért nincs rendes kezdeti hibaállapot sem.
   - Legkisebb javítás: a pontos density-értéklista legyen `[1, 2, 4, 8, 16]`, kerekítés nélkül. A jelenlegi row/column pozitív egész validálási szabályával összhangban negatív parser-teszt kell.
   - Ha kimarad: egy formálisan elfogadott hibás csomag végtelen betöltést/kezeletlen hibát okozhat. Ez nem állítás arról, hogy a készülő exporter ilyen adatot ír.

## Kifejezett spec- és kódminőség-ítélet

- **H04 – a közös mozgás és egyenleg alapja igazolt:** a korábbi célzott teszt megőrzi az ötödik határ utáni egy pontot, a híd12 fél lépést és az alt16 visszaút fázisát; nincs új session vagy levonás a térképváltásban. A kamera commit-versenyhelyzet (2) miatt a teljes váltási szerződés még PARTIAL.
- **H05 – PARTIAL:** a kipróbált A→B→A, same/error/retry/background/direct dispose ágak működtek, de a valódi route-élettartam (1), a nyugodt váltás utáni képelengedés (4) és a hibás bounds tulajdonlása (8) hiányzó határhelyzet.
- **H07 – PARTIAL:** egyetlen közös sor/cache, teljes revíziós kulcsok, közös panda és read-only előkészített geometriák helyes irányt adnak. A tényleges dekódolási csúcs, az átfedő szükséges fedések kerete és a lejáró frame-védelem még nem igazolt (3–4).
- **H09 kapcsolódó futásidejű része – PARTIAL:** a műveleti/frame minták és counters szétválasztása megvan, de a minőség és a „kész kép” idővégpontja még nem teljesíti a promptot (5–6).
- **Kódminőség:** javítandó az 1–8. pont; a 9. adat-szerződést is szigorítani kell a negatív kapu lezárása előtt. A javítások meglévő tulajdonosokban és közös frame-zárási útban elvégezhetők. Második cache, új grafikus engine vagy általános keretrendszer nem indokolt.

**Verdikt:** ezt a futásidejű csomagot még ne adjuk át kész hibrid megoldásként. Ez nem a teljes feature review-ja és nem telefonos teljesítményítélet.

**Nem ellenőriztem:** új tesztfutás, végső 1/2/4/8/16 bundle, screenshot-/forráskép-egyezés, APK, fizikai memória/GPU/p95. A pillanatnyi export katalógusa még csak LOD1-et tartalmazott; ezt készülő munkaállapotként, nem külön végleges hibaként kezeltem. A korábbi 18/18 zöld kört nem terjesztem ki a fenti új határesetekre.


## A fő végrehajtó felvetett javításainak külön felülvizsgálata

- **Manifest-alapú budget és előzetes foglalás:** megfelelő irány. A pixelWidth/Height → decodedBytes adatot a közös cache olvassa a hibrid adapter által adott becslésből, egyetlen sor és egyetlen futó foglalás mellett. A már dekódolt tényleges méretet ellenőrizni és eltéréskor hibaként rögzíteni/elengedni kell; a foglalás → bent tartott kép átadásánál ne legyen kettős vagy hiányzó számolás. A keret csökkentése a régi megfestett snapshot lejárta után történjen és ténylegesen ürítse a nem védett képeket. A számított keret lehet a kezdeti 256 MiB felett is: ezt tényleges manifest-/futásadatként kell közölni, a decoder/GPU/process-RSS hozzáadódó kockázatát külön. A mostani review nem igazol biztonságos 300–500 MiB telefonos csúcsot.
- **Csak az utolsó megfestett snapshot védelme:** helyes. Az előkészítés közben létrejött, de sosem festett kamera-snapshotok uniója ne növelje `_retiredKeys` értékét. A target első megfestett frame-je engedje el a leváltott régi frame védelmét. A paint közbeni visszajelzés csak kész referencia/adat rögzítése legyen; ott ne fusson cache-ürítés vagy erőforrás-munka.
- **Egyetlen újra-regisztrált post-frame minőségfigyelő rossz állapotban:** helyes; az addPostFrameCallback önmagában nem kér új frame-et, így nem lesz üresjárati ticker. A megfestett snapshot rögzítése alapján induljon, ne a még meg nem festett controller-modell alapján. Azonos currentFrameTimeStamp egyszer számítson, a jó base-paint első post-frame lezárása akkor is működjön, ha már volt függő observer. A háttérben/nem látható route-on töltött időt ki kell zárni vagy szüneteltetni; visszatéréskor a még rossz megtartott kép figyelése újrainduljon. A nyitott rossz intervallum aktuális ideje a jelentésben is látszódjon, ne csak a javulás után. A négy másodpercig változatlan rossz kép ideje négy másodperc akkor is, ha közben kevés Flutter-frame készült.
- **Route completed utáni dispose és korábbi beginClose:** megfelelő szétválasztás. A pop elfogadása zárja a költés/óra/függő publikálás útját, de a reverse transition még megfestett képeinek tulajdonosa a valódi route-befejezésig éljen. A mostani direct-dispose teszteket a route-átmenetes próbával kell kiegészíteni.

Ezek javítási irányok értékelései; megvalósítást vagy utólagos tesztsikert ez a jelentés nem állít.


### Rögzített aktív LOD1 biztonsági fedés

A fő végrehajtó döntése: az aktív térkép teljes, kis méretű LOD1 képfedése a cache védett alapja marad, hogy egy azonnali, korábban nem előkészített területre húzásnak se legyen üres képe. A szükséges látható részlet előbb készül, utána ez a baseline, és csak utána az eldobható prediktív perem. A policy költsége manifest-alapon része a keretnek; váltáskor két baseline csak az igazolt frame-átadásig él együtt.

**Review-ítélet erről:** ez önmagában nem kötelező spec-ütközés. A prompt engedi a másodlagos fedést, és tiltja a lyukat illetve a kamera késleltetését. A kis, korlátos aktív baseline emiatt indokolt szükséges adatként kezelhető. Memórianyomáskor először a nem látható magas LOD, az inaktív térkép és az összes opcionális előtöltés menjen; az aktív baseline megtartása legyen látható, megnevezett kivétel. A leváltott baseline ne maradjon védelem alatt a 4. finding szerint. Az első használhatóság baseline-várása a nulla-lyuk garancia tudatos költsége lehet; opcionális prediktív előtöltés továbbra sem tarthatja vissza. A baseline-ra eső alulmintavételezett képkocka és időtartam látható marad a minőségi jelentésben.
