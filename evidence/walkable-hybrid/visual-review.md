# H03/H06/H08 – végső képi átvétel

Forrás: a rögzített hibrid prompt, 38-as képernyőterv és v137-es appképek. A képernyőterv és az appalap képei közvetlenül megnyitva; a cél a megadott kompozíció és működés, nem pixelhangolás. A végleges bizonyíték `capture-report.json`:62 tényleges Flutter-állapot, revision2a1c66925abd2bfe; a végső capture1/1PASS, a source comparison sikeres. Ubuntu/proot szoftveres render, nem fizikai telefon.

| Állapot | Vizsgálat | Eredmény |
| --- | --- | --- |
| Klasszikus/Hegyvidék normál és nyitott menü | Mind a négy eredeti PNG megnyitva; SafeArea HUD, két sor, két greenhouse thumbnail, lavender/check, név és ugyanaz a panda | DONE |
| 320×640/150% és 412×892 | Végső22widget, overflow/semantics/keyboard/outside/Back/same-choice assertionök változatlanok | DONE |
| Kilátó és sétafázisú váltás | Köztes/fifth-boundary mindkét mapen; azonos logikai szegmens/fázis és egyenleg, egyetlen panda | DONE; modell/controller/widget és valós képsor együtt |
| Híd12, viadukt15, kastélylépcső, obszervatórium | Mindkét map nyolc landmark PNG-je közvetlenül megnyitva; panda az úton, közeli korlát helyes takarással, nincs statikus actor | DONE |
| Overview, 0,73/1,37 tört zoom | Közvetlen source/app/diff eredetik és a teljes review-lap megnyitva; az eredeti subunit viewport-hiba a két mátrixépítésben javítva | DONE |
| Mozgó LOD 0,95/0,99/1,01/1,05/1,1 és kész kép | Mind18cameraállapot tényleges matrix/DPR/crop kapun át, source/app/diff review-lapon megnyitva | DONE; nincs hiányos fedés, pixelazonosság nincs állítva |
| 4×/DPR3–4 út/erdő/ablak/gyűrű | Mind16natív kész kép, eredeti1080²/1440² pixelek; reprezentatív eredetik és minden részlet review-lapja megnyitva | DONE |
| Korlát–lámpa–üvegház rétegsorrend | Közvetlen eredeti16×source és végső app-eredeti egymás mellett megnyitva; lépcső/árnyék/korlát/fény helyes | DONE |
| Hideg ugrás és irányváltás |6külön natív cold összevetés; a durvább gyűrűkép és kész társa közvetlenül megnyitva | DONE mint ellenőrzés;12alulmintavételezett frame nyitott minőségi kockázat |
| Fizikai élesség/UI-raster p95 | Tulajdonosi telefonos átvétel | PENDING, USER ONLY |

A source comparison nem változtatott pixelt vagy kamerát:16kész+6hideg+18camera+4UI kapu. A kameraösszevetés csak a mért HUD alatti natív téglalapot vágja, nincs fit/resize/alignment vagy mask. A review-lapok külön kicsinyített áttekintők, nem mérési alapok. A nyers RGB/alpha adatok és diffek teljesen megmaradnak a JSON-ban. A kameraáttekintők nagyobb pixelkülönbségeit nem rejtjük el és nem állítjuk néhány AA-pixelnek. Vizuálisan nem látszott tartalomhiány, geometriai eltolódás, kettős él vagy csempevarrat; ez szoftveres ellenőrzés, nem fizikai elfogadás.

A12hideg minőségi frame összes87 725 333µs és leghosszabb7 614 566µs fennállása PNG/I/O és tesztpumpálás által is nyújtott harness wall time. A nulla hideg eltérés célját ez nem teljesíti. A meleg műveletek összes ilyen deltája0; új teljesítménykör vagy automatikus visszaváltás nem következik az átadásból.
