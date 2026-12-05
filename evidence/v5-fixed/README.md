# V5 RewardPage és kártyakeret – javítás bizonyítéka

## Architecture card

Tulajdonosok: `RewardPageState` a dekódolásra és route-láthatóságra épülő egyszeri megjelenítési jelzésé; a tartós `shown` írás továbbra is a meglévő hívó/controller/repository tulajdona. A widget nem kap adatbázis- vagy platformadapter-függést. A `StationCardArt` kizárólag renderel, a placement/hit/semantics tulajdonost nem változtatja.

Újrafelhasználás: mindkét médiaútvonal `BoxFit.cover`-t és ugyanazt a `_ready`/`_schedulePresented` kaput használja. A kártya klipje és legfelső kerete ugyanazt a `WaterVisual.stationCardBorder` külső RRect-et használja; a stroke középvonala `outer.deflate(t/2)`. A szürkeszűrés csak a képre vonatkozik. A szín és a sugár meglévő szemantikus token, csak az 1,5 dp keretvastagság kap új közös tokent.

## Átvételi checklist

| ID | Forrás / kódterület | Feltétel | Bizonyítás | Állapot |
|---|---|---|---|---|
| PIX-P1 | KEPNEZO.md; RewardPage | PNG/SVG aránytartó cover, nincs háttér a négy külső élen | 4 fotó 920×2048; 4 eltérő arányú homogén teszt minden forráshoz; négy arányon PNG/SVG körteszt | DONE |
| PIX-SAFE | ERDO_V5_ATVETEL P1; RewardPage | Fotó a MediaQuery rendszer-padding alá is fest, a back gomb safe; cím csak semantics | Pixel render top 28/bottom 24dp paddingszal; contract widgetteszt, áttetsző route overlay style | DONE |
| PIX-P2 | ERDO_V5_ATVETEL P2; RewardPageState | Dekódolás előtt, takarásban, reverse/korai vissza és dekódhibánál nincs callback; felfedés/újranyitás után egyszer | 12 célzott PNG/SVG lifecycle teszt + V4 3 regresszió | DONE |
| PIX-P3 | KEPNEZO.md; StationCardArt | Nincs belső alapszíngyűrű; közös RRect, felső belső keret, külön árnyék | 32dp × DPR 1/2/2,625/3 × színes/szürke; négy egyenes és négy sarok normálisa mentén nyers fotópixel-assert | DONE |
| PIX-BOUND | Globális architektúrakapu | Nincs perzisztencia/platformírás vagy második keretmechanizmus | v5_reward_contract_test + meglévő milestones_boundary_test | DONE |
| PIX-DEVICE | ERDO_V5_ATVETEL P1/P3/N1 | Valós Android/iOS rendszerbar-kompozit, képernyőolvasó és céltelefonos motívum | Integrációs/humán APK átvétel a teljes V5 csomagban | NOT DONE |

A PNG-k valódi Flutter widget renderképek; a JSON nyers RGBA mintákat, fizikai méreteket, forráskivágást és illesztési téglalapot tartalmaz. A magenta háttér csak teszt-őrszín. A tesztfont miatt a Material back ikon a widget-PNG-n helyettesítő glyph; a tooltip, érintési terület és szemantika valódi IconButton maradt.

## Futtatás

```sh
proot-distro login ubuntu -- bash -lc 'cd /data/data/com.termux/files/home/ubuntu/flutteruser/flutterapps/hajnal/.worktrees/erdo-v5 && export PATH=/home/flutteruser/flutter/bin:$PATH LD_LIBRARY_PATH=/home/flutteruser/.cache/hajnal-test-libs && flutter test --no-pub test/milestones/v5_reward_pixels_test.dart test/milestones/v5_reward_lifecycle_test.dart test/milestones/v5_reward_contract_test.dart test/milestones/v4_reward_frame_test.dart test/architecture/milestones_boundary_test.dart --reporter expanded'
```

A régi hibát elváró reprodukció a `../v5-baseline/baseline_reproduction.dart.txt` történeti bizonyíték, nem állandó CI-teszt. A célzott `flutter analyze` a két production rendererre, a módosított tokentárra és a három új tesztre fut.
