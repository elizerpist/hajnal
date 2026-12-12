# Hónapsáv overflow – javítási ellenőrzőlista

Bázis: `9dd99e8c3f9f860a9f7062fb1fa756ed83f100b8`.
Forrás: a felhasználó blockerjavítási kérése, [48951180528](https://github.com/elizerpist/hajnal/actions/runs/48951180528), `history_layouts_test.dart:439`.

Kompakt architektúrakapu: a meglévő idővonal-prezentáció layoutja a gazda;
új állapot, adatút, görgetőmotor, token vagy második mechanizmus nem készül.
A közös `HistoryTimeline` lazy viewport és `HistoryController` szűrés marad.
A konkrét érintett Flex: `HistoryTimeline` külső, függőleges Columnja,
`history_timeline.dart:104`, `BoxConstraints(w=284.0, h=48.0)`.
A javítás tulajdonosa a szülő `HistoryPage` fejezet-elrendezése:
a felső blokk csak az új listanézetekben kap a rendelkezésre álló hely
40%-ára korlátozott, görgethető területet; a lazy viewport az összes maradék
helyet kapja. Az Eredeti és a naptár változatlanul közvetlenül rendereli a
közös, egyetlen helyen létrehozott bevezető widgetlistát.
A felső blokk meglévő vezérlői szűk helyen görgetéssel elérhetők;
új állapot vagy adatírás nincs.
Szorosan összefüggő, egyetlen layoutjavítás: inline végrehajtás.

| ID | Forrás | Terület | Elfogadás | Ellenőrzés | Állapot |
|---|---|---|---|---|---|
| F1 | CI + felhasználó | history_layouts_test | 320×640, DPR 1, 150% szöveg; konkrét Flex az exceptionből | [eredeti bukó teszt](overflow-red.log), részletes FlutterError | DONE |
| F2 | felhasználó | HistoryPage | nincs skálacsökkentés, levágás vagy tesztgyengítés | [végleges célzott teszt](overflow-final-tests.log), 40/40 | DONE |
| F3 | felhasználó | HistoryTimeline / HistoryPage | olvasható, görgethető lista, tapadó hónap, szűrés, lazy render | [végleges célzott teszt](overflow-final-tests.log), valós fonttal zöld képi kontroll | DONE |
| F4 | felhasználó | git / HUMAN | térkép és DB érintetlen; commit/push; új SHA, teljes online kapu, majd aláírás | diff ellenőrizve; a commit/push és az exact-SHA workflow az implementációs ellenőrzés után következik | PARTIAL |
| F5 | felhasználó | APK-átadás | letöltött bájtok hash-e és közvetlen link | kiadási fázis: a workflow után a letöltött APK-n ellenőrzendő | NOT DONE |
| F6 | legújabb felhasználói kérés | HistoryMonthIndex | egyetlen elérhető évmenügomb, tágas évlista, teljes aktuális év a lista fölött | 320×640 / 150%, legalább 48 px gomb és 160 px menü; 40/40, képrögzítés nélkül | DONE |
| F7 | évváltás valós fonttal talált hibája | HistoryTimeline | rövid utolsó év célhónapja is felülre ugorhat, a fejléc nem vált vissza | külön regresszió normál CI-fonttal + zöld képrögzítéses próba | DONE |

A folytatási utasítás feloldotta a javítható kód-/teszthibák miatti stopot.
F6 kompakt kapu: a meglévő `HistoryMonthIndex` popup-triggerének renderje
változik; a `PopupMenuButton<int>` évlistája, a kiválasztási callback és az
egyetlen `HistoryTimeline` scrollgazda marad. Nincs új állapot vagy adatút.
Az aktuális év már a közös `history-current-month` fejléc része; nem másoljuk.
Helyben csak history és fókuszált boundary/analysis fut, a teljes kapu CI-ben.

F7 kompakt kapu: az indexelt listának a már használt alsó paddingja kap
viewportnyi helyet, hogy az utolsó rövid célcsoport is felülre igazítható
legyen. Gazda a meglévő `HistoryTimeline` / `ScrollablePositionedList`;
nincs második görgetőmotor, új controller vagy állapot. A/B marad a régi
16 px-es alsó paddingon. A szűrés és a naptár adatútja változatlan.

## Korábbi stop – a folytatási utasítás feloldotta

Ubuntu/proot, `flutter test --no-pub test/history/history_layouts_test.dart
--plain-name "A B C visual evidence and narrow enlarged text control"
--reporter expanded`. Sem az eredeti viewport, sem a betűskála, sem az
exception- és elérhetőségi ellenőrzések nem változtak. A CI-vel egyezően
`HAJNAL_LAYOUT_CAPTURE_DIR` nélkül futott, külön fontbetöltés nélkül.

Az első helyi reprodukció a CI-vel egyező 48 px alsó overflow-t adta.
Az egyetlen layoutjavítás után a teszt túljutott a Hónapsáv és Dátumgerinc
szűk/nagybetűs ellenőrzésein. A Hónapmutató évválasztójánál új hiba:
`history_month_index.dart:60`, vízszintes Row,
`BoxConstraints(0.0<=w<=48.0, 0.0<=h<=Infinity)`, 24 px jobb oldali overflow.

A felhasználó újabb blocker esetére előírt megállása miatt nincs további
javítási vagy tesztkör, nincs commit/push és nincs új HUMAN-futás.
A változás ellenőrizhető helyi WIP; nem átadott vagy kiadott javítás.
Az eredeti SHA foglalása érintetlen. Új futáslink nem keletkezett.


## Javítás és végleges helyi ellenőrzés

- A WIP Hónapsáv-helyfoglalását megtartottuk. A teljes history-próba feltárta,
  hogy az Eredeti szűrőtörlője a WIP-ben görgetés mögé került. Az új korlát
  ezért csak A/B/C-re vonatkozik. A közös bevezető tartalma a bázissal azonos
  (csak Dart-formázás változott); nem készült másolat vagy új adatgazda.
- Az évmenü a meglévő `PopupMenuButton<int>` egyetlen, évvel megnevezett
  ikontriggere; az évlista legalább 160 px széles. A teljes év+hónap továbbra
  is a közös fejlécben szerepel. A teszt ellenőrzi a menü elérhetőségét,
  méretét és az évváltást. Nincs új preferencia vagy mentésírás.
- A valós fonttal végzett kontroll a rövid utolsó évre ugrásnál talált hibát:
  a régi végső térköz mellett nem maradt hely a célhónap felső igazításához.
  A [külön regresszió normál CI-beállításokkal is piros](final-year-red.log).
  A Hónapmutató viewportnyi alsó paddingja teszi lehetővé az igazítást;
  A/B, a sorindex és a látható hónap követésének algoritmusa változatlan.
- Végső helyi parancs: `flutter test --no-pub test/history
  test/architecture/history_boundary_test.dart --reporter expanded`, Ubuntu/proot,
  képrögzítési környezeti változó nélkül: **40/40 sikeres**.
  [Napló](overflow-final-tests.log). A 320×640, DPR 1, 150% ellenőrzés mindhárom
  új elrendezésen lefutott, az eredeti exception- és elérhetőségi elvárásokkal.
- Lazy próba: 1033 eseményből A=19, B=21, C=19 mountolt kártya a cache-sel;
  decemberi indexugrás után 20. A tapadó fejléc, a szűrő, a naptár, a közös
  műveletek és a kétirányú indexugrás ellenőrzése zöld.
- [Célzott analyze](overflow-analyze-final.log): 4 érintett fájl, nincs probléma.
  Formázás a végső célzott teszt előtt. A teljes alkalmazásteszt és a v19
  sémakapu helyben nem futott újra; ez a HUMAN workflow feladata az új SHA-n.
- A produkciós diff kizárólag a három history prezentációs fájlra korlátozott.
  Térkép, adatbázis, sémaverzió, függőségek, buildkapuk és személyes mentés
  nem változtak. A régi SHA foglalását nem töröltük és nem futtatjuk újra.

- [Valós fonttal ismételt képi kontroll](overflow-capture-final.log): 1/1 zöld,
  a külön betűkészlet nélküli 40/40 után. A végleges [Hónapsáv](fixed/Hónapsáv.png)
  és [320×640 / 150% Hónapmutató](fixed/narrow-large-text.png) közvetlenül
  megnyitva: olvasható hónap+év, elérhető évmenügomb és görgethető eseménylista.
  A felső blokk scroll viewportja teszi elérhetővé a magas tartalmat;
  nem eltüntető ClipRect, kisebb font vagy kivétel-elnyelés javítja az overflow-t.
  [B](fixed/Dátumgerinc.png), [C normál méreten](fixed/Hónapmutató.png).
- Az implementációs tételek F1/F2/F3/F6/F7 DONE. F4/F5 a kért sorrend szerinti
  kiadási fázis: commit és push után exact-SHA HUMAN workflow, majd a letöltött
  fájl azonosításának eredménye a kiadási artifact-jegyzékben és az átadásban.
  A teljes helyi alkalmazástesztet nem dupláztuk meg.
