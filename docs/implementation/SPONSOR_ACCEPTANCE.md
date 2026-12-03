# Szponzor – architektúra és elfogadás

Forrás: `HAJNAL_SZPONZOR_IMPLEMENTACIOS_PROMPT.md`, Flutter specifikáció 3., 6., 7., 8.2., 9., 10.; `html-prototypes/app-shell/index.html` sponsor, sponsor-details, sponsor-work, sponsor-takeaway-editor, sponsor-backups és sponsor-next; `html-prototypes/app-shell/assets/hero/sponsor_hero_soft.png`, `hero_s.png`, `sponsor_shared_work_card.png`; `docs/references/source-of-truth/sponzor_profil_beallitasok.png`, `designnkovetelmenyek.png` és a teljes hét referenciakép. Az írásos kérés szerinti hamburgeres navigáció és kétállású feladatállapot elsőbbséget élvez a régebbi képekkel szemben.

Architektúra: az onboarding, a pánik és a szponzornézet egy injektált SponsorStore írási gazdát használ. Az adatbázis az egyetlen tartós igazságforrás, a controller felügyeli az aszinkron szándékokat és az életciklust; a widget csak megjelenít és szándékot ad át. A téma jóváhagyása tranzakcióban rögzíti az aktív időszakot; a HistoryRepository az eredeti tételeket figyeli, a törlési koordinátor a szponzori írási útba irányít. A natív picker csak a kiválasztott nevet és telefonszámot adja át, késői választ nem ment lezárt sessionbe. Közös editor, artworkkatalógus, téma és az idővonal meglévő komponensei újrahasznosítandók.

| ID | Forrás | Kódterület | Elfogadási feltétel | Ellenőrzés | Állapot |
| --- | --- | --- | --- | --- | --- |
| SZ-01 | Prompt §1, HTML | onboarding, dashboard, sponsor | Modulkapu, meglévő kontakt, eredeti hero és közös munka kártya | widget, vizuális összevetés | DONE |
| SZ-02 | Prompt §1, §3 | sponsor, platform | Natív kiválasztás két platformon, kézi bevitel, hívás/SMS, megszakítás | port- és widgetteszt, Android, iOS ahol elérhető | DONE |
| SZ-03 | Prompt §1, HTML | sponsor store, aloldalak | Hetirend, tartalék kontaktok, időpontok tartósak, navigáció | repository- és widgetteszt | DONE |
| SZ-04 | Prompt §2 | sponsor store, UI, editor | Stabil tétel azonosító, jóváhagyás, szerkesztés, törlések | repository- és widgetteszt | DONE |
| SZ-05 | Prompt §3 | history, sponsor | Egy esemény, szűrő, darabszám, egyedi és időszaki törlés | integrációs teszt | DONE |
| SZ-06 | Prompt §3–4 | Drift, boundary, CI | v11 migráció, megőrzött adatok, egy írási út, aláírt frissíthető APK | migráció, boundary, teljes CI, nyilvános letöltés | PARTIAL – a helyi ellenőrzés sikeres, a push utáni GitHub-kiadás hátravan |

A négy 412×892-es helyi render és az idővonali állapot összevetése megtörtént; az alkalmazás központi betűtípusa és a kért hamburgeres navigáció eltérhet a HTML demótól. A natív iOS kód ebben a környezetben Xcode és iOS-készülék hiányában nem volt fordítható vagy készüléken ellenőrizhető; a névjegyport és a megszakítás widgetteszttel vizsgált. Az Android rendszeres kiválasztójának emulátoros megnyitása és megszakítása a kiadási futás része.

Helyi eredmény: 390 Flutter-teszt sikeres, `flutter analyze` hibamentes, a generált Drift-kód és a v12 sémakivonat egyezik. A HUMAN kiadás és a nyilvános APK ellenőrzése a commit és az egyszeri push után következik.
