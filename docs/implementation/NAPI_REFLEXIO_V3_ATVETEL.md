# Napi reflexió V3 – megvalósítási és átvételi terv

Forrás: `docs/implementation/HAJNAL_NAPI_REFLEXIO_V3_FINOMHANGOLAS_PROMPT.md`, 58537c5f32e0607971823c758e88ecbd92aed2ac. Alap: v141 699a88126d48b0a52a2efaea4e19285d742a4a72, journal 8e5a136269b2e9393e2933f8a211fcfa44210953. Referencia: `docs/prototypes/napi-reflexio/v2/Hajnal-Reflexio-04-hangmemo-menu.png` és a fókuszrajz; nem pixelpontos összevetés. Személyes mentést nem használunk.

## Architektúrakártya

A reflexió és egyetlen írási útja: ReflectionController → ReflectionStore → ReflectionRepository → Drift. A gyakorlatállapot forrása a meglévő PracticeStore; snapshot tulajdonosa a reflexió és történeti, válaszolt snapshot nem írható felül. A UI felületet és intentet kezel; gesztus és fókusz múlandó UI-állapot, mentés/tartalom controlleré. A formázás és IME rail tulajdonosa a meglévő közös HajnalEditorHost és Quill; hangmemóé VoiceCoordinator/VoiceStore és VoiceMemosPanel. Az appvédelem meglévő lock/obscured tulajdonosát ki kell egészíteni a natív lifecycle határán, új hitelesítési út nélkül. Szín- és stílusdöntés meglévő témából származzon. A reflexióképernyő 800 sor feletti: a fájl kizárólag a három oldal megjelenítését, a képernyő életciklusát és átmeneti fókusz-/gesztusállapotát birtokolja; perzisztenciát és gyakorlatválasztást nem végez. További bővítéskor az oldalcsúsztatás és az íróoldal külön UI-egységbe bontható, az editor és a controller állapotának megtartásával. A szintén 800 sor feletti közös editor a Quill-vezérlő, az IME-host és a formázórail egyetlen prezentációs tulajdonosa; perzisztenciát nem végez, ismételt használói ugyanide kötnek. A későbbi bontás az IME-host és a rail önállósítása, a közös vezérlő megtartásával.

## Munkaterv és fájltulajdon

- A címre a tulajdonos jóváhagyta az additív v20→v21 migrációt. Egymástól elkülönített feladatok: S) Drift-schema, migráció, régi szintetikus fixture és schema-gate; H) Történetem címmezője és fallbackje, célzott teszt; I) reflexiós adatút, közös címbeviteli UI és export/import roundtrip, majd integráció. A közös szerződés nullable `title`; a cím nem befolyásolja a jutalmat. S és H külön fájlokat birtokol, I integrál és ellenőriz.
- A: valós Practice képernyő aktiválás → Reflexió megnyitás / ID / már nyitott wizard hiba reprodukálása és javítása, `lib/features/reflection/{application,data}` és célzott practice-integrációs tesztek. A képernyőre ne írjon. A történeti / válaszolt snapshot változatlanságát és hibakezelést tesztelje.
- P: egész appos Android/iOS natív snapshot-védelem és meglévő lifecycle/lock integráció. Tulajdon: `android/app/src/main/kotlin`, `ios/Runner`, `lib/app` csak szükség szerint, kapcsolódó tesztek; dokumentálja a platformkorlátokat. A backup beállításokat ne módosítsa. Valódi telefon hiányát ne nevezze teszteredménynek.
- E: közös editor színindikátorok és hangmemómenü/kártya. Tulajdon: `lib/core/editor`, `lib/core/voice/presentation`, meglévő közös témaszínek és célzott tesztjeik; ne módosítsa a reflexió képernyőt.
- I: gyökér integrálja és review-zza a részeket; saját felelősség a reflexió képernyő swipe/slide, IME fókusznézet és artwork, jóváhagyás esetén külön title perzisztencia és migráció integráció; egyetlen SDK-sáv Ubuntu/proot alatt, tesztelő koordináció, CI, journal és HUMAN.
- Folyamat: követelményenként teszt előbb, a practice esetén a valódi hibás útvonal reprodukciója a fix előtt. Érintett boundary-contract teszt és közös teljes CI, statikus elemzés és schema-gate. A design PNG-k irányadók; representative képkockák a slide/IME útvonalra, nem pixelhangolás. Android/iPhone tényleges lifecycle, IME és appváltó kizárólag valódi platformbizonyítékkal állítható.

## Checklist

| ID | Forrás / kódterület | Feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| V3-01 | prompt 1 / Practice–Reflection út | aktív gyakorlat valós nyitásnál, ID-nál, késői aktiváláskor; történet/hiba megőrzés | reprodukáló valódi SQLite + widget integráció | DONE |
| V3-02 | prompt 2 / ReflectionPage | irányhelyes, megszakítható egyoldalas swipe/CTA slide; őrök, editor, kisegítő mozgás | widget/gesztus + egymást követő frame-ek | DONE |
| V3-03 | prompt 3 / editor host, ReflectionPage | valódi fókusznézet; egy inset tulajdonos, rail, biztonságos rögzítés, állapot | widget/inset és Android/iPhone IME; frame-ek | PARTIAL |
| V3-04 | prompt 4 / közös artwork | íróoldal és fókusz közös témázott háttér a CTA mögött | widget és reprezentatív kép | DONE |
| V3-05 | prompt 5 / v20 schema, history és backup | saját tartós cím, régi fallback, export/import, v20 fixture; jóváhagyott v21 | szintetikus nem üres v20 migráció, SQLite-snapshot, schema gate; alkalmazásos export/import hiányzik | PARTIAL |
| V3-06 | prompt 6 / közös editor rail | külön élő színindikátorok, kijelölés/vegyes/default, hozzáférhetőség | editor widgettesztek | DONE |
| V3-07 | prompt 7 / native lifecycle + app lock | OS snapshot előtt privacy overlay, lock és Android/iOS fallback megőrzése | platformteszt + fizikai Recents/appváltó | PARTIAL |
| V3-08 | prompt 8 / közös voice panel | lekerekített igazított menü, témázható gradient, biztonságos műveletek, szűk/nagy betű | widget + referencia-összevetés | DONE |
| V3-09 | user / Android manifest | Google backup és device transfer tiltva, kézi mentés/zár megmarad | konfigurációs és regressziós teszt | DONE |
| V3-10 | user / kiadás | valamennyi kész követelmény + zöld teljes gate, pusholt journal, pontos SHA signed HUMAN APK és hash | Actions + letöltött bájtok | BLOCKED |
| V3-11 | AGENTS / határok | állapot- és függőségtulajdon, közös eszközök újrahasználata | teljes helyi boundary suite 76/76; végső CI még hátra | PARTIAL |

A V3-05-höz szükséges szűk nullable `daily_reflections.title` + 20→21 migrációt a felhasználó jóváhagyta. A v141 alkalmazásforrásban nincs megvalósított teljes adat- és hangfájlokat kezelő kézi export/import; az adatbázis-fájlmásolás nem helyettesíti annak alkalmazásos próbáját. A hiány átvételi kezeléséről külön döntést kértünk. Android és iOS fizikai tesztkörnyezet rendelkezésre állását külön igazolni kell.

A DONE kizárólag a felsorolt szoftveres / forrásszintű vizsgálatokra vonatkozik. A V3-03 az Android és iPhone fizikai IME-vizsgálata, valamint a jóváhagyásra váró cím bekötése miatt részleges; V3-07 a fizikai appváltó és biometria hiányában részleges. A V3-10 nem teljes, amíg a címroundtrip és a teljes végső HUMAN kapu nem zöld.
