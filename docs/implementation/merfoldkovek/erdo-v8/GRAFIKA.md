# Kockavölgy és a Holdstég déli partja

A Kockavölgy az erdős pálya Minecraft-témájú állomása. A szögletes építőelemek a műhelyben, a táróban és az átjáróban jelennek meg. A körülöttük lévő part organikus, a homokút az erdő meglévő színét és szélességét használja.

| Méret | Külön megrajzolt jelenet | A térképen olvasható részlet |
| --- | --- | --- |
| 1×1 | Bambuszműhely | Rácsozott munkapad kéziszerszámmal és faanyaggal, mellette tagolt bambusz |
| 2×2 | Érctáró | Gerendázott bánya, türkiz érces kőtömbök, az előtérbe kifutó sín és csille |
| 3×3 | Ibolyakapu | Obszidián átjáró ametisztfénnyel, kőlépcsők és a szomszédos teraszról lezúduló patak |

A három négyzetes, szerkeszthető mester-SVG az `art-source/milestones/kockavolgy/` mappában van. A talaj, az álló kellékek és a nyitott part díszei külön rétegek. Az app használatára ugyanezek a szerkeszthető SVG-k külön fájlokba és talppontokkal ellátott katalógusbejegyzésekbe kerültek. Az RGBA állomáselőnézetek rendre 384², 768² és 1152² pixelesek. A 128 egységes cella és a 24 egység széles kapuk biztosítják a régi lapkákhoz csatlakozást. [Térképlapok](allomaslapok.webp) · [Katalógus](allomasok.json)

A három ajándékhoz három önálló eredeti képmester készült. **A híd záróköve** nappali környezetkép a patak fölé emelt tömbbel. A **Lámpás a mélyben** közeli portré, a türkiz érc és a meleg bányalámpa közötti pandával. **Az ibolyakapu** éjszakai, hátulról látott jelenet, a portál mögött egy másik napszak tájával. A címek azonosítást szolgálnak a katalógusban. A fullscreen képbe és a kártyába nem került szöveg vagy keret. A telefonos, 1080×2412-es RGB képek nagyítása aránytartó, a három 512×512-es kártyához a motívum alapján külön kivágás készült. Az eredeti képméret, a két kivágás és mindhárom export ellenőrzőösszege visszakereshető. [Képválogatás](jutalomkepek.webp) · [Pontos exportadatok](jutalmak.json)

A Holdstég kanyarjának középvonala és szélessége változatlan. A forrás és a futásidejű kontúr összevetésekor 351 keresztmetszetből eredetileg 165-nél került az út egy része a szárazföldön kívülre. Az új parton ugyanez az érték nulla. Az ellenőrzés a déli kaputól a palló alatti csomópontig végig követi az utat. A szabadon látszó szakasz homokszínét külön ellenőriztük az előnézetben és 705 mintán az alkalmazás négysarkú perspektívájával vetített grafikai raszterben. A tényleges Android-rajzolás átvételi lépése a fejlesztői promptban szerepel. [A javított part](holdsteg-ut.webp) · [Grafikai ellenőrzés](verify_artwork.py)
