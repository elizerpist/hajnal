# Történetem: négy listanézet – végrehajtási terv és architektúrakártya

Bázis: `aa62cc315fe8c236160f99d1b1eb85f61a0436a0`, ág: `feat/hajnal-idovonal-nezetek`.
A felhasználó a kész, részletes prompt végrehajtását kérte. A terv ezt konkretizálja; új dizájndöntést vagy preferenciát nem vezet be. A közös kártya és soradat miatt szorosan összefüggő munka, inline végrehajtással.

## Források és határok

- `docs/implementation/HAJNAL_IDOVONAL_NEGY_LISTANEZET_IMPLEMENTACIOS_PROMPT.md` teljes dokumentum.
- `docs/prototypes/HAJNAL_IDOVONAL_A_B_C_MINTA.png` közvetlenül megnyitva: A tapadó lilás hónapsáv és napcsoportok; B keskeny napgerinc; C jobb oldali index, szabad teljes lista. A nyíl és a pixelpozíció nem szerződés.
- `docs/implementation/HAJNAL_IDOVONAL_SZURES_IMPLEMENTACIOS_PROMPT.md` meglévő szűrési/adatgazda-szerződés; ennek régi APK-kérése nem része ennek a feladatnak.
- Flutter-spec §6, §7.1 és a napi reflexió idővonali hivatkozásának szabályai; `docs/implementation/HISTORY_ACCEPTANCE.md` meglévő kontroll.
- Megnyitott stílusreferenciák: `docs/references/source-of-truth/haladas_naptar_stat.png`, `docs/references/source-of-truth/designnkovetelmenyek.png`.
- `html-prototypes/app-shell/index.html` History kártya-, ikon-, szűrő- és metrikamechanizmusa áttekintve; HTML-változás nem szükséges.
- Térkép, assetek, v19 migráció, adatbázis, kiadási kapuk változatlanok. Nincs új preferencia vagy adatírás. Nincs APK-build.

## Tulajdonosok és közös mechanizmus

- Egyetlen rendezett/szűrt adatforrás: `HistoryController.visibleEvents(period)`; a meglévő store/repository olvasási és törlési útja változatlan.
- Nézetválasztás: `HistoryPage` képernyő-élettartamú állapota. Időszak és szűrő továbbra is a controlleré; naptári nap továbbra is a `HistoryCalendar` állapota.
- Közös tiszta sorleírás: hónap-, nap- és eseménysorok, év+hónap → első sor index, az input sorrendjének megőrzésével. A fejezet az eseménylista azonosságával cache-eli; elrendezésváltáskor ugyanaz a modell kerül a kiválasztott lazy viewportba. Nincs widget-előépítés.
- Egyetlen kiemelt `HistoryEventTile` birtokolja az ikont, kártyát és a meglévő dialog/műveleteket. Az Eredeti és a naptár ugyanazt használja, eredeti dátummal és geometriával; A/B/C elrejti a kártyán ismételt dátumot.
- Közös `HistoryTimeline` indexelt lazy viewport A/B/C-hez; B soronként rajzol napgerincet, nem teljes napi Columnnal. A rögzített hónapsáv az első látható sor hónapját követi. C külön szélességet kapó hónapindex, csak elérhető hónapokkal, évválasztással és nevesített szemantikus műveletekkel.
- Nincs meglévő indexelt távoli-sor ugrás a projektben. A minimális új prezentációs függőség `scrollable_positioned_list: 0.3.8`; a hivatalos [API](https://pub.dev/packages/scrollable_positioned_list) szerint indexelt builder, `jumpTo(index:)` és látható elemek figyelése. A normál Flutter görgetést használjuk, saját motor és pixelbecslés nélkül. Görgetéskor csak a viewport által jelzett sorokat nézzük.
- Vizuális döntések: meglévő HajnalStyle + HistoryVisual + HistoryEventAppearance; közös új méret/stílus csak a HistoryVisualban.
- Rétegek: UI → meglévő controller → HistoryStore / HistoryDeletion → meglévő adapter. A sorleírás Flutter- és I/O-független.
- A `HistoryPage` a bekötés után 537 soros, de csak a meglévő hero/fejezet/statisztika prezentációját és képernyőállapotát tartalmazza; az adatrendezés, szűrés és I/O továbbra is más tulajdonosnál van. A közös eseménykártyát a három új fogyasztó előtt külön fájlba emeltük; további, sorhossz miatti bontás nem szükséges.

## Ellenőrzési sorrend

- [x] Célzott widget- és boundary-tesztek előbb, elvárt piros eredménnyel.
- [x] Közös kártya kiemelése, sorleírás, A/B/C lazy viewport, hero-választó.
- [x] T1–T3 viselkedési és építésszám-próbák, szükség esetén a hibás viselkedés célzott javítása.
- [x] T4: egy kép A/B/C nézetenként ugyanazzal a mintával, keskeny és nagybetűs kontroll. Közvetlen képi ellenőrzés, pixelhangolás nélkül.
- [x] Egy összevont végső format/analyze + érintett history/boundary tesztkör; commit és push feature ágra, APK nélkül.

| ID | Forrás | Kódterület | Elfogadás | Bizonyíték | Állapot |
|---|---|---|---|---|---|
| T1 | prompt hero/adat/szűrés | HistoryPage, HistoryEventTile | Eredeti indul; négy menüpont; választás időszakok és naptár között megmarad; szűrés, számok és műveletek változatlanok | valódi HistoryPage widget/regresszió | DONE |
| T2 | prompt A/B/C | sorleírás, HistoryTimeline | egy napfejléc, minden külön kártya; A tapad/levált; B napgerinc; C változó magasságnál előre/hátra indexugrás, évhatár és szűrés | célzott widget + soradat teszt | DONE |
| T3 | prompt lusta render | indexed builder, soradat cache | csak viewport-sorok épülnek, sok aznapi esemény sem eager; távoli sor csak ugrás/görgetéskor; nincs duplázás vagy képkockánként új csoportosítás | felépült tile-ok száma, nagy fixture, boundary | DONE |
| T4 | A/B/C PNG és prompt stop | HistoryVisual, timeline/hero | három felismerhető koncepció, keskeny/nagybetűs használhatóság | 3 kép + keskeny/nagybetűs kontroll közvetlen megtekintése | DONE |
| ARC | architektúrakapu | history alkalmazás/prezentáció | egy filtergazda, egy műveleti tile, nincs UI I/O, egy indexelt engine, helyes függőségi irány | boundary suite + kódellenőrzés | DONE |

## Lezárás

- A végleges alkalmazáskódon egy összevont `test/history test/architecture` kör futott: 98 sikeres, 3 régi szerkezeti elvárás elbukott. Ezek a konkrét új importtulajdonosokat/gesztusgazdát és a kizárólag memóriás `ItemPositionsListener.create()` gyártást nem ismerték. A két érintett tesztfájl frissítése után 19/19 sikeres, beleértve a fájlírás tiltásának külön negatív kontrollját. Második teljes csomagkör nem futott; az alkalmazáskód a fókuszált ismétlés alatt nem változott.
- A célzott analyze tiszta; a módosított két architektúrateszt új elemzése is tiszta. Formázás: 28 érintett fájl változatlan, majd a két módosított boundary-fájl is változatlan.
- T1: valódi HistoryPage/HistoryController, kezdeti Eredeti, négy választás, naptár/filter/időszak megőrzése és minden elrendezésben közös részlet/szerkesztés/gyűlés/részvétel-visszavonás.
- T2: tapadó hónapváltás, azonos naphoz külön kártyák és egy dátumjelölés, változó magasságú többéves indexugrás mindkét irányban, normál görgetéshez igazodó aktív hónap, szűrés és adatfrissítés.
- T3: 1033 eseményből induláskor A=19, B=21, C=19 tile mountolva a cache-sel együtt; decemberi ugrás után 20. A távoli esemény előtte hiányzik a fából, utána jelen van; nincs duplázás. A három új layout ugyanazt a sorindex-objektumot használja.
- T4: A/B/C és 320×640 / 150% kontroll PNG közvetlenül megtekintve; a cím és ikon görgetve elérhető, nincs Flutter-overflow. Az A/B/C referencia a végső ellenőrzéskor is újranyitva. Nem készült pixelhangolás.
- Részletes [képek és tesztnaplók](../../../evidence/history-layouts/README.md). Nincs nyitott T1–T4/ARC tétel. APK és fizikai telefonos teszt nem része a megbízásnak.
