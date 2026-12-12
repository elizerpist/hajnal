# Történetem – négy listanézet

Bázis: `aa62cc315fe8c236160f99d1b1eb85f61a0436a0`; feature ág: `feat/hajnal-idovonal-nezetek`.
A [követelménylista és architektúrakártya](../../docs/superpowers/plans/2026-12-12-history-layouts.md) tartalmazza a T1–T4 kapukat és a közös mechanizmus tulajdonosait.

A [megnyitott A/B/C terv](../../docs/prototypes/HAJNAL_IDOVONAL_A_B_C_MINTA.png) vizuális koncepcióját követjük; képpontos összehasonlítás vagy ízlésbeli pixelhangolás nem készült. Az alábbi képek a tényleges `HistoryPage` Flutter-widgetrenderjei, ugyanazzal a szintetikus mintával, magyar lokalizációval és betöltött betűkészletekkel. Nem személyes mentésből készültek.

- [A – Hónapsáv](Hónapsáv.png): rögzített, aktuális év+hónap sáv és egyszeri napfejléc, külön kártyákkal.
- [B – Dátumgerinc](Dátumgerinc.png): egyszeri napszám és hétköznap a kártyákhoz kapcsolódó gerincen.
- [C – Hónapmutató](Hónapmutató.png): teljes lista mellett külön hónapsáv, évválasztással; a teljes aktuális hónapnév és év a lista fölött látszik.
- [Keskeny, nagybetűs kontroll](narrow-large-text.png): 320×640 és 150%-os szöveg, egy elérhető eseményhez görgetve. Mindhárom új változatot ugyanezen mérettel és szövegskálával teszteljük; egy reprezentatív C-kép készül. A többi kép 412×892, DPR 1.

Az ellenőrzés a valós `HistoryPage` → `HistoryController` útvonalat használja injektált teszt-store-ral. A korábbi history-tesztek a naptárat, a szűrőt és a tényleges adapterek működését is ellenőrzik. Az új képernyőállapot és a közös kártya nem ír preferenciát vagy adatbázist.

T3 nagy minta: 731 napi jegyzet, 300 azonos napi reflexió, kezdet és lezárás = 1033 esemény, 2024–2026 évhatárokkal. A vizsgálat az összes mountolt eseménytile-t számolja, a cache/offstage elemekkel együtt; nem csak a látható szövegeket keresi. Távoli decemberi sor kezdetben nem létezik a widgetfában, indexugrás után igen. Induláskor A=19, B=21, C=19, a decemberi ugrás után 20 tile volt mountolva a cache-sel együtt. A három új layout azonos sorindex-objektumot használ. A szűrés és adatfrissítés érvényteleníti a korábbi hónapcélokat; a már üres hónap nincs az indexben.

Egyetlen új, indokolt prezentációs függőség: `scrollable_positioned_list: 0.3.8`, ellenőrzött pub.dev lockfile-hash-sel. A projektben nem volt használható indexelt távoli-sor ugrás; a csomag változó magasságú sorokat is logikai indexszel céloz. Importja kizárólag a közös HistoryTimeline viewportban engedélyezett. Nincs saját görgetőmotor, pixelbecslés vagy GlobalKey-lista.

## Ellenőrzések

- [Kiinduló history-kontroll](baseline.log): 10/10 sikeres.
- [Új választó elvárt piros próbája](red.log), [sorindex-újrahasználat piros szerkezeti próbája](cache-red.log).
- [Végső formázás](final-format.log): 28 fájl, 0 változás; [célzott analyze](final-analyze.log): tiszta.
- Az egyszeri [összevont history + teljes boundary suite](final-tests.log) 98 sikeres / 3 sikertelen esetet rögzít. A három hiba régi szerkezeti elvárás volt: az új import- és gesztustulajdonos, valamint a memóriás pozíciófigyelő-gyártás pontos megengedése hiányzott. Ezek javítása csak tesztkódot változtatott; sem tiltott I/O-t, sem általános függőségkivételt nem engedélyez.
- A két érintett boundary-fájl [javítás utáni próbája](boundary-fixed.log) **19/19 sikeres**; [analyze](boundary-analyze.log) tiszta, [formázás](boundary-format.log) változatlan. A valódi `file.create()` továbbra is tiltott, ezt külön negatív kontroll is igazolja. A többi 83 teszt végleges alkalmazáskódon már az összevont körben sikeres volt; új teljes kör nem indult.

| Kapu | Státusz | Bizonyíték |
|---|---|---|
| T1 | DONE | history_layouts_test + meglévő history widget/controller/repository/törlés próbák |
| T2 | DONE | tapadó A, egyszeri B napjelölés, C kétirányú éves ugrás, filter és adatfrissítés |
| T3 | DONE | 1033 esemény, cache-t is számoló tile-mérés, azonos sorindex és távoli sor/duplázás ellenőrzése |
| T4 | DONE | közvetlenül megtekintett A/B/C és keskeny/nagybetűs PNG-k, overflow és elérhetőség widgetellenőrzése |

A helyi Flutter-ellenőrzés Ubuntu/proot alatt készült. APK-build és telefonos teszt nem része ennek a feladatnak. A térkép, assetek, v19 migráció és kiadási kapuk változatlanok.


## HUMAN-kiadás előtti overflow-javítás

A későbbi normál CI-próba a képrögzítéskor betöltött fontok nélkül 48 px-es
alsó overflow-t tárt fel. A javítás, az évmenü és az utolsó évre ugrás
regressziója, a források és az aktuális ellenőrzési állapot a
[javítási jegyzékben](narrow-overflow-fix.md) szerepelnek.
A korábbi fenti képek és naplók az eredeti implementációs mérföldkő bizonyítékai.
