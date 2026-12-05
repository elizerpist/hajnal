# V5 festési baseline – változatlan Flutter widgetek

Forrás: `e6a5557`, `RewardPage` és `StationCardArt`; production kódmódosítás nélkül.
A PNG-k a valódi widgetek `RenderRepaintBoundary.toImage` kimenetei, nem újrarajzolt modellek.
A háttér tesztben magenta `#ff00ff`, a behelyettesített fedő PNG `#00cc44`.
A behelyettesítés kizárólag tesztbeli `DefaultAssetBundle`; a widgetkód és a renderfa változatlan.

| Követelmény | Forrás / terület | Bizonyítás | Állapot |
|---|---|---|---|
| BASE-P1 | KEPNEZO.md két külön jutalompereme; RewardPage | Valós panda/Holdstég és azonos méretű homogén PNG, 920×2048 px, DPR 2,625; nyers RGBA és PNG | DONE |
| BASE-P3 | ERDO_V5_ATVETEL.md P3; StationCardArt | 32 dp, DPR 1/2/2,625/3, színes és szürke; négy egyenes él és négy sarokátló RGBA | DONE |
| FIX-P1/P2/P3 | Teljes V5 javítás és életciklus/hozzáférhetőség | Ez a baseline nem javítás, nem teljes átvétel | NOT DONE |

## Bizonyított eredmények

- Panda: fizikai képtéglalap `[0, 1.7777778, 920, 2046.2222222]`; a felső és alsó 920 pixelből **920 magenta**. Valós és homogén képen azonos.
- Holdstég: fizikai képtéglalap `[1.4925373, 0, 918.5074627, 2048]`; a bal és jobb 2048 pixelből **2048 magenta**. Valós és homogén képen azonos.
- A kártya külső téglalapja `[16,16,48,48]` dp, a képtéglalap `[18,18,46,46]` dp. A belső eltérés 2 dp, miközben a keret 1,5 dp.
- 2× DPR-en a bal középső sor x=32..34 pixele a lila keret `[109,82,174,255]`, x=35 a **tiszta felületszín** `[254,249,250,255]`, x=36 a fotó `[0,204,68,255]`. Szürkén ugyanaz a felületpixel marad, a fotó `[151,151,151,255]`.
- A tiszta felületpixel mind a négy egyenes élen megjelenik 2×, 2,625× és 3× DPR-en, mindkét színállapotban; erre futó assert van. 1× DPR-en a félpixelnyi rés kevert pixel: `[181,165,212,255]` a lila keret és a felület között.
- A négy sarokátló és mindkét teljes középvonal nyers mintái a `measurements.json` fájlban; a PNG-k tartalmazzák a teljes sarkokat is.

## Futtatás

A történeti reprodukció forrása `baseline_reproduction.dart.txt`; csak az `e6a5557` production widgetforrásokkal futtatható. A `.txt` kiterjesztés jelzi, hogy ez a régi hibát elváró bizonyíték nem a jelenlegi CI-teszt. A végleges regresszió `test/milestones/v5_reward_pixels_test.dart`.

A teszt a hibás baseline jelenlétét állítja, ezért a javítás után tudatosan át kell alakítani regressziós elvárásra. A bizonyítás szoftveres Flutter widget render, nem Android rendszer-kompozitor képernyőkép. P2 életciklus, SVG-ág, más portré/fekvő arányok, OS-rendszerterületek és céltelefonos motívumellenőrzés ebben az első diagnosztikai körben nem történt.
