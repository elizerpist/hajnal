# HUMAN 148 utáni javításcsomag – terv és ellenőrzés

Forrás: `0544ee335404193122a0b3d53a5f694b94331160`,
`docs/implementation/HAJNAL_HUMAN148_FINOMITAS_IMPLEMENTACIOS_PROMPT.md`.
Megőrzött ág: `feat/hajnal-tulelocsomag-v2`, alap:
`61696584be970d25aba488f35114254d8417e617`; HUMAN148 app:
`c12e8eeb3e778f53965aaabb2b8465d69524f799`.
Kezdés: 2026-12-17 10:06:29 UTC; határ: 12:06:29 UTC.
APK, natív build és teljes CI nem indul a felhasználó kifejezett utasítása szerint.

## Elfogadott terv és architektúrakártya

A rögzített, végrehajtásra kért prompt az elfogadott viselkedési terv.
AGENTS és HUMAN148 átadás átnézve; a részletes alkalmazásspecifikáció teljesen
újraolvasva. Flutter-spec §§6–11,20–21 a tulajdonosi/editor/naptár alap.
Mind a hét `docs/references/source-of-truth/` PNG közvetlenül megnyitva:
`logo.png`, `onboarding.png`, `designnkovetelmenyek.png`,
`checkin_visszaeses_panik.png`, `haladas_naptar_stat.png`,
`eszkozok_12lepes_naplo.png`, `sponzor_profil_beallitasok.png`.
HTML: `html-prototypes/app-shell/index.html` naptár, history, practice és
survival komponensei. A legújabb prompt felülírja a korábbi fixture-tiltást.

| Állapot | Egyetlen tulajdonos/írási út | Újrahasználat |
|---|---|---|
| időszak/esemény | HistoryController → meglévő tulajdonosi repository | pontos időszak/esemény ID; közös műveletfeloldó menünek és olvasónak |
| hónaplista kijelölés | HistoryTimeline + HistoryTimelineRows | meglévő lusta positioned list és hónapindex |
| naptár böngészése | közös, tiszta hónapnavigáció + felületi helyi állapot | onboarding panel animáció/kinézet és egyetlen domináns tengelyes gesztus |
| V2 állomás/piszkozat | SurvivalController → meglévő CAS/session/panic tulajdonos | meglévő navigáció, editor és mentés/kihagyás döntés; ID-k maradnak |
| gyakorlat aktív állapot | PracticeController → PracticeRepository | meglévő Play/Pause és közös kontextusmenü |
| kompakt művelethézag | közös StyleDefinitions spacing | history és practice ugyanazt a szemantikus értéket olvassa |

UI renderel és szándékot gyűjt; nincs új UI-adatíró, séma, jogosultsági kivétel,
asset vagy új mérőharness. A naptár böngészése nem módosít kijelölt/mentett napot.
Minden DB-teszt csak NativeDatabase.memory vagy ideiglenes tesztkönyvtár.

## Elfogadási lista

| ID | Forrás | Kódhely | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|---|
| T1 | prompt T1 | history period menu/controller/fixture | valódi lezárt és 2025 minta pontos ID szerinti tartós név; felismerhető alap mintacím | vegyes eldobható DB, képernyőmenü, újranyitás | DONE |
| T2 | prompt T2 | event actions/menu/reader/history wiring | közös típusfeloldás, rename/delete/edit minden valódi eredeti eseményre; Kezdet csak olvasó | vegyes DB, timeline/calendar menü/reader, invariánsok | DONE |
| T3 | prompt T3/G1 | history header + shared spacing | kompakt közös hézag; sarokmenü és leaf külön megfelelő tapcél | widget/geometria, reprezentatív kép | DONE |
| T4 | prompt T4 | stats card | nyitás/zárás ugyanazzal a magasságanimációval; gyors vissza/reduce motion | widget köztes/final állapot | DONE |
| T5 | prompt T5 | history timeline/index | nincs viewportnyi üres vég; rugalmas végpont, rövid lista és utolsó hónapkijelölés stabil, lusta marad | rövid/hosszú widgetlista | DONE |
| T6 | prompt T6 | history page | csak Hónapmutató aktív listaként; layout UI nincs, más rendererkód marad | widget + kódreview | DONE |
| T7 | prompt T7 | timeline month heading/index | cím melletti nyíl közös kontextusmenüvel, tényleges évek és meglévő évugrás | widget picker/selection | DONE |
| T8 | prompt T8 | shared calendar/onboarding/history calendar | egy domináns tengely, egy váltás; közös navigáció és picker; pager/napmentés érintetlen | boundary/domain/widget mindkét felület | DONE |
| T9 | prompt T9 | reader + actual card anchor | tartalomhoz méret; valós max anchor, safe area/buttons; 0–3 hang tényleges, 4+ külön max3 soros lista | rövid/hosszú/4hang widget + kép | DONE |
| P1 | prompt P1 | V2 surface/controller/editor boundary | folytonos swipe, azonnali visszajelzés, egyszeri váltás; piszkozat/hang/IME/rail/értékelés megőrzés | meglévő widget/controller/voice kontroll | DONE |
| G1 | prompt G1/T3 | practice manager | Play/Pause a sarokmenü mellett középen, kompakt közös hézag, kisebb sor; választó/sorrend marad | aktív/inaktív widget + kép | DONE |
| ARC | AGENTS | existing boundary tests | közös mechanizmusok és állapottulajdon, irányok megtartva | teljes architecture suite + review | DONE |
| D1 | user | commit/push | egy összefüggő javítás, nincs APK/CI-dispatch | diff/status/remote ellenőrzés | DONE |

## Végrehajtás, tiszta fájlhatárokkal

A felhasználói AGENTS alapján négy, többnyire független tulajdonhatár:

1. History lap/műveletek/reader: T1,T2,T3,T4,T6,T9; history_page,
   period/event menu, reader/tile, controller/repository és saját tesztfájlok.
2. Naptár: T8; közös calendar mechanizmus/panel, onboarding_calendar,
   history_calendar és saját tesztek. Meglévő callback API megőrzése.
3. Hónaplista: T5,T7; history_timeline, history_month_index és saját tesztek.
4. Root: P1,G1, közös kompakt spacing, boundary-integráció, közös review,
   egy célzott teszt/elemzés/képi kör; szükség esetén egy kötegelt korrekció;
   egy commit és push. Az agentek nem commitolnak, buildet/SDK-t nem indítanak.

Közös API-fegyelem: meglévő history callback argumentumok megmaradnak;
az új műveletfeloldás a közös tile/reader belsejében él. A reader anchor
örökölt felületi scope-ból érkezik, így timeline/calendar konstruktor nem másolódik.
T3 és G1 közösen `style.spacing('compactActionGap')` értéket használ.
A boundary tesztek módosítása az implementáció előtt, az új viselkedési esetek
a meglévő segédekkel készülnek. Külön teljes CI és széles vizuális mátrix nincs.

## Eredmények

10:06–10:24 UTC: követelményleltár, közvetlen referenciaolvasás, egy munkafán
integrált implementáció és kódreview, a független munkák átfednek.

A történeti műveletek egy közös típusfeloldót használnak. A támogatott eredeti
tulajdonosi műveletek: reflexió/pánik/Gyakorlat átnevezés–törlés–szerkesztés;
gyűlésnél a pontos meglévő emlék szerkesztése és a részvétel visszavonása;
szponzornál a meglévő törlés. Generált Kezdet/lezárás csak olvasható. Nem adtunk
új jogot gyűlésütemezés vagy szponzortéma átnevezésére/szerkesztésére.
A mintafejezet sem kap kivételt: pontos esemény/period-pár ellenőrzése után
ugyanazon eredeti repository ír. A mintát, buildflaget és sémát megőriztük.

A naptárnavigáció és az onboardingból kiemelt animált választó közös tulajdonú.
A naptár pan slopja az irányos pageréhez igazodik; a gesztus nem foglalódik
eager módon, ezért a napgombok tapje megmarad. Szűk onboardingnál a meglévő
vízszintes overflow explicit scrollbarja elérhetővé teszi a jobb oldali napokat.

A V2 teljes görgető felülete lapozható, az inputrégiók saját gesztust tartanak.
A húzás rögtön mozdítja a felületet, a megőrzött aszinkron mentés alatt külön
visszajelzés és szinkron helyi egyszeri szándékzár él. Nincs optimista adatírás
vagy mentésátugrás. A felület 810 soros, egyetlen meglévő renderer és
szándékgyűjtő; tárolási/CAS/voice-folyamatot nem vett át a controllertől.
A kapcsolt közös WritingEditorPane továbbra is mindkét írási felület tulajdonosa.

10:25 UTC-től az egyetlen közös célzott ellenőrzés és statikus elemzés fut.
Az első elemzés 176 s alatt 1 fordítási hibát és 4 lintet jelzett: egy arrow
callback utáni cascade az Offsetre kötődött a naptár pan-regisztrációjában.
A tesztkör emellett hiányzó pontos importregisztrációt és egy hamis pozitív
forrásszöveg-ellenőrzést jelzett (`_store.` a `panic_store.dart` importban).
Ezek nem maradnak elfedve; a kör további eredményei után közös korrekció következik.
A státuszok csak tényleges ellenőrzés után lesznek DONE értékűek.

### Az ellenőrzés közben feltárt hibák és a kötegelt korrekció

- Első célzott próbálkozás: 191 sikeres / 20 sikertelen, 9:38 tesztidő.
  A 20-ból 17 ugyanannak a naptár-callback fordítási hibának a betöltési következménye;
  három boundary hiba: két pontos tulajdonosi importregisztráció és a fent leírt
  hamis pozitív forrásszöveg-ellenőrzés. Nem termékhibaként számoltunk 17 külön hibát.
- Fordítás javítása utáni közös kör: 231 sikeres, hét sikertelen ellenőrzés,
  12:38 tesztidő; a négy DB-képernyőeset nem fejeződött be. Nem tekintettük zöldnek.
  A már zöld vezérlő/tárolási/voice/IME kontrollokat nem futtattuk újra változatlanul.
- Valódi elrendezési hibák: a positioned-list egészre kerekített sorpozíciója tört
  viewportmagasságnál valódi végponton is >1 trailingEdge-et adott; ezért a kiválasztás
  januárról decemberre visszaállt. A végpontot most a meglévő ScrollPosition tényleges
  extentAfter/max/min határa adja, a lusta lista és a szűk nézet eredeti elvárása megmarad.
- A hosszú reader topja 390 volt a valós 151-es kártyahorgony helyett. A közös Quill
  renderer belső 280-as plafonja elrejtette a hosszú tartalom méretét. Ugyanazon
  HajnalEditor/HajnalEditorReader kapott alapból kikapcsolt fitContent opciót; csak a
  History read-only használói kapcsolják be, külső szöveggörgetéssel. Más editorok
  eredeti 120/280-as vagy expands méretezése változatlan. Az eredeti anchorállítás
  megmaradt, és a tényleges Quill konfigurációt is ellenőrzi a teszt.
- Reduced-motion mellett az AnimatedSize nulla időtartama saját layout közben
  értesített új layoutigényről. Ilyenkor közvetlen tartalom jelenik meg; normál módban
  megmarad a kétirányú animáció és a stabil horgony. A közös naptárválasztó ugyanilyen
  nulla-időtartamú ágát is javítottuk és célzott tesztet kapott.
- Tesztoldali hibák: a rövidlista SemanticsHandle-je a teszttörzs finally ágában
  záródik; a naptárteszt valódi IconButtont keres a RawTooltip helyett; a kis reader
  a tényleges látható eseménykártyára koppint, mert a cím középpontja y480.9-en a
  480-as viewporton kívül volt. Egyik elfogadási állítás sem lett kihagyva/lazítva.
- A DB-képernyőteszt az editor aszinkron munkáját FakeAsync-ban indította, majd
  runAsync-ban csak a már létrehozott Future-re várt. Az elakadt tesztfolyamatot
  leállítottuk; ez a körben konkrét SIGTERM/did-not-complete bejegyzésként látszik.
  A trigger-koppintás és az eredeti editor I/O kivárása most ugyanazon runAsync-ban
  indul; a várakozás 20 másodperc után hibával zár, nem marad korlátlan.
- A gyakorlatkezelő közvetlen theme-importját a zárt boundary helyesen visszautasította.
  A már létező PracticeVisual olvassa a közös compactActionGap tokent; nincs új
  engedélyező kivétel vagy második érték.

A korrekció után kizárólag az érintett/korábban hibás esetek, a közös editor
alapviselkedése és a teljes boundary-csomag ellenőrzése fut. Teljes CI, natív
mérési kör, új harness és APK-build nem indult. A végső statikus elemzés:
`No issues found! (ran in 138.0s)`.

11:01 UTC: a korrekció utáni célzott kör 153 ellenőrzése sikeres;
az egyetlen nyitott fájl a négy DB-képernyőeset, ennek elakadt folyamatát
külön leállítottuk. Nincs új termékhibát jelző elvárásbukás. A T1/T2 addig PARTIAL.
A teljes architektúracsomag 107 tesztje, T3–T9, G1 és a közös editor kontrolljai
átmentek. A P1 és tárolási/voice/IME kontrollok a korábbi közös körben zöldek;
produkciós kódjuk azóta nem változott.

A DB izolált diagnosztika 90 másodperc után a reflexió menüs szerkesztése UTÁNI
SQL-olvasásnál időtúllépést adott, tehát a kezdeti „csak tedd a koppintást runAsync-ba”
hipotézis nem volt elegendő. A menü onSelected callbackje az előző, olvasóból
indított Future után érkezhetett; a teszt így a korábbi Future-t várta, az új SQLite
munka pedig FakeAsync-ban indult. A teszt most minden trigger előtt nullázza az
edit-intentet, megvárja a tényleges callbacket, majd a pontos eredeti controller
műveletét runAsync-ban hozza létre. Ugyanazok az ID/persistencia/snapshot/napi-slot
állítások maradnak; egyik művelet sem helyettesíthető egy korábbi eredménnyel.
Kiegészítő tényleges forrásellenőrzés: a Drift 2.30 `StreamQueryStore.markAsClosed`
Timer.run-t ütemez, a close a pending timereket várja. Emiatt a history controller
dispose-ja is ugyanabba a valódi I/O-zónába került, mint a DB bezárása. A négyes
DB-kör 11:06 UTC-től csak ezt a még nyitott ellenőrzést futtatja.

A 919 soros közös HajnalEditor meglévő rich-text/input/toolbar/olvasó adapter,
most csak defaultot megőrző méretezési opciót kapott. Nincs új I/O, domainállapot
vagy második renderer benne. A 562 soros voice panel meglévő sorait és seek/play
útját használjuk, csak opcionális nézetkorlátot adtunk; a history lap 526 sora
renderelés és callback-wiring, a tárolást nem vette át.

A végső diff-áttekintés még egy megszakítási ágat talált a P1 új visszajelzésében:
ha a navigáció a húzás indulása és elengedése között válik foglalttá, a korai return
bent hagyhatta az eltolást. Ugyanabban a meglévő swipe-ágban a visszajelzés most
nullázódik; az egyetlen új swipe-teszt megkapta a blokkolt navigációval megszakított
húzást is. Az új ág miatt P1 a saját célzott utóellenőrzéséig ismét PARTIAL.

11:10 UTC: a négy DB-képernyőeset zöld, 2:02 tesztidő. Mind a valódi lezárt
101-es, mind az eredeti -20250101 ID-jú 2025-ös mintafejezet végigment idővonalon
és naptárban: átnevezés, valódi eredeti editor/controller út, új menüs szándék,
megerősített törlés; pontos ID/dátum/period/snapshot/published invariánsok,
másik időszak rekordjainak és a privát sessionnek érintetlensége. Mind a négy eset
fizikailag bezárta/újranyitotta a SQLite-fájlt, ellenőrizte a nevet, majd törölte
a saját ideiglenes könyvtárát. T1 és T2 DONE. Az izolált diagnosztikai checkpointok
csak a sikeres bizonyítéklogban maradnak; eltávolításuk nem módosít tesztállítást.

A kért egy célzott körhöz képest a fordítási előhiba és az elakadt DB-teszt miatt
több szűk újraindításra/diagnosztikára volt szükség. Ezek pontos eredményei az
`evidence/human148-after/README.md` táblázatában és a hozzá tartozó nyers logokban
látszanak. Nem volt ismételt teljes CI, vizuális pixelkör vagy új mérőharness.
A végső késői P1-változás után csak a módosított swipe-eset és saját boundary
ellenőrzése fut, nem a teljes tesztcsomag újra.

## Végleges átadás

11:13 UTC: a kiegészített P1 swipe-eset és a saját három boundary kontrollja zöld
(4/4, 19 s). A P1 késői korai-return javításának és tesztjének külön statikus
ellenőrzése is hibamentes. A teljes formázási kapu 728 fájlon nulla módosítást kért;
a két utólagos naptári capture-if lint blokkosítás után az érintett naptárteszt
külön elemzése is No issues found. A DB-teszt checkpoint-logolása eltávolítva,
a 90 s esetidőkorlát és 20 s valódi I/O-korlát megmarad. Nincs skip vagy lazított
pixel-/adatmegőrzési állítás. A nyers sikeres és sikertelen logok ugyanabban a
csomagban szerepelnek.

Mind a 11 alkalmazáskövetelmény DONE. Hét reprezentatív végállapot közvetlenül
megnyitva/átnézve; nincs 1 px-es összehasonlítás vagy teljes screenshot-mátrix.
A commit/push az eredeti feat/hajnal-tulelocsomag-v2 ágra történik, a napló ennek
az egy közös javításcommitnak a része. A teljes commit-SHA és a távoli egyezés
ellenőrzésének eredménye a végső átadási üzenetben szerepel (D1).

Nyitott alkalmazáskód-blokk nincs. Telefonos kézi elfogadás és teljes CI nem
futott ebben a feladatban; az előbbit nem állítjuk igazoltnak. A sémát, a HUMAN
buildflaget, a meglévő fixture-kódot és Android capture/appváltó-védelmet nem
módosítottuk. APK/release/CI-dispatch kifejezetten nem indult, verziókód nem nőtt.
