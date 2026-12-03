# Idővonalszűrés – architektúra és elfogadás

Forrás: `HAJNAL_IDOVONAL_SZURES_IMPLEMENTACIOS_PROMPT.md`, `HAJNAL_FLUTTER_SPECIFIKACIO.md` 6. és 9. fejezet; `HISTORY_ACCEPTANCE.md`; `html-prototypes/app-shell/index.html` (`history-number-icon`, `history-event-node`, `renderHistoryMetricCards`, `renderHistoryTimelineEventMarkup`, `toggleHistoryEventFilter`); `docs/references/source-of-truth/haladas_naptar_stat.png` és `designnkovetelmenyek.png`.

Architektúra: az eredeti tartalomtáblák az adatok forrásai és tulajdonosai; a Drift HistoryRepository egyetlen reaktív pillanatképet olvas. A HistoryController kezeli a rendezést és az egyetlen szűrőt; a képernyő a nézetet jeleníti meg és szándékokat továbbít. A kör és négyzet közös esemény-megjelenítési definíciót és HistoryVisual tokeneket használ. A tesztadatadapter tranzakcióban ír az eredeti táblákba; külön buildflag kapcsolja a létrehozást és a megjelenítést. Az időszak, jegyzet és reflexió normál írási útja változatlan.

| ID | Forrás | Kódterület | Elfogadási feltétel | Ellenőrzés | Állapot |
| --- | --- | --- | --- | --- | --- |
| H1 | Prompt és HTML | HistoryVisual, history presentation | Levendula hold és rózsaszín szív lezárva is; négyzetes statisztika tényleges típusonkénti számokkal | Widgetteszt és renderelt kép összevetése HTML-lel | DONE |
| H2 | Prompt és HTML | HistoryController, timeline, calendar | Közös hozzáférhető típuskapcsoló, feloldás, naptár, időszakváltás és részletmegnyitás | Controller- és widgetteszt | DONE |
| H3 | Prompt | HistoryRepository, controller, lista | Reaktív konzisztens, szorzásmentes olvasás, stabil sorrend, 202 sorból csak láthatók épülnek, naptár hatékony | Repository és 202 soros görgetési widgetteszt; profile Android ha elérhető | DONE |
| H4 | Prompt | Tesztadapter, AppServices, HUMAN workflow | 2025-ös megjelölt lezárt időszak 100+100 egyedi dátummal, tranzakció, idempotencia, reset, meglévő adatok megőrzése és alapból kikapcsolt flag | Adatbázis- és resetteszt, kiadási integráció | DONE |
| H5 | structuring-apps | history rétegek, architecture suite | Egy szűrőtulajdonos, közös megjelenítés, UI nem végez I/O-t | Független boundary teszt és elemzés | DONE |
| H6 | Prompt, AGENTS | Teljes projekt és release | Helyi CI, egy implementációs push, aláírt frissíthető és letöltött HUMAN APK, vizuális review | Teljes helyi CI, GitHub-futás, ellenőrzőösszeg és link | PARTIAL |

A felület, a szűrő és a repository közös modellje szorosan kapcsolódik, ezért egy munkakörben készül; a meglévő helyi munkát külön worktree védi. A gyári képek és az aktív időszak nem módosulnak. A referenciák a megjelenést, a frissebb írásos specifikáció az információs és viselkedési szabályokat határozza meg.

Helyi bizonyíték: 321 Flutter-teszt, teljes boundary suite, formázás, analyze és a változatlan generált Drift-séma sikeres. A 412 × 892 Flutter-képet a futtatott HTML-prototípussal összevetettük; a statisztika négyzetes ikonja és a két típus külön színe látható. A 202 soros widgetpróba ellenőrzi a részleges építést és a szűrőket. Az ADB nem lát eszközt, így helyi fizikai Android profile-görgetés nem történt; a signed profile frissítését és 100+100 rekordját a GitHub Android-emulátoros feladata ellenőrzi. Az APK és az online CI állapota a push után igazolható.
