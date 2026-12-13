# Napi reflexió – szoftveres ellenőrzés és appképek

A képek a tényleges Flutter `ReflectionPage` widgetből készültek, 412×892
logikai pixeles nézetben, betöltött Roboto és Material Icons betűkkel.
Szintetikus reflexió- és gyakorlatadatok, fake hangadapter; személyes mentés
nem szerepel a próbákban.

| Állapot | Appkép | Ellenőrzött lényeg |
|---|---|---|
| Hangulat | [mood.png](mood.png) | öt azonos sor, kijelölési pipa, külön alsó SVG |
| Szabad írás | [writing.png](writing.png) | keret nélküli editor, opcionális kérdés, fix Hangmemó és Aa |
| Írás IME mellett | [writing-keyboard.png](writing-keyboard.png) | dátum és mentés elérhető, a rail az IME-terület fölött |
| Gyakorlat | [practice.png](practice.png) | hangsúlyos gyakorlatnév, teljes válaszsorok, opcionális jegyzet, halk SVG |

A `writing-keyboard.png` **280 logikai pixeles szimulált IME inset** mellett
készült. A kép alsó üres területe ezt az insetet jelzi; nem rajzoltunk saját
billentyűzetet, és nem rögzítettünk valódi Android billentyűzetet. A mikrofon
engedélyezése, megtagadása és a hang-életciklus szoftveres fake adapterrel
ellenőrzött; ez nem fizikai telefonos mikrofonpróba.

A keskeny, nagybetűs viselkedést a normál widgettesztek képrögzítés nélkül is
ellenőrzik: 320×640, 150% szövegskála, 240 px IME, negyven soros szöveg,
kurzor a végén, kérdés megnyitása/cseréje/elrejtése, felvétel és engedélyhiba.
A korábbi 220×320-as, 300%-os regresszió is megmaradt.

## Reprodukálás

A Termux környezetben az alábbi Flutter/Dart parancsok Ubuntu prootban futnak,
`/home/flutteruser/flutter/bin/flutter` használatával. Nincs helyi APK-build.

```sh
flutter test test/reflection test/editor test/voice \
  test/theme/reflection_dawn_test.dart test/architecture \
  --no-pub --reporter expanded

HAJNAL_REFLECTION_CAPTURE=<abszolút-evidence-könyvtár> \
  flutter test test/reflection/reflection_widget_test.dart \
  --plain-name 'all three reflection states render their real widgets' \
  --no-pub --reporter expanded
```

A teljes célzott csomag is futtatható a képrögzítési környezeti változóval;
a meglévő dashboard-próba ilyenkor egy külön, változatlan belépési pontot mutató
képet is készít. A fenti négy kép a kért reflexiós átadás.

A szigorú függőségi és állapottulajdonosi határtesztek a normál
`test/architecture` csomag részei. Nincs adatbázisséma-, controller-,
repository-, térkép-, appzár- vagy onboarding-módosítás.

[Architektúra, követelmények és átvételi jegyzék](../../docs/implementation/NAPI_REFLEXIO_TERV_ES_ATVETEL.md)

## Eredmény

A végső célzott csomag **177/177 sikeres teszt**; ugyanebben a futásban készültek
a fenti képek. A hangengedély két esetében hosszú szöveg végén is látható marad
a kurzor. A dokumentum, kijelölés, fókusz és szerkesztő azonosságát külön
assertionök ellenőrzik. A meglévő mentési és életciklus-regressziók is megmaradtak.

A módosított produkciós források és az érintett tesztek statikus elemzése:
**0 hiba, 0 warning, 0 info** (`No issues found`, 12 célzott útvonal).
[Az ellenőrzés tényleges kimenete](targeted-checks.log).

Ellenőrzési környezet: Flutter 3.41.4 / Dart 3.11.1, Ubuntu proot.
APK-workflow nem indult; a felhasználó azt külön kéréshez kötötte.

Ellenőrzött, pusholt alkalmazáscommit:
[`8a38ef28e021d7725730e5d8068ddab5ec054768`](https://github.com/elizerpist/hajnal/commit/8a38ef28e021d7725730e5d8068ddab5ec054768).
