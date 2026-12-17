# HUMAN148 utáni javítás – célzott bizonyíték

Kért forrás: `0544ee335404193122a0b3d53a5f694b94331160`, T1–T9/P1/G1.
A követelménylista, architektúrakártya, pontos módosítások és nyitott ellenőrzések:
[átadási napló](../../docs/implementation/HUMAN148_UTANI_JAVITAS_NAPLO.md).
Minden SDK-parancs Ubuntu/proot környezetben futott. Natív build, APK és teljes CI nem indult.

## Reprezentatív képek

A meglévő widgetes képrögzítő segédek és az alkalmazás betűi; szintetikus tesztadatok,
nem telefonos elfogadási felvételek. Nincs új screenshot-harness vagy pixelküszöb.

- [Kompakt gyakorlatsorok](practice/practice-manager.png): Play/Pause középen, menü jobb felül.
- [Kibontott statisztika](practice/history-expanded.png): közös kompakt hézag, sarokmenü, hónapcím.
- [Rövid olvasó](history/post148-reader-short.png): tartalomhoz méret, nincs üres kitöltés.
- [Hosszú olvasó](history/post148-reader-long.png): a tényleges kártyahorgonytól a gombokig.
- [Négy hang](history/post148-reader-four-audio.png): háromsoros külön görgethető lista, a negyedik hang elérhető.
- [Hónapválasztó](history/post148-calendar-months.png) és [évválasztó](history/post148-calendar-years.png): a közös onboarding-komponens.

## Ellenőrzési nyom

A sikertelen próbálkozások is megmaradnak; egyik sem számít zöld eredménynek.
A konzollogok sortvégi whitespace-e normalizált, az üzenetek és eredmények változatlanok.
Az egymást átfedő próbálkozások tesztszámai nem adhatók össze egyedi tesztszámként.

| Napló | Eredmény |
|---|---|
| `verification/01-initial.log` | 191 sikeres, 20 sikertelen; fordítási előhiba és három boundary hiba |
| `verification/02-compile-corrected.log` | 231 sikeres, hét sikertelen; négy DB-eset nem fejeződött be |
| `verification/03-focused-correction.log` | 153 sikeres, a négy DB-eset külön megszakítva; nincs más elvárásbukás |
| `verification/04-db-diagnostic.log` | 90 s timeout és következményes reentrancy; nem termékhibaként elkönyvelve |
| `verification/05-db-final.log` | négy valódi menüút zöld, SQLite bezárás/újranyitás és izoláció ellenőrizve |
| `verification/analyze-final.log` | teljes statikus elemzés: No issues found, 138 s |
| `verification/targeted-review.md` | célzott P1/G1/shared-input kódreview |
| `verification/06-swipe-final.log` | a megszakított húzással kiegészített P1 és három boundary kontroll: 4/4 zöld |
| `verification/swipe-final-analysis.log` | késői P1-változás és teszt: nincs statikus hiba |
| `verification/final-source-checks.log` | teljes formázás 728 fájlon tiszta, DB-teszt elemzése tiszta; két utólagos capture-if lint jelzett |
| `verification/calendar-final-analysis.log` | a két capture-if blokkosítása után a naptárteszt elemzése is tiszta |

A DB-teszt a menüből/olvasóból kapott új szerkesztési szándékot rögzíti, és a pontos
ID-vel a valódi ReflectionController/PanicController-t, eredeti repository-kat hívja.
Nem hoz létre mai bejegyzést, nem visz át rekordot, és nem ír felhasználói DB-t.
A negatív mintarekordokat ugyanaz a `HistoryScrollFixture.install` állítja elő,
amelyet a HUMAN build használ; a buildflag és az eredeti mintakód megmaradt.
