# Hajnal · 3×3-as állomásjelenetek a számozott RTS-pályához

**Állapot: vizuális terv, nem implementáció.** A B völgyi változat érintetlen. Ennek a tervnek az alapja a [33-as Kertmozival készült, számozott főpálya](33-kertmozi-fuves-nezoter.svg) (`d06a5650ac575adf1a764847b074e3a70f70126b`). A [25-ös útjegyzék](25-utjegyzek.md) továbbra is érvényes: 17 számozott út, 170 mező, a kijelölt főút 98 lépés. Az állomások helye, szomszédsága, bejárata, feloldása és ajándékai nem változnak ebben a munkában.

## Mit veszünk át a jelenlegi appból?

- **Vizuális forrás:** az [Alkony állomások 3×3-as előnézetei](https://github.com/elizerpist/hajnal/tree/d06a5650ac575adf1a764847b074e3a70f70126b/assets/artwork/milestones/dusk/previews) és a hozzájuk tartozó [terepkompozíciók](https://github.com/elizerpist/hajnal/tree/d06a5650ac575adf1a764847b074e3a70f70126b/assets/artwork/milestones/dusk/composition/stations). A Csillagvonathoz és a Fordított Obszervatóriumhoz a 3×3 `detail_v4` előnézet adja az anyagmintát.
- **Amit megtartunk:** az Alkony léghajójának megvilágított rézszerkezete és rózsás vászna, a Viharkertész üvegének meleg belső fénye, a kastély sötét tömege és a világos ablakok közti kontraszt. A textúra és az anyagok különbözzenek; ne ugyanaz a színezés kerüljön mindenre.
- **Amit elhagyunk:** a régi négyzetes szigettestet, a több állomásnál megismételt X alakú sárga utat és az objektumba égetett környező gyepet. A Tycoon csempéi a saját illesztési szabályaikat követik. Az előnézet nem az RTS-be kerülő végleges kép, és a régi 3×3-as kapukiosztás nem írja felül az RTS gráfját.
- **Hajnal:** a [tényleges alapstílusból](https://github.com/elizerpist/hajnal/blob/d06a5650ac575adf1a764847b074e3a70f70126b/lib/core/theme/domain/style_definitions.dart#L292-L302) a mély indigó `#231E61`, a levendulás lila `#6D52AE` és a meleg törtfehér `#FEF9FA` a színrokonság alapja. Ezek nem kötelező festékszínek minden objektumon: a törtfehér a vásznon, vitorlán és üvegvillanáson jelenhet meg; az indigó a víznél és a mély árnyékoknál, a levendula a kő felfelé néző lapjain.
- **Alkony:** az [indigó tó](https://github.com/elizerpist/hajnal/blob/d06a5650ac575adf1a764847b074e3a70f70126b/assets/artwork/milestones/dusk/water/indigo_reflection.svg), a lilásszürke kő és az olívazöld fű az alap. Réz és mézszínű fény csak lámpákon, ablakokban és meleg felületeken. A teljes ösvény ne legyen arany fénycsík; a tó ne kapjon minden állomás alatt külön tükröződésfoltot.

## A 3×3 itt mit jelent?

Minden állomásnak **egy 3×3-as szerkesztési és illesztési területe** van. Ez nem látható téglalap, nem új lerakható csempe, és nem változtatja meg a pályát. Egységes munkasablon: 3×3 helyi rács, külön rögzített pontokkal a talphoz, az érkező ösvényekhez és az épület valódi bejáratához. Az RTS 32 egységes lépésritmusa tájékozódási alap; egy kb. 96×96 világ-egységű munkaterület jó kezdő etalon, nem kötelezően teli négyzet. A móló pallója, fa koronája vagy épület teteje természetesen túlnyúlhat a kompozíció alaprajzán, de nem fedhet le másik bejáratot vagy új mezőt.

Külön szerkeszthető rétegek: (1) helyi terep és part, (2) út és bejárati csatlakozás, (3) tereptárgy és építmény, (4) növények, vetett és talajhoz tapadó árnyék, (5) helyi fény és kapcsolható egyeztető jelölések. A panda külön marad. Minden építmény ugyanabban az ortografikus RTS-nézetben áll, nincs hátrafelé zsugorodó méretezés. A talp, az ajtó és az ösvény közös vetítésben illeszkedjen. Lépcsőt csak ott használunk, ahol a domborzat érdemben megköveteli; az architektúra tengelye és a talaj kapcsolatának már a vázlaton látszania kell.

## Állomások

| Helyszín és utak | Mit tartunk meg az Alkony 3×3-ból | Mit építünk az RTS-jelenetbe |
| :-- | :-- | :-- |
| **Kilátó · 01** | Az Alkony két hegygerince és az alacsony tópart fölé néző indulópont hangulata. | Fűvel benőtt kőperem, széles oldalirányú kilátással az öbölre. A 01 egy természetes földnyergen indul. A távcső és a pad a szélre kerül; a panda és a nagy tó a pálya része, nem az állomásképbe égetett másolat. Puha barackfény a füvön, liláskék árnyék a kő alatt. |
| **Holdstég · 02/03/12** | Felismerhető holdsarló, faanyag és meleg lámpák. | Marad a parti csomópont. A földút ott vált pallóra; a keskeny, kanyargó móló a Holdnál véget ér. Csak kis kiszélesedés a végén, nem széles terasz. A 12-es külön átkelő. A lámpák adhatnak halvány, tört függőleges víztükröt. |
| **Léghajókikötő · 05/06** | Rézfüggeszték, rózsás léghajótest és kivilágított gondola. Ez legyen a részletesség mércéje. | A két út a parti rakodósáv két végén fut be. A száraz ösvény deszkára vált a partnál; a hangár a száraz parti vállon, a léghajó a víz felé nyúló, cölöpös kikötőhelyen áll. A hajó árnyéka eléri a fát és a vizet. A járható sáv nem fut át a hajón. |
| **Fényszövő · 03/04/11/17** | Az auroraszövet és a fa-réz szövőkeret karaktere. | Nyitott műhely a tisztás szélén, jól olvasható négy megközelítéssel. A járható út a munkatér előtt és körül fut; a vászonból jövő kékeslila fény csak a közeli kőlapokra és orsókra vetül. A régi 3×3 jégfoltjait nem másoljuk rá a teljes rétre. |
| **Kockavölgy · 07/08/14** | Kék fényű átjáró és lilás kő/kristály kontraszt. | Három keskeny út a sziklák közötti szélesebb nyíláson találkozik, nem egy csempébe festett X-en. A portál a sziklarétegben ül, a tövében alacsony, lapos kővályú és visszafogott réz részletek. A hideg kék fény csak a közeli kőfelületet éri. |
| **Vámpírkastély · 08/09/15** | Sötét tornyok, meleg keskeny ablakok és masszív kapu. | A 24-es magaslat iránya marad: alsó 08-as köves emelkedő, 09 és 15 fokozatos átmenet a várteraszra. Ha a hegyoldal tovább készül, a kőrétegek a partba és a környező domborzatba fussanak. Nem második szikladarab a vár alatt. |
| **Csillagvonat · 09/10/16** | A `detail_v4` rézgőzös és a sötét, kivilágított kocsi. A régebbi matricás változat nem minta. | Kővel megtámasztott peron, boltozatos kis csarnok, rövid sínpár. A három érkezés a peron két végére és előterébe fut. A sín vizuális elem, ne nézzen ki új ösvénynek. A réz és a mézablak az Alkony hangulata, a tető indigós palaszürke. |
| **Fordított Obszervatórium · 10/16** | A `detail_v4` rézműszere és a szikla alá fordított kupola egyedi sziluettje. | A két ösvény külön teraszhoz fut ugyanazon a peremen; a két érkezési pont olvasható marad. A kupola a perem felől látható, az alatta lévő árnyék folytatódik a sziklafalra/vízre. A belső fény kicsi, enyhén levendulás; a szikla a terep része, nem névtelen lebegő lap. |
| **Viharkertész · 04/05/12** | Az üvegkupola, a réz bordák és a zöld-lila növényzet. | A legutóbbi kört nem folytatjuk most. Ha visszatérünk: a környező út maradjon folytonos, és az üvegház legyen egyetlen súlyt hordó kompozíció a tereppel. Ne térjünk vissza a széles burkolatpacához vagy az utólag ráhelyezett létrához. |
| **Kertmozi · 01/02/11** | A vászon, a textil, a meleg szegélyfény és a külön vetítési felület. | A 33-as füves jelenet a működő kompozíciós minta. Nincs lépcső vagy talapzat. Az ösvény a széksor mögött fut, a vászon oldala és a fű ugyanazt a helyi fényt kapja. Ne húzzuk vissza a vásznat a kereszteződés közepébe. |

**Hegykapu (06/07/13/17) és Gerinci tisztás (13/14/15):** megtartott csomópontok, nem új állomások és nem jár hozzájuk új jutalom. Ha 3×3-as szerkesztési keretet kapnak, a kapu legyen valódi nyereg a terepben, a tisztás pedig pár kőből és alacsony jelből olvasható pihenőpont. Ne legyenek akkorák vagy olyan fényesek, mint egy jutalomállomás.

## Kivitelezési sorrend és ellenőrzés

1. **Léghajókikötő**: első összevetés a meglévő ugyanolyan méretű Alkony-képpel, mert itt egy ellenőrzésben látszik az útból dokkolóvá vált felület, a víz és az anyagfény.
2. **Fényszövő és Kockavölgy**: két eltérő száraz terep, ellenőrizhető négy- és háromirányú érkezés.
3. **Kilátó és Holdstég**: nyitott kilátások és finom parti csatlakozások.
4. **Csillagvonat és Obszervatórium**: peron, végpálya és két jól elkülöníthető felső érkezés.
5. A meglévő Viharkertész, Kertmozi és Vámpírkastély csak akkor kap további hangolást, ha a teljes pályán tényleg kilóg valamelyik.

Állomásonként egy felirat nélküli közeli és egy számozott összeállítás kell a valódi térképen, azonos kamerával. Elsőre három kérdést nézünk: felismerhető-e kicsiben, látszik-e a súlya a terepen, és olvasható-e minden érkezés? Nem pixelpontos egyezést várunk, és nem indítunk finomhangolási kört anélkül, hogy az eltérésnek vizuális vagy használati jelentősége lenne.
