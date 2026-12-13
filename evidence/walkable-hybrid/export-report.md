# Offline hibrid export · műszaki bizonyíték

Állapot: a két térkép mindhárom statikus síkjának mind az öt szintje elkészült; a teljes manifestellenőrzés **26 teszt, 85,175 s, PASS**. A végleges adatkészlet revision értéke `2a1c66925abd2bfe`, 5692 runtime-fájl, 172524948 bájt. A 18 közvetlen forráskép és kilenc tile+vektorút összevetés elkészült. **A 37-es alsó lépcső takarási hibáját a célzott offline korrekció kijavította; a három érintett kontrollban nincs megmaradt alakzati/takarási eltérés, az alfaeltérés nulla, a maximális RGB-eltérés 4/5/5.** A tényleges Flutter-képi és fizikai telefonos átvételt a fő végrehajtó ellenőrzi; ez a jelentés azok teljesülését nem állítja.

## Szerződés és tulajdon

A két adapter a rögzített 36/37-es SVG-ből dolgozik. A 36-oshoz változatlanul a v137 `export_walkable_path.py` és `walk_vector_artwork.py` készíti az alapot; a javított geometria a bázissal teljesen egyezik. A közös `walk_hybrid_tiles.py` az egyetlen csempeíró. A runtime állapotát és a Flutter cache-t az exportáló nem kezeli.

- `assets/walkable_hybrid/catalog.json`: version, revision, graph, közös panda, pontosan két map; map: id, name, preview, geometry, roads, width, height, layers.
- `graph.json`: közös állomásazonosítók, routes, segments; 12 állomás, 17 út, 170 szegmens, a belső határokkal 165 csúcs.
- `<map>/geometry.json`: width/height, vetített nodes és a változatlan ID-jú segments/polygon/samples. A 37-es source-control pontokat a projected kontrollgörbékkel is ellenőrzi az adapter.
- `<map>/roads.json`: sorrendtartó `chunks`, asset/bounds/sha256. A bounds `[x,y,width,height]`. A `clipBounds:true` chunkokat a runtime kizáró `clipRect(..., doAntiAlias:false)` vágással rajzolja: a 36-os közös kitöltéseinek átfedése így nem kap dupla alfát. A 37-es útélek és anyagok a forrás eredeti passzsorrendjét tartják meg.
- Csempe: row/column, core abszolút pixelterület, source képen belüli forráskivágás, dest világterület, pixelWidth/pixelHeight, asset/sha256/bytes vagy kifejezett empty. Forrás és cél `[x,y,width,height]`; a tört utolsó sor nincs visszaskálázva. Sűrűségek: 1/2/4/8/16. Mag: 512, gutter: legalább 2 valódi pixel.

## Forrás és rétegek

36 blob `fe3fd4443d720c975ae60051c86075f5ef184dac`; 37 blob `f838721950722aa7b0bc9d5983ec4ff6245e8c79`; panda blob `965042971152b4d03065751023a304b39cca776d`. Mindhárom pin ellenőrzött.

Mindkét pálya: base → vektoros eredeti út → decoration → dinamikus jelölés/panda → foreground. A 36-os négy közeli hídkorlát a v137 külön foregroundjából származik. A 37-es fahíd 65–82-es és viadukt 147–168-as eredeti gyermekei a közeli korlátok; a távoli korlát marad a dekorációban. A 37-es `atmosphere` eredetileg a panda után következik, ezért a felső sík része. A teljes actor/panda csoport mindkét árnyékkal kimarad a statikus rétegekből. A `path-shadows` csoport harmadik vonala a látható szegély, ezért ez a csoport is a vektorúthoz tartozik.

A 37-es lépésenkénti nyitott Bézier-görbék végpontjai a `network-contract.routes[*].ends` rögzített határai. Az adaptív mintavétel 0,0125 világpontnyi eltérést enged meg, legfeljebb 0,2 fizikai pixel a 16-os szinten. A szomszédos szakaszok közös normálissal zárnak. A hídon a valódi felső járófelület határait használja a poligon: fahíd 11,52, viadukt 16,64 szélesség. A deck középvonal eltérése az ellenőrzött vetülettől 0,008 világpont alatt marad. A szárazföldi útfelület enyhén szabálytalan középvonalának maximális eltérése 0,487 világpont; a minták a látható járófelületen belül maradnak.

## Futtatás és erőforrás

```sh
proot-distro login ubuntu -- bash -lc 'cd /data/data/com.termux/files/home/ubuntu/flutteruser/flutterapps/hajnal/.worktrees/idovonal-nezetek && OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 python3 scripts/export_walk_hybrid.py'
proot-distro login ubuntu -- bash -lc 'cd /data/data/com.termux/files/home/ubuntu/flutteruser/flutterapps/hajnal/.worktrees/idovonal-nezetek && python3 -m unittest discover -s test -p export_walk_hybrid_test.py'
```

A végleges online csempék renderelője: **librsvg 2.58.0, Cairo 1.18.0, Pillow 10.2.0**; a teljes export ideje **7823,952 s (130 perc 23,952 s)**. Ezeket a `source-audit.json` megőrzött eredeti produceradatai rögzítik; a 237,535 másodperces, azonos renderverziójú célzott korrekció külön `occlusionDerivation` eredetláncot kapott. A helyi előmérés és a közvetlen forráskontroll renderelője Ubuntu librsvg 2.60.0, Cairo 1.18.4, Pillow 11.3.0. A natív Termux rsvg 2.62.2 nem a csomagolt csempék renderelője. Legfeljebb két, külön raszterpuffert birtokló worker (az alacsony szintek sorosan készülnek). A vektoros Cairo recording nem raszter előnézet: minden LOD a saját fizikai sűrűségén készül. A legnagyobb képsáv 19504×516; nincs 19504×17348 vagy 10240×23348 monolitikus kép. A veszteségmentes WebP megtartja az alfát; Cairo premultiplikált BGRA-ja helyes unpremultiply után kerül a kódolóhoz.

A Cairo külön képsávjainak újrajátszása a valódi grafikán 1–3 RGB-szintnyi kerekítési eltérést okozott a közös sorokban, változatlan alfa mellett. A `walk_hybrid_gutters.py` ezért minden gutterpixelt a szomszédos, abszolút koordináták szerinti tulajdonosmagból vesz át, a sarkokban is. Egyetlen magpixel sem változhat: a normalizáló minden mag előtte/utána SHA-256-át ellenőrzi. A szintetikus és a valódi 36-os grafikát használó regresszió külön ellenőrzi a magok hashét, a közös sorok bájtpontos egyezését és az idempotenciát. Ez nem újraméretezés és nem újrafestett körvonal; a veszteségmentes magadatokból származó gutter.

A checkpoint csak egyező réteg-, renderelőforrás-, tényleges librsvg/Cairo/Pillow-verzió- és sűrűséghash, valamint minden meglévő fájl SHA-256 ellenőrzése után használható. A hiányzó fájl újrarenderelést okoz; nem válik üres csempévé. A gutteralgoritmus külön hash-t kap: a már ellenőrzött magokat nem kell újrarenderelni pusztán a gutterképzés változása miatt. A checkpointok az evidence könyvtárban maradnak, nem appassetek.

A teljes runtime/appvizuális, APK-bundle és fizikai telefonos átvételt a fő végrehajtó végzi; az exportteszt nem állít telefonos teljesítménysikert.

## Forrásréteg-leltár és előmérés

A külön forrásleltárteszt a 37-es teljes, actor nélküli eredeti rajz minden látható primitívjét pontosan egyszer találja meg a három statikus sík és a 34 vektorút-chunk összességében. A 36-os minden statikus, kopás- és foreground-primitívje ugyanígy megmarad, miután a két eredeti vektorút-passzt kivesszük a raszterleltárból. A 36-os közös kitöltések 14 térbeli chunkra oszlanak, kizáró világkoordinátás clip mellett. A leltár az elemeket és attribútumaikat ellenőrzi; a sorrendtartást a forrásfa felbontása és a külön passzsorrend ellenőrzi. Az eredeti 37-es út-, árnyék-, fahíd- és viadukt-transzformáció `scale(0.64)` marad.

A telefonon végzett, korlátos előmérés: 36/base 1× 9,9 s, 2× 30,1 s, 4× 77,6 s, 8× 295,1 s, 16× 1258,0 s. A 16× alap 1326 csempe és 11,24 MiB. A 36/dekoráció 1× 52,6 s, 2× 213,1 s; a magas szint így többórás telefonos körre vezetne. Egy azonos 512×512 részlet közvetlen librsvg-renderje 35,815 s, a változatlan Cairo recording újrajátszása 14,786 s volt; ezért a rendermechanizmus maradt. A helyi exportot pontos, ellenőrzött saját PID-k leállításával állítottuk meg az online futás indulásakor. Az eredeti teljes készlet egy online körből érkezett; a célzott második producer azonos renderverziókkal csak az igazoltan érintett képrészeket javította.

Az első izolált adatexport: https://github.com/elizerpist/hajnal/actions/runs/49015902907 ; bemeneti commit `ce86561cbb48633154d7ebe7bcf5683da2cd3f88`. A futás a **90 perces jobhatár miatt CANCELLED** lett. Az utolsó naplózott állapot `alkony37 foreground 16x`, 40/46 képsáv; minden más sík/részletszint addig elkészült. A megszakítás időpontja a naplóban 2026-12-12 20:54:38 UTC. A feltöltő lépés SKIPPED lett, ezért az első futásból **nem maradt letölthető artifact**, és ez nem tekinthető teljes exportnak. Bizonyíték: `evidence/walkable-hybrid/export-timeout.log`. A 90 perces keret alábecsült volt.

Az új izolált infrastruktúra-forrásref `cc3948e3cbc5fa2382bfab43984b9ac7bd56772b`. Kizárólag a workflow három sora változott: 180 perces jobhatár, 160 perces exportlépés-határ és mindig futó artifactfeltöltés (`always()`). Az öt exportáló fájl ekkor bájtról bájtra változatlan volt. A [második futás](https://github.com/elizerpist/hajnal/actions/runs/49025229102) mind a 30 sík/LOD exportját és az akkori 12 tesztet sikeresen befejezte. Az utána következő forráskontroll viszont `ValueError: images do not match` hibával leállt: az átlátszatlan WebP-ket a Pillow RGB-ként dekódolja, az `alpha_composite` RGBA képet igényel. Ez API-szerződésbeli hiba, nem egy régi Pillow-verzió sajátossága. A workflow összesített állapota **FAILURE**, miközben az `always()` feltöltés megőrizte a teljes adatcsomagot. Napló: `export-final-job.log`.

A hitelesített [artifact](https://github.com/elizerpist/hajnal/actions/runs/49025229102/artifacts/16644231492) azonosítója `16644231492`, ZIP-mérete 176966255 bájt, SHA-256-a `d10bb2bfb6e57cb758360de748035ed60f5bf3bd8b3a32a1df0049eb9f223d98`. A letöltött ZIP hash egyezett az API digesttel; import előtt mind a hét eredeti bemenethash és mind az 5693 runtime-fájl ellenőrzése sikeres volt. Az eredeti import bizonylata `export-artifact-receipt.json`, a nyers API-metaadat `export-artifact-metadata.json`. A forráscommit-stamp parancsa a hibás kontroll után következett, ezért online nem futott le; az `export-source-commit.txt` helyben, az API-val igazolt producerből készült, nem egy sikeres online lépés állítása. A helyi `source-controls/additional-views.json` korábbi `ce86561...` forrásmetaadata jogos, változatlan marad. Ezek kizárólag adatexport-futások, nem app- vagy APK-buildek.

## Pontos világméret: pixelváltozás nélküli metaadatjavítás

A teljes manifestellenőrzés az utolsó sorban valós hibát talált: az online librsvg a 1084,2 és 1459,2 szerzői SVG-magasságot 1084,199951171875, illetve 1459,199951171875 natív intrinsic értékkel adta vissza. A világkoordinátás lefedésből így 0,000048828125 hiányzott (16× sűrűségnél 0,00078125 pixel). Bár ez képen alig látható, a runtime szigorú téglalap-kivonása sosem állíthatta volna teljesnek az alsó lefedést; ezért nem alkalmaztunk toleranciakivételt.

A közös Renderer most a szerzői SVG gyökér pontos `width`/`height` értékét adja a `tile_layout` részére. A Cairo recording területe és a librsvg renderelési viewportja továbbra is a változatlan natív intrinsic méretet kapja. A külön regresszió mindkét natív hívást ellenőrzi. Az evidence helper egyetlen `.convert('RGBA')` kiegészítése külön regresszióval javítja az RGB-képek kompozícióját, a negatív kivágási eltolás megtartásával.

A reprodukálható javítás: `python3 evidence/walkable-hybrid/repair_metadata.py`. Nem renderel képet. Az eredeti hitelesített katalógust és auditot, a két pontosan ismert forrásváltozást, 9072 képpixel/core/kivágási rekordot és 474 sáv-renderhívást ellenőriz, mielőtt új metaadatot ír. **351 utolsó sori rekord 702 száma** változott: kizárólag `source` és `dest` magassága. **Mind az 5692 nem katalógus runtime-fájl bájtról bájtra változatlan**, mind a 30 checkpoint metaadata/fingerprintje igazoltan frissült. Az új export ugyanazokat a natív pixelhívásokat végezné; teljes második raszterexportot nem állítunk.

| Metaadat | Eredeti import | Első, csak metaadatot érintő javítás |
| --- | --- | --- |
| revision | `30f2f2202294b1b7` | `86bd7b7f6d9f396a` |
| catalog SHA-256 | `724f75ee26f3c4f3786f5dc07f38e92e8cb078854a1e33d826a5f7c45912200a` | `5666a76304716fe90c59f76876e7a03d67e1c0d3e0ecc7d373d23cbc0b3c8d53` |
| source-audit SHA-256 | `acfc99a539361a24ba8845cebbe5ef5a77e7922550b355ad0c10f4e939be2a4c` | `b21025b36df30e61ef448fe5fdddc57feec86ca422142223ae9cc167b2cbb463` |

A nyers eredeti fájlok: `export-original-catalog.json`, `export-original-source-audit.json`. Az első származtatás változatlan történeti bizonylata: `metadata-repair-receipt.json`, naplója `metadata-repair.log`, a javító script SHA-256-a `d1709c52e9b2a56aaeaa9411191fe136bf0970168d09ddf9c78fca44e38e9780`. A végső audit mind a hét **aktuális** bemenethasht szigorúan ellenőrzi; nincs általános vagy evidence-helper kivétellista. Az eredeti producer renderverziói és 130 perces futásideje megmaradtak, az első származtatás külön `metadataDerivation` mezőben szerepel. A végleges audit emellett a későbbi pixelkorrekció `occlusionDerivation` rekordját is tartalmazza; a teszt mindkét lépést külön ellenőrzi.

## A végleges raszterkészlet mérete

| Térkép | Sűrűség | WebP-bájt, három sík összesen | Nem üres / üres rekord |
| --- | ---: | ---: | ---: |
| 36 | 1 | 815216 | 18 / 9 |
| 36 | 2 | 2208986 | 46 / 29 |
| 36 | 4 | 5609564 | 143 / 127 |
| 36 | 8 | 13343300 | 484 / 536 |
| 36 | 16 | 29875306 | 1769 / 2209 |
| 37 | 1 | 1959354 | 18 / 0 |
| 37 | 2 | 5271566 | 54 / 0 |
| 37 | 4 | 13145386 | 177 / 3 |
| 37 | 8 | 30017506 | 641 / 49 |
| 37 | 16 | 65560660 | 2285 / 475 |

Összesen 167806844 csempebájt (160,03 MiB), 5635 WebP és 3437 kifejezett üres rekord. A teljes runtime-készlet a vektorokkal, geometriákkal, pandával, előnézetekkel és katalógussal 5692 fájl, **172524948 bájt**. Az üres rekordokhoz nincs fájl.

## Ellenőrzési állapot

A végleges teljes helyi tesztkör: **26 teszt, PASS, 85,175 s**, naplója `final-python-tests.log`. Lefedés: forráspinek és hibás mapping/lépés/vetület elutasítása; pontos 36-os regresszió; közös topológia; adaptív görbék és szomszédos szalagszegélyek; valódi hídszélességek; egyszeres forrásprimitív-leltár; rasztermentes vektorút és actormentes statikus síkok; tört képméret és alfa; ismételt veszteségmentes csempeexport; szintetikus és valódi képmagos gutterazonosság. Az adatkapu-regressziók igazolják a hibás rács/gutter/méret, elavult input/revision/checksum/összeg és a ritka vízszintes/függőleges alfa-varrathiba elutasítását; a teljesen átlátszó pixel láthatatlan RGB-értéke nem számít eltérésnek. A javítások előtt a pontos világméret és az RGB kompozíció tesztje is a valós hibával bukott; utánuk sikeres. A metaadatjavítás regressziója elutasítja a módosított pixelgeometriát, hibás eredetet és nem jóváhagyott generátorbemenetet is.

A teljes manifestteszt a végleges importált és pontosított készleten sikeres: **5692 fájl, 30 részletszint, 8598 vízszintes és 8721 függőleges RGBA-varrat**. Ellenőrzi az összes térkép/sík 1–2–4–8–16 szintjét; a friss adapterekkel egyező gráfot, vetületet, vektorút-SVG-t, bounds és clip értékeket; a source-audit friss inputhash/revision/cataloghash és 30 méretösszeg-sorát; minden csempe hashét, fájlméretét és veszteségmentes VP8L kódolását; a teljes, kizárólag hivatkozott fájlokból álló assetkészletet; a közös tile_layout szerint minden row/column/core/source/dest/gutter/pixelméretet; a közös képek méretét; és minden vízszintes, illetve függőleges RGBA-varratot, az üres szomszédokkal együtt. Minden csempe egyszer dekódolódik; csak egy sor keskeny alsó képszélei és egy jobb képszél marad memóriában. A végleges `source-controls/views.json` külön rögzíti az eredeti SVG és a tile+vektorút kompozíció pixelkülönbségeit; ez offline exportkontroll, nem Flutter- vagy telefonos képernyőkép.

## Kiegészítő kastélyablak-kontroll

A 37-es eredeti `windows` nevű kontrollja `[406,443,90,90]` területet, vagyis a kastélyhoz vezető lépcsőt mutatja. A fájlnév és a korábbi nézetazonosító megmarad; ez a jelentés lépcsőkontrollként azonosítja. A valódi ablakok külön `castle-windows` néven, `[485,280,90,90]` kivágással, 12× és 16× fizikai sűrűségen készülnek. A `source-controls/additional-views.json` tartalmazza a képek útvonalát, SHA-256-át és a tényleges helyi renderelőverziókat. Ez a kiegészítés nem módosítja a befagyasztott exportálókat vagy a tile-katalógus revision értékét.

A kiegészítő kontrollok helyi librsvg 2.60.0 / Cairo 1.18.4 / Pillow 11.3.0 környezetből származnak. A végleges tile-készlet online renderelőverziója ettől eltér; az ilyen különbséget külön kell vizsgálni, nem lehet automatikusan geometriai részletvesztésnek minősíteni. Ezek közvetlen forrásképek, nem appképernyőkép vagy telefonos teljesítménymérés.

A végleges offline forráskontroll 18 direktképet és 9 számszerű RGBA-összevetést tartalmaz: az eredeti 14 nézet, a két castle-windows és a két rail-lamp-station forráskép; két 1× áttekintő és hét 16× részlet összehasonlítással. A 12× képekhez tartozó 16× LOD-kicsinyítést a tényleges Flutter-kontroll ellenőrzi. Az offline max/mean RGB-mérés nem automatikus elfogadási küszöb, és önmagában nem alfa- vagy teljes H08-bizonyíték. A teljes valódi bundle második újrarenderelése nem történt meg; az export determinizmusának célzott bizonyítéka az ismételt szintetikus export és a végleges bemenet-/fájlhash-ellenőrzés.

## Történeti forráskontroll: a korrekció előtti takarási hiba

A korrekció előtti teljes `scripts/walk_hybrid_evidence.py` futás **exit 0**, naplója `source-controls-generation.log`; az akkori `source-controls/views.json` revision értéke `86bd7b7f6d9f396a`. Az eredeti két kastélyablak-kép hash szerint változatlan. Az utána futó `python3 evidence/walkable-hybrid/audit-source-controls.py` csak olvassa a képeket, rögzíti mind a 16 forráskép SHA-256-át és pixelméretét, valamint a nyolc kompozíció külön R/G/B/alfa eltérését. Az akkori eredmény változatlan pillanatképe `occlusion-prior-comparison-audit.json`; a jelenlegi `source-controls/comparison-audit.json` már a későbbi javítást ellenőrzi. A tényleges helyi renderelő 2.60.0 / 1.18.4 / 11.3.0; a csempék továbbra is az online 2.58.0 / 1.18.0 / 10.2.0 producerből származnak. Nincs átméretezés, utólagos illesztés vagy pixelmaszkolás az összevetésben.

| Térkép, kontroll | Sűrűség | Max RGB | Átlag R / G / B | Max alfa | >16 eltérésű pixel / összes |
| --- | ---: | ---: | --- | ---: | ---: |
| 36 áttekintő | 1 | 4 | 0,076819 / 0,074638 / 0,085827 | 0 | 0 / 1322615 |
| 36 ablak | 16 | 5 | 0,108972 / 0,107676 / 0,100488 | 0 | 0 / 2073600 |
| 36 gyűrű | 16 | 7 | 0,573673 / 0,295204 / 0,228938 | 0 | 0 / 2073600 |
| 36 út–erdő | 16 | 5 | 0,198647 / 0,183188 / 0,193350 | 0 | 0 / 2073600 |
| 37 áttekintő | 1 | 42 | 0,094331 / 0,125603 / 0,107659 | 0 | 93 / 934400 |
| 37 lépcső (windows) | 16 | 5 | 0,275788 / 0,429718 / 0,267851 | 0 | 0 / 2073600 |
| 37 gyűrű | 16 | 8 | 0,164597 / 0,268996 / 0,222586 | 0 | 0 / 2073600 |
| 37 út–erdő | 16 | 58 | 0,654852 / 0,620009 / 0,408102 | 0 | 23978 / 2073600 |

A képpárokon megmaradnak a finom ablak-, gyűrű-, út-, erdő- és épületrészletek. A 37-es út–erdő kivágásban azonban a Viharkertész alsó lépcsőfokai és árnyéka láthatóan világosabbak a hibrid képen; a >16 csatornaeltérés a kép 1,15635%-át érinti. Ezt **nem** tulajdonítjuk Cairo-kerekítésnek vagy eltérő renderverziónak. A különbségkép az alsó lépcsőfokokra és árnyékukra koncentrálódik.

A forrásszerkezeti ok: a `timber-crossing[65:83]` közeli korlátcsoport foregroundba emelése a `[80]` lámpacsoport külső fényellipszisét is magával vitte. Eredeti helye a `tracks` részen belül, a későbbi `station-viharkertesz` előtt van. A lámpa transzformációja `scale(.64) × translate(347.589 1778.094) × scale(.74)`; az aura `cy=-6`, `rx=ry=36.3`, opacity 0.59. Világközéppontja (222,45696; 1135,13856), sugara 17,19168. Ez a fény eléri az alsó lépcsőt, amely az eredeti rajzban takarja, a korrekció előtti foreground-sorrendben viszont utólag világosította. A kisebb `sun` ellipszis sugara 6,25152, az nem éri el ugyanazt a területet.

A primitívleltár és csempevarrat-tesztek a hiányt, duplázást, kódolást és adatfolytonosságot kizárják, ezt a rétegsorrendi hibát azonban önmagukban nem zárják ki. A bizonyított hiba idején runtime asset vagy befagyasztott exporter nem módosult. A forráskontroll tehát ellenőrzési eredmény, nem teljes H08-sikerállítás. A javításnak meg kell őriznie a közeli korlát panda előtti takarását és a glow eredeti hatását a saját korlát/lámpatest pixelein is; a fény egyszerű áthelyezése vagy a teljes állomás foregroundba emelése külön bizonyítás nélkül nem megfelelő.


## H08 célzott offline korrekció – elkészült

A forrás szerinti négy lámpa két külső fényellipszise a dekoráció eredeti helyén marad. Kilenc explicit SOURCE_ATOP művelet kizárólag a közeli korlát már meglevő alfáján őrzi meg a lámpák és a Kockavölgy későbbi lila fényének színét. Az eredeti primitívek leltára egyszeres; a kilenc származtatott tint minden attribútuma és transzformációja külön ellenőrzött. Az egyszerű SVG-k natív renderútja változatlan. Az OVER programrészek közvetlen natív recordingot használnak; a nested recordinggal tapasztalt AA-eltérést nem fogadtuk el.

A lokális, eredeti forrásrészekkel végzett kontroll teljes1x-en max2/255, a négy lámpa16x-en max3/2/3/2, a teljes lila ellipse16x-en max2 premultiplikált csatornaeltérést mutatott. Minden vizsgált nézetben nulla a kilenc kezelt fényen kívüli későbbi állomás és az előtér szilárd részeinek bináris alfaátfedése. Ezek 8 bites köztes kompozíciós kerekítési mérések, nem teljes újbóli export determinisztikájának állításai. A lokális kontrollkörnyezet librsvg2.60.0/Cairo1.18.4/Pillow11.3.0; runtime-pixelt csak a korábbi online2.58.0/1.18.0/10.2.0 környezet készíthet.

A korrekciós producer `0d8ac917bd3ed284c452d6d1d35345947a12469f`; a [49045599707 futás](https://github.com/elizerpist/hajnal/actions/runs/49045599707) **SUCCESS**. Artifact: `16646778304`, 10537118 bájt, ZIP SHA-256 `7bb9758c3e27cf6a97800496c0871b8b838bd9fc64283a8562f8bed779a9524d`. A nyers API-metaadat `occlusion-artifact-metadata.json`, az import hitelesítése `occlusion-artifact-receipt.json`, a teljes online napló `occlusion-final-job.log`. A cloud forrássorrend-kontroll az eredeti producerverziókkal is sikeres: teljes 1×, négy lámpa 16× és a teljes lila átfedés 16×; premultiplikált csatornamaximum legfeljebb 3, a további szilárd állomásrészek alfaátfedése minden kontrollban nulla. Bizonyíték: `occlusion-cloud-proof.json` és a hozzá tartozó PNG-k.

A célzott producer **237,535 másodperc alatt 39 eredeti teljes szélességű sávot** dolgozott fel (dekoráció 16, előtér 23). **471470080 régi core-bájt** pontosan egyezett az eredeti artifacttal; **106292299 bounds-on kívüli pixelpozíció** látható RGBA-ja változatlan. Mind a **9072 csempegeometriai rekord** és **5619 érintetlen fájl** változatlan. A delta 70 módosított meglévő csempe, 2 új dekorációcsempe és 3 teljesen átlátszóvá vált, ezért explicit üresként nyilvántartott előtércsempe: összesen 75 fájlleltár-változás. A közös gráf, geometria, utak, panda, előnézetek, az összes 36-os csempe és a 37-es alap képbájtjai megmaradtak. A végső készlet 49861 bájttal kisebb az első metaadatjavítás utáni készletnél.

A reprodukálható producer `patch-occlusion.py`, SHA-256 `5daa3f94dda744b78498f66ee2edea6b75ae7c844c1198a8fa756d7524342e1a`; pontos bounds, változáslista és bizonyíték: `occlusion-repair-receipt.json`. A szigorú `import-occlusion.py` előbb írás nélkül, majd `--apply` módban sikeresen ellenőrizte a ZIP digestet, producercommitot/runazonosítót, pontos fájlkészletet, régi és új hashértékeket, pixelváltozási boundsokat és mind a hét aktuális generátorbemenetet. Naplók: `occlusion-import-verify.log`, `occlusion-import-apply.log`. A korábbi metaadatjavítás bizonylata és az `occlusion-prior-catalog.json` / `occlusion-prior-source-audit.json` változatlan történeti bemenet. Nincs általános eredet- vagy bemenethash-kivétel.

| Végleges metaadat | Érték |
| --- | --- |
| revision | `2a1c66925abd2bfe` |
| catalog SHA-256 | `fd02a88cb9b76803a3aac93356764376c113ac14a97ea328cc3fdb16fae3c4da` |
| source-audit SHA-256 | `e6771776ddeda292dd3863bb34254f690aa4f88b85990b2218b57cd5a02fcc33` |
| runtime | 5692 fájl / 172524948 bájt |

Az eredeti checkpointok a történeti producerhez tartoznak; a célzott korrekció nem címkézte át őket teljes új exportként. Friss normál exportnál az aktuális forráshash-vizsgálat dönti el az újrafelhasználást. Teljes második 130 perces újrarenderelést és annak bájtpontos determinizmusát nem állítjuk.

### Végleges forráskontroll

Csak a 37-es áttekintő és út–erdő hibrid kompozíció frissült; az új `rail-lamp-station` nézet `[178,1090,90,90]` területét 12× és 16× sűrűségen rendereltük közvetlenül az eredeti forrásból. Az eredeti 16 forrás-PNG és a kiegészítő kastélyablak-metaadat hash szerint változatlan. A `refresh-occlusion-controls.py --sources`, majd `--compose` és `audit-source-controls.py` parancs sikeres; naplók: `occlusion-controls-sources.log`, `occlusion-controls-compose.log`, `source-controls-audit.log`.

| Javított kontroll | Sűrűség | Max R/G/B/alfa | Átlag R/G/B | >16 eltérésű pixel / összes |
| --- | ---: | --- | --- | ---: |
| 37 áttekintő | 1 | 3 / 3 / 4 / 0 | 0,090823 / 0,123806 / 0,105962 | 0 / 934400 |
| 37 út–erdő | 16 | 4 / 5 / 4 / 0 | 0,259069 / 0,404559 / 0,273782 | 0 / 2073600 |
| 37 korlát–lámpa–állomás | 16 | 5 / 4 / 3 / 0 | 0,267610 / 0,316562 / 0,218236 | 0 / 2073600 |

A végső `source-controls/comparison-audit.json` mind a 18 forráskép hashét és kilenc összehasonlítás külön RGBA-adatait rögzíti; a nézetjegyzékek `views.json`, `additional-views.json`, `occlusion-views.json`. A helyi direktforrás-renderelő 2.60.0 / 1.18.4 / 11.3.0, a csomagolt csempék mindkét producerének verziója 2.58.0 / 1.18.0 / 10.2.0. Nem történt képillesztés, átméretezés vagy hibamaszkolás. Képi ellenőrzésen a lépcső és árnyéka, a korlát és lámpafény sorrendje helyes; a korábbi alakzati/takarási hiba megszűnt. A fennmaradó kis csatornaeltérés mért adat, nem pixelazonossági állítás.

A teljes **26/26 Python-teszt** a publikált végleges készleten futott, minden 8598 vízszintes és 8721 függőleges varrat ellenőrzésével. Az új regressziók egzakt racionális ATOP-azonosságot, alfaőrzést, forrásprimitív-hivatkozásokat és a hibás kompozíciós környezet, bounds, geometria, régi hash, ZIP digest, producer és run elutasítását igazolják. Az offline O01–O06 kapuk teljesültek; a tényleges appképi és fizikai telefonos H08-átvétel a fő végrehajtó külön ellenőrzése.
