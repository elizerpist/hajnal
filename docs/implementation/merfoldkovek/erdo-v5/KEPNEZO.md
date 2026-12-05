# A nyereménykép és a kártyakeret diagnózisa

Vizsgált forrás az elizerpist/hajnal `build/starter` ágának `cd86a609550ac5ceda84248b06824201413d8023` commitja. A két beküldött telefonkép dekódolt mérete egyaránt 920 × 2048 px. A mellékelt nagyítás az eredeti képernyőképek külső pixelsorait és a repóban lévő eredeti fotókat mutatja. [Peremek 8× nagyításban](kepnezo-peremek.png)

## A két világos sáv

A `RewardPage` kitölti a `Scaffold` törzsét. A `StackFit.expand` a widgetet méretezi akkorára, mint a kijelző. A belsejében a Flutter ténylegesen festett képtéglalapját külön a `BoxFit.contain` határozza meg. Ez szerepel a PNG- és az SVG-ágon is (`lib/features/milestones/presentation/reward_page.dart`, 71–89. sor). A `SafeArea` csak a vezérlőkön van. A szabadon maradó helyen a képernyő világos alapja látszik.

| Jutalom | Forrásméret | Illesztett rajz 920 × 2048 px-en | Oldalanként szabadon marad | Mit látunk a beküldött képen |
|---|---:|---:|---:|---|
| Rambópanda | 1440 × 3200 | 920 × 2044,44 | felül és alul 1,78 px | A felső és alsó szélső sor 100%-ában mindhárom csatorna legalább 235. Mindkét sor középső felének mediánja RGB(249,241,247). |
| Holdstég | 1080 × 2412 | 917,01 × 2048 | balra és jobbra 1,49 px | A külső oszlop balra kb. 99,9%, jobbra 92,6% világos pixel ugyanazzal a küszöbbel a WebP fotón. |
| Kilátó, régi | az onboarding SVG viewBoxa 853 × 1844 | 920 × 1988,84 | ezen a példaméreten kb. 29,6 px felül és alul | Ez számított példa. A kb. 10 px-es sávot a felhasználó külön megfigyelésként jelezte. A Kilátóról ebben a körben nem érkezett telefonkép. |

A két forrás-PNG RGB kép. Egyik külső élükön sincs összefüggő világos sáv. Mindkét sáv irányát és nagyságát megadja a képlet: `s=min(W/w,H/h)`, az oldalakra `(W−s·w)/2`, felül és alul `(H−s·h)/2` jut. A részleges fizikai pixelsor kevert színe a mintavételezésben látható.

**Javítási szerződés.** A teljes méretű kép a route teljes rajzterébe kerüljön. Középre igazított aránytartó kitöltés (`BoxFit.cover`, `s=max(W/w,H/h)`) mindkét támogatott médiaútvonalon. A kép a transzparens rendszerterületek mögé is fusson. A visszagomb megtartja a saját biztonságos beljebb helyezését, érintési felületét és kontrasztját. A többlet a fotó széleiről vágódik le. A különböző telefonarányokhoz így egyazon forrás használható. A kötelező portrépróbákon a panda, a Holdstég holdsarlója és a Fényszövő fonalíve maradjon felismerhető. Ha az app fekvő tájolást enged, a kép ott is érjen a szélekig, a kijelző tájolását a néző ne kényszerítse át.

A megnyitó kód külön adja át a Holdstégnek az „A nagy fogás” címet, a többinek a helyszín címkéjét (`water_page.dart`, 52–79). A néző sora címpillt rajzol minden nem-null címhez (`reward_page.dart`, 107–124). Minden forráshoz egységesen csak a visszagomb kerüljön a fotóra. Az archívum bélyegképe és az akadálymentes felolvasás továbbra is azonosítsa a helyszínt. A fájlnevek és az adatbázis `rewardKey` azonosítói technikai adatok. A `frameBuilder`, a látható route és a bemutatott állapot egyszeri írása épségben kerüljön át.

## Az állomáskártya és a keret közötti rés

A `station_card.dart` 124–155. során a 32 dp-es kártya felületére 1,5 dp-es szegély kerül, a fotó külön 2 dp belső margó után kezdődik. A két határ között az egyenes éleken 0,5 dp világos alapszín marad. A 7 dp külső és a külön felvett 4 dp belső sugár a sarkokban tovább módosítja a rést. A bélyegkép itt már `BoxFit.cover` módú.

Egy külső RRect legyen a teljes kép vágóvonala. A kép kerüljön egészen a külső határig, a szürkeszűrő csak képpixelt módosítson. A keret legfelül, befelé rajzolódjon ugyanabból az RRect-ből számítva (`outer.deflate(t/2)` a stroke középvonala). A külső árnyék külön réteg. A belső képre jutó padding nulla. A kártya látható és érintési téglalapjai külön fogalmak maradnak.

## Független visszamérés

A képernyőképek SHA-256 azonosítói az eredeti csatolmányokat azonosítják. A teljes telefonképek helyett csak a hibához tartozó csíkokat mellékeljük.

| Fájl | SHA-256 |
|---|---|
| `Screenshot_20261205-133839.png` | `b3ad8ad70d32380786bcaa0ecef894bb43c04e800bd15f5ad0595925db8a8364` |
| `Screenshot_20261205-133831.webp` | `8ba03799b55a39f2de751ebfb90e8bb2d561823f39bffb34baf5e4c8a0b6c500` |

A `verify_design.py` kiszámolja a szabad sávokat és ellenőrzi a forrásokat. A `--screens <mappa>` opcióval az eredeti telefonképeket is méri. A megvalósító ugyanazon méretű, eltérő képarányú és töredékes DPR-es Flutter-próbán rögzítsen előtte/utána nyers pixeleket. Használjon feltűnő őrszínt háttérként és egy teljesen fedő eltérő színű tesztfotót; a teljes nézet külső sorain/oszlopain nulla őrszín maradjon. A fotó ne torzuljon. Valós képnél az elvárt forráskivágással vesse össze a négy élt, az OS által ténylegesen fedett státuszikonok és gesztuspill kihagyhatók. A 32 dp-es kártyán külön mérje mind a négy él és a lekerekített sarkok belső sávját színes és szürke állapotban. A meglévő `v4_reward_frame_test.dart` életciklust vizsgál, a festett szélek ellenőrzését ezekkel a próbákkal kell kiegészíteni.
