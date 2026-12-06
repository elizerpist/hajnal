# Hajnal · erdei állomások, V7

A hat pályagrafika szerkeszthető, natív SVG. A hat új jutalom képgenerálással készült fotórealisztikus jelenet. A Kilátóhoz a meglévő telefonkép pandáját szerkesztettük. A grafikai átadás commitja `3b031d9afcbd01f3b67f34cfd5957773d89a1297`.

## Állomáslapok

| Méret | Léghajókikötő | Viharkertész |
| --- | --- | --- |
| 1×1 | Rozsdavörös farkú postahajó egy kicsi fapalló mellett. Az árbóc végén kikötőfény ég. | Rézcsapos asztal, rajta üvegbúra, benne kis zivatar és két növény. |
| 2×2 | Zöldes teherszállító, külső raktér, átrakodóládák, magas árbóc és fenyves. | Aszimmetrikus nyeregtetős palántaház, kísérleti búra, veteményágyások és gyűjtőmedence. |
| 3×3 | Nagy, bordó vezérsíkú utasszállító, teraszos rakpart, külön hangár és jelzőárbóc. | Üvegezett, rézbordás kupola oldalhajóval, felhőket termő gyümölcsös és öntözőkert. |

![A hat szerkeszthető állomás rajza](allomaslapok.webp)

Egy cella 128 rajzi egység. Az egyedi partkontúr, az útpálya és a talajdíszek a talajsíkhoz tartoznak. A léghajók, árbócok, üvegházak és fák saját talpponton álló objektumok. A térképen a meglévő erdei rajzoló forgatja a talajt és állítja függőlegesre a felépítményeket. A három méret külön kompozíció. Az új állomásokon a pandaszereplő a nyereményfotókon látható.

Az üzemi talajok a `assets/artwork/milestones/forest/stations/`, a kellékek a `props/`, a transzparens, 384, 768 és 1152 px-es PNG-k a `previews/` alkönyvtárba kerültek. Az [állomásleíró](allomasok.json) megadja mind a tíz új kellék méretét és talppontját, a hat talajkontúrt, a kapukat, a parti sziklákat és a kártyák horgonypontjait. E bejegyzéseket a fejlesztő a már használt katalógusba integrálja. A teljesen összeállított, Inkscape-ben külön is megnyitható SVG-k a két állomás mesterkönyvtárában vannak. [Léghajókikötő](../../../../art-source/milestones/leghajokikoto/) · [Viharkertész](../../../../art-source/milestones/viharkertesz/)

## A külön nyitható fotók

| Állomás | Belső médiakulcs | Kompozíció |
| --- | --- | --- |
| Léghajókikötő | `leghajo_kikotes` | Harmatos fapalló a fenyők fölött. A kikötőmester panda a felé ereszkedő léghajó kötelét fogja. |
| Léghajókikötő | `leghajo_gephaz` | Meleg rézfényű gépház. A szerelő egy iránytű felett lebegő, tenyérnyi léghajó hajtását hangolja. |
| Léghajókikötő | `leghajo_felhotenger` | Nyitott kosárból a navigátor szextánssal mér. Odalent a léghajó árnyékát szivárványszínű gyűrű öleli körül. |
| Viharkertész | `vihar_bura` | Az esti Budapest fölötti üvegházban az esőkabátos panda rézcsapon szabályoz egy búra alatt villámló apró zivatart. |
| Viharkertész | `vihar_ultetes` | A panda vizes földbe ültet egy palántát. Lombja apró viharfelhő, a gyökerei között fény fut. |
| Viharkertész | `vihar_szuret` | A létrán álló kertész kosárba szüreteli az ágról lógó esőfelhőt. Az eső alatt kis szivárvány ragyog. |

A búrás kép forrása a korábbi beszélgetésből visszakeresett jelenetleírás. A korábbi rasztert nem sikerült azonosítani, ezért ebből a szöveges referenciából készült az új felvétel. Mind a hat végleges képgenerált forrást is tartalmazza a két mesterkönyvtár. A telefonexport 1080 × 2412 px, a négyzetes kártya 512 × 512 px. Mindegyikhez külön kivágás tartja együtt a pandát és a jelenet tárgyát. A fájlnevek és az akadálymentes címkék a teljes képernyős nézőben rejtve maradnak. [Méretek, kivágások és SHA-256](jutalmak.json)

![Hat telefonkép az önálló kártyáikkal](jutalomkepek.webp)

## Fényszövő és Kilátó

A Fényszövő 3×3-nál a négy középvonal minden vonalvastagságnál egyetlen összetett SVG-útba került. Így a közös szegély és a kitöltés folytonos, a négy külső kapu ugyanott van. Az üzemi SVG és a méretválasztóban látott PNG is javítva van.

A Kilátó jutalomképén a panda egyik oldalára helyezi a testsúlyát. A fekete vállöv és a világos bundarész szőrszálai oldalirányban folytatódnak. A régi és az új, dekódolt 1080 × 2412 kép különbsége az `[330,1326,791,1836)` téglalapba esik. Az azon kívüli táj képpontjai egyeznek. Az eredeti médiakulcs és a kártya korábbi `[0,866,1080,1080]` kivágása megmaradt.

![A Fényszövő útkeresztezése és a Kilátó pandája a korábbi és a javított rajzon](ket-javitas.webp)
