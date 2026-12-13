# Hajnal · Napi reflexió V4 — öt észrevétel

Bázis: az aláírt V3 tesztkiadás forrása `93da73ce11786512f6ccdfbddc6f9ab6ac11123e` (HUMAN v142). A reflexió-cím v21 migrációja már elkészült. Külön feature ágon dolgozz; ne nyisd újra az Ösvényt, appzárat, appváltó-védelmet vagy a most nem kért hordozható archívumot. Hajnalra vonatkozó Android Auto Backup tiltása marad. Ez a feladat az öt új észrevétel; az approved V3 fókuszrajz az első variáns referenciája.

## 1. Hangmemókártya felülete

Pontosan a hangulatkártya normál (nem kijelölt) felületszínét és témaszerepét használd, fedően. Ne legyen áttetsző, ne kapjon gradientet. A díszes hullám, lejátszás, név, idő és a jóváhagyott hárompontos menü marad. Ne változtasd meg véletlenül a más funkciókban is használt hangmemópanel megjelenését.

## 2. Lejátszási csík: mérhető hiba + tap és drag seek

A v142 `VoiceCoordinator` címkézetlen position streamet egy közös notifierre ír; a `VoiceMemosPanel` ezt osztja a memó mentett időtartamával. A `VoicePlatform` ugyanazt a playert használja fájlbetöltésre/lejátszásra és felvétel utáni hossz-ellenőrzésre, de jelenleg nincs seek a portban. **Ez forrástény, nem igazolt oka a telefonon látott ismétlődő visszaugrásnak.** Egy nem privát, ismert hosszú hangon rögzítsd, hogy egyetlen lejátszás során az AudioPlayer pozíciója megy-e vissza, a coordinator ugyanazt mutatja-e, vagy csak a renderelt érték ugrik. Elég egy rövid, tisztított trace: memó/session azonosító helyettesítő, state, időtartam, position, explicit seek és forrásbetöltések. Ne naplózz hangot, elérési útvonalat vagy felhasználói szöveget.

Az aktív hanghoz kötött pozíció legyen a valódi player pozíciója, a hozzá tartozó betöltött időtartammal; késő régi forrás/frame/failure/completion ne módosítsa az új kártyát. Ne fedj el egy valódi hibát egy szintetikus folyamatos számlálóval. Stabil kártya-/track-/notifier-kulcs, a progressz változása csak a tracket építse újra. Visszaugrás csak szándékos seekkor vagy igazolt reset/forrásváltás esetén. Pause/resume ne nullázza a helyet. Adj seek műveletet a meglévő voice porthoz/coordinatorhoz; az aktív kártya vízszintes csíkján koppintás és húzás időarányosan válasszon pozíciót a track saját szélességéhez mérve. Húzáskor vizuális előnézet, a végén az utolsó cél biztosan jusson el a playerhez; ha közben is seekelsz, vond össze a kéréseket. A seek ne indítson el magától szüneteltetett hangot. Legyen screenreader-állítható és nulla/ismeretlen hossznál biztonságos.

**Érintési határ:** a seek területén kezdődő vízszintes gesztus végig a seeké, akkor is, ha az ujj kifut; a parent wizard recognizer ott ne indulhasson el (a v142 saját recognizere már kezel érintési kivételeket, azt bővítsd, ne utólagos swipe-visszavonással oldd meg). Csíkon kívül marad a lapozás, a függőleges görgetéshez, Quill-kijelöléshez, railhez és rendszer-visszagesztushoz ne nyúlj. A dekoratív hullámos vonal ne adjon második, félreérthető seek felületet. Teszteld: seek track tap/drag nem lapoz, lapon kívüli swipe nem seekel; gyors A→B váltás, késő esemény, pause/seek/resume, végére seek, lejátszás közbeni hiba/lock/eltávolítás és meglévő felvételi őrök. API: https://pub.dev/documentation/just_audio/latest/just_audio/AudioPlayer-class.html .

## 3. Három körbeváltó jegyzet-fókuszvariáns

Az „A mai nap” mellé kerüljön egy elérhető, visszajelzést adó 1→2→3→1 vezérlő. A jelenlegi V3 megoldás marad alapnak, ne legyen új route és ne legyen három külön editor. A kiválasztást ugyanahhoz az íráshoz meg kell őrizni; a meglévő UI-preferencia útját használd, ha van. Minden variánsban ugyanaz a fókuszlogika, az IME-t követő rail és a háttér animációja, valamint a CTA-k, mikrofon és hangmemók helyfelszabadítása. Aktív felvétel biztonsági vezérlője ne vesszen el.

1. **Átalakuló:** a jóváhagyott kompakt cím + „Kész” fejléc, a v142 viselkedése.
2. **Fix fejléc:** billentyűzet mellett is ugyanaz a normál fejléc, dátum és jelzőcsíkok, nincs morph. A többi fókuszelem ugyanúgy viselkedik.
3. **Felcsúszó:** az IME feljövetelekor az eredeti „Napi reflexió” fejléc és a csíkok egyben kifutnak felül. A háttér, a jegyzet címe és a tartalom az IME-vel összhangban felfelé csúszva elfoglalja a helyét; sem az eredeti, sem a jegyzetfejléc nem morphol. Záráskor a mozgás megfordul. A vezérlő a normál fejléc visszatérésekor ismét elérhető; gépelést a rendszer vagy az egyértelmű bezárási művelet zárja, mentés/lapozás nélkül.

Használd a meglévő IME-inset forrást és v142 layout tulajdonost; ne add össze kétszer az insetet és ne remountold a fókuszált címet/Quill-t. A nyitás alatt sem veszhet el kijelölés, IME-kompozíció, piszkozat vagy scrollpozíció. Teszt: mindhárom mód, körbeválasztás, gyors le–fel, csökkentett mozgás, keskeny Android és iOS, eltérő billentyűzet. A tényleges animációt telefonos bizonyíték nélkül ne jelöld fizikailag elfogadottnak.

## 4. Színindikátor csak egyszer

A közös editor külön színcsíkot rajzol egy ikon alá, amelynek a glyphje már tartalmazhatja a sötét csíkot. Használj az adott gombhoz beépített csík nélküli glyphöt vagy egy közös rajzolt ikonkomponenst. Betűszín és kiemelés alatt külön-külön **egyetlen** csík legyen, az aktív színnel (alapértelmezett/vegyes állapotban a jelenlegi megfelelő visszajelzéssel). Ne módosítsd a palettát vagy kijelölésmegőrzést. Vizsgáld vizuálisan is, hogy az ikon saját sötét vonala eltűnt, ne csak a hozzáadott widget darabszámát ellenőrizd.

## 5. Aktív gyakorlat ma és változatlan történelem

**Bizonyított forrásprobléma:** `ReflectionPage._practice` null snapshotból következtet „Nincs aktív gyakorlatod” állapotra. A `ReflectionRepository.open` és a lapozáskor használt refresh mai, egyes befejezetlen/válaszolatlan sorokra korlátozott; a `completed` és a korábbi válasz így megakadályozhatja a ma is aktív gyakorlat kirajzolását. Az eddigi teszt külön elvárja, hogy egy ma már befejezett, snapshot nélküli bejegyzés később sem kap snapshotot. A történeti sor megőrzése jó, **a képernyő ebből levont következtetése nem**. Ez a logikai hiba v142-ben reprodukálható, nem állítás adatbázis-korrupcióról vagy a telefon telepített SHA-járól.

Válaszd szét a két állapotot:
- **Mai nézet:** az aktuális, nyitott időszak mai reflexiójában mindig a PracticeStore aktuálisan aktív kártyáját kérdezd le és mutasd a címével, szövegével és válaszlehetőségeivel. Ez igaz akkor is, ha a napi reflexió már befejezett, ha az aktív kártyát később állították be, és ha aznap gyakorlatot váltottak. Előző mentett válasz és az ahhoz tartozó korábbi gyakorlat címe külön megmarad és látszik; az új kártya nem örökli az előző válaszát. Ugyanahhoz a már megválaszolt kártyához visszatérve a saját válasza jelenjen meg. Mai bejegyzés megnyitása előzményből is egyezzen a Dashboardról megnyitott maival, amennyiben a dátum és aktív időszak egyezik. Sikertelen betöltés külön hiba/újrapróbálás, ne „nincs aktív gyakorlat”.
- **Régebbi nap vagy lezárt időszak:** ne kösd az élő PracticeStore-hoz és ne írj át korábbi snapshotot; „Ezt gyakoroltam” alatt az aznapi elmentett gyakorlat(ok) és saját válasz(ok) jelenjenek meg, vagy őszinte történeti üres állapot. Ne jeleníts meg oda új aktív kártyát.

A mai élő olvasás nem írhat adatot. A kártyához tartozást stabil ID-val kezeld, ne a szöveg/cím egyezésével. A V3 snapshot csak címet/szöveget tart, a reflexió sora egyetlen observation/note/snapshot mezőpárt: a külön megőrzött A és B válasz normális tartós tárolást igényel. Első javaslat: dedikált, reflexióhoz tartozó additív gyakorlatválasz-tábla, kártyaazonosító és mentett cím/szöveg, válasz és formázott megjegyzés; a gyakorlatkártya törlése ne tüntesse el a múltat. V21 régi rekordokat maradéktalanul őrizd meg. Ha régi snapshotból az eredeti kártya azonosítója nem bizonyítható, történeti legacyként jelenítsd meg; ne találd ki az ID-t a név alapján. Ne szerepeljen kétszer ugyanaz a legacy válasz. A táblához/migrációhoz kérj külön jóváhagyást a release előtt, a többi négy ponttal és a mai olvasás tesztjeivel addig is haladj. A v21 fixture-t őrizd, csak az engedélyezett sémához állítsd a gate-et.

A mentés a válasz kijelölésekor látott kártyához kötődjön; gyors kártyaváltás nem párosíthat át választ. A már befejezett nap ne generáljon új reflexiót, ismételt timeline-eseményt vagy többletjutalmat puszta lapozásból, kártyaváltásból vagy újranyitásból. Az explicit mentés meglévő jutalomszabálya ne bővüljön. Sem a személyes mentést ne használd, sem resetet ne kérj.

**Kötelező teszt:** v142-n piros, javítással zöld, valódi SQLite + Practice UI → Dashboard → 3. oldal: mai befejezett, null snapshotos bejegyzés + aktív kártya. Továbbá válaszolt A → B aktiválása → B kérdés és A külön korábbi válasza → B mentés → újranyitás → mindkét válasz → vissza A-ra; tegnap változatlan. Teszteld a korábbi null snapshotos draft, a lezárt időszak, valóban nincs aktív kártya, és a hibás lekérés esetét. A backup/előzmény/séma megőrzése teszteszközzel, nem a felhasználó adataival.

## Átadás

A forrástényeket, reprodukált és nyitott hipotéziseket, a célzott teszteket és a telefonos ellenőrzés határát írd a journalba. Mind az öt pont után, jóváhagyott szükséges séma és zöld gate esetén adj egy aláírt, rátelepíthető HUMAN APK-t build SHA-val, APK SHA-256-tal, elérhető letöltéssel és journal linkkel. Ha blocker van, a pontos hiba és Actions-link elég; nincs sorozatos újrafuttatás vagy félkész APK engedély nélkül.
