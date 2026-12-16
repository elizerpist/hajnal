# Túlélőcsomag 2 – artwork és háttér vizuális kontroll

Munkafa: `feat/hajnal-tulelocsomag-v2`, integrációs alap HUMAN145
`a7736a6eb43fae3f744fc5526710fdeb5d0584c2`. A közös átadás státuszának
forrása a `TULELOCSOMAG_2_ATVETEL.md`; ez a feljegyzés csak a célzott vizuális
kontroll mért eredménye és korlátja, nem APK-elfogadás.

Forrás: `eaaefe4508f3235c34187b190db5d6067a11f280` négy eredeti SVG-je és
`docs/prototypes/panik-v2/{Hajnal-panik-flow,Hajnal-panik-inline-editor,Paletta-proba}.png`.
Mindhárom PNG és a hét kötelező source-of-truth PNG közvetlenül átnézve.

A `evidence/tulelocsomag-v2/artwork/stage-{1..4}-{hajnal,zsalyaproba}.png`
nyolc képe a tényleges Flutter SVG-rendererrel készült, 412×884 méretben,
a JSON két nyers bizonyítási palettájával. Mind a nyolc képet közvetlenül
megnyitva ellenőriztem. Az elfogadott tókarikák, kapu/ösvény, saját írás-tópart,
és nyitott horizont alakjai megmaradtak. A zsálya–homok átfestés minden
szerepen megjelenik; a kompozíció mérete és alakjai nem változnak. Az alsó
fade a tényleges paletta felületébe fut, kemény saját footer/sáv nem látszik.
A háttér és az utolsó képsor RGB-komponenseit a render-teszt négy x-helyen,
legfeljebb 1/255 eltéréssel összehasonlítja. A nyers paletták nem új profilok;
a production felület-szerep a globális `background` színből származik.

A legacy 5/7 kontroll 320/412 szélességgel és 24/48 alsó insettel, Android
és iOS TargetPlatform alatt készült. A kezdeti első kép még nem dekódolt
háttérképet mutatott, ezért a fixture immár `precacheImage`-re és nem null
`RawImage.image`-re vár a kép előtt. A javított fixture mind a nyolc képe
újrakészült és közvetlenül átnézve: a dísz a teljes viewporton látszik, az
alsó átmenet folytonos, a segítség a safe-area fölött marad. A 320-as,
150%-os szövegű képek a súgógombhoz görgetett állapotot mutatják; emiatt a
hosszú folytatási magyarázat felső része a scroll fölött van. Az eredeti
legacy elrendezés és a hétállomásos viselkedés nem része a cserének.

Az írási kivágásnál külön méréssel azonosított felső határ: a 412×884-es
03-as SVG-ből a 312 magas editor-slot y572..884-et mutat. A forrás-render
x240,y572 színe RGB(246,210,196), míg a háttér RGB(248,241,247): a puszta
clipping legfeljebb 51/255 színugrást vágott volna a slot felső peremére.
A `SurvivalWritingArtwork` ezért kis felső alpha-fade-et kapott ugyanazon
03-as vektor körül. A kép nem cserélődik, geometria és palettaszerepek nem
változnak. A pixel-teszt hat x-pontban ellenőrzi a felső peremet és a
pointer átadását; az új `writing-crop-hajnal.png` közvetlenül átnézve is
folytonos felső átmenetet és teljes szélességű tópartot mutat.

A `evidence/tulelocsomag-v2/flow/stage-*.png` tizenkét képe a valódi
`SurvivalV2Page` négy állomását mutatja 412/24 Android, 320/48 Android
(150%-os betű és reduced motion), illetve 412/34 szimulált iOS környezetben.
Mind a tizenkét kép közvetlenül ellenőrizve. A négy jóváhagyott kompozíció
megmaradt; a teljes alsó képernyőél látható, saját footer-csík vagy kemény
vágás nélkül. A CTA-k a biztonsági margó fölött vannak. A kis szélességű
fejlécben észlelt levágott verziószám javítása után az új 320/150%-os
képen a 2-es jelölés látható; ezt a teszt is megköveteli.

A loader standard `SvgAssetLoader` cache-ét használja, immutable paletta
szerinti kulccsal. A célzott teszt egy asset-betöltést mér eltérő szélesség,
IME fel/le és megszakítás közben; második csak palettaváltáskor történik.
A méret/fókusz/óra nem kerül a cache-kulcsba. A data-role előfeldolgozás az
SVG-fordítás része, nem a build/layout/frame úté. Nincs új CSS-értelmezés,
raszterizált production kép vagy dekoratív hit-test felület.

Korlát: ezek Flutter widget-renderképek és szintetikus insets, nem fizikai
Android és nem iOS-runtime képek. A valódi Android gesztusos/háromgombos
rendszer-sáv kompozitját külön natív kontrollnak kell igazolnia. A képek
állóképek, nem bizonyítják az IME animáció simaságát. A Nothing elfogadást
Gergely végzi. Az artwork/cache/legacy és reflexió-fókusz kontrollok
átmentek; a teljes közös kapu külön életciklus-ellenőrzés miatt még nem
zöld. Az új közös geometriai kontroll
mindhárom fókuszmódot azonos méret/inset mellett hasonlítja össze a valódi
Reflexió oldallal, nyitás/zárás és félúti visszafordítás mintáival. A JSON
mentés fixture-I/O-ja `tester.runAsync` alá került. A korábbi mérésben
azonosított 26,9015625 px kapcsoló-eltérés és normál állapotú 8 px
CTA/FAB/editor eltérés a közös fejléc-elhelyezés és `WritingPrimaryAction`
javításával megszűnt. A hat új JSON a `evidence/tulelocsomag-v2/ime/`
alatt mindhárom módban 15-15 egymásnak megfelelő mintát tartalmaz; önálló
újraösszehasonlításuk legnagyobb eltérése **0,0 px**. A widgetteszt az
induló állapotot is összeveti, változatlanul legfeljebb 1 px toleranciával.
A közös geometriai kontroll státusza **DONE**. A javítás utáni normál és
mindhárom teljes fókuszkép közvetlenül átnézve is helyes: a saját tópart
megmarad, az alsó átmenet folytonos, a megfelelő fejlécváltozat és rail
látszik. A félúti és visszafordított frame-sorozat is megőrzi a rajzot.
Az állóképek és szintetikus frame-sorozatok továbbra sem fizikai mérés.

A geometriai fixture most már a képkészítési környezeti változó nélkül
is mindig betölti a valódi Roboto és MaterialIcons fontot. Csak az
artifact-írás opcionális; így a CI hit-test és tördelési kapui ugyanazzal
a fontgeometriával futnak, mint a megvizsgált képek.

A kapcsolódó Gyakorlás/Idővonal renderkontroll a
`evidence/practice-history-v2/` alatt van. A hat olvasókép és a két naptárkép
közvetlenül átnézve: világos, lekerekített olvasó, jól látható Bezárás és
Szerkesztés, típus/dátum/cím, a régi Gyakorlat saját mentett kártyája és
válasza 320×640/150% és 412×884 mellett is olvasható. A kiválasztott nap
kitöltött köre és a kijelöletlen mai nap körvonala az onboarding közös
szabályát használja; a típusos eseménypontok a kör alatt láthatók. A
Gyakorlás 412-es pozitív képén méréssel azonosított rejtett kérdés és
segédszöveg a közös heading-keret javítása után már látható, hit-testtel is
ellenőrizve. A kártya eredeti saját díszét a fixture dekódolásig megvárja;
nem a színes ikont és nem új képet rajzol a kártyára. A 320/150%-os
hosszú bevezetés görgethető; az újrafuttatott fixture a pozitív rádióválaszra
görgetve igazolja a tényleges elérhetőséget. A javítás utáni 320/412-es
pozitív képet, valamint a történeti editor normál és mindhárom teljes
fókuszképét közvetlenül átnéztem. A 412-es nézetben a kérdés és segédszöveg
látható, az eredeti kártyadísz és a mentett kártyaszöveg megmarad. A 320-as,
150%-os nézet a hosszú bevezetés görgetett állapotát mutatja; a szöveg és
cím a saját scrollozható beviteli területükön marad, az alsó gombok továbbra
is elérhetők. A történeti nézet a 2025.12.04-i saját dátumot, régi kártyát
és saját címet tartja meg; a fókuszváltozatok a meglévő közös hullámot és
railt használják. A közös elsődleges gomb szélességjavítása után az új
`historical-normal.png` képet is közvetlenül ellenőriztem: a Mentés gomb a
két tartalmi margó közötti teljes szélességet kitölti. A legutóbbi hat
IME-JSON önálló újraösszehasonlítása ismét mindhárom módban 15-15 páros
mintát és legfeljebb 0,0 px eltérést adott, a hárommódú kapcsoló helyét is
beleértve. A vizuális és szintetikus paritás-kontroll kész, a teljes
közös regressziós/életciklus-kapu ettől külön még nem tekinthető zöldnek.

A közös `HajnalSystemSurface` a painted viewportot és a régebbi Android
rendszer-sáv tartalékszínét ugyanahhoz a `HajnalStyle.background` értékhez köti,
a témából számolt kontrasztos ikonokkal. A háromgombos nav scrim kikapcsolása
a meglévő reward-overlay mintát követi. A
[Flutter API dokumentációja](https://api.flutter.dev/flutter/services/SystemChrome/setSystemUIOverlayStyle.html)
szerint API35 edge-to-edge módban maga a navcolor mező nem érvényesül; ezért
a teljes háttér és a transzparens rendszerfelület a tényleges kompozíció.
Az [Android rendszer-sáv útmutató](https://developer.android.com/develop/ui/compose/system/system-bars)
a háromgombos sötétítő réteghez a contrast-enforced false szabályt írja le.
Ettől nem változik a képrögzítés, a Recents vagy az alkalmazászár védelme.
A stílusmezők widgettesztje nem állítja, hogy minden launcher/OS engedi ugyanazt;
a natív képeknek kell igazolniuk az adott platform kimenetét.

## Végső natív kiegészítés – 2026-12-16

Forrás ff773889c9dd7c3b68126899ad1a9aaccd05ebdd, Actions 49799295902: minden
natív és privacy kapu PASS. Közvetlenül átnézett 24 rendszerkép és 7 Flutter-pár
igazolja mind a 4 állomást, a 3 fókuszmódot és mindkét Android navigációt, a
háromgombos IME fel/le párt is. Saját footer-csík vagy kemény háttérvágás nincs.
Az Android IME a saját fekete alsó rendszerfelületét adja; csukott IME-nél
az app témaszínű kompozitja tér vissza. A 8 állomáskép rendszerhatárán legfeljebb
1/255 csatornaeltérés, a legalsó pixel a témaszíntől is legfeljebb 1/255-re van.
A 2 natív MP4 hibamentesen dekódolható (17,124 s / 484 és 14,397 s / 417 frame), a
valós IME-frame/állapot kapu mind a 3 módban és megszakításnál PASS. A korábbi
natív bizonyítási hiány lezárult. Fizikai Nothing és natív iOS továbbra sem
ellenőrzött; a korábbi iOS képek szimulált insets-kontrollok.
