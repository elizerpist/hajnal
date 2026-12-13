# Reflexió V4 – szoftveres bizonyíték

Alap: HUMAN v142, `93da73ce11786512f6ccdfbddc6f9ab6ac11123e`.
Specifikáció: `docs/implementation/HAJNAL_NAPI_REFLEXIO_V4_JAVITAS_PROMPT.md`,
`0581747ef51758fadee01f05fdc36863064b9c0b`.

## A kötelező v142 reprodukció

Ubuntu/proot Flutter-widgetteszt, valódi, kizárólag szintetikus SQLite-tal:
`reflection_practice_app_v3_test.dart`, `dashboard: completed állapotban az
aktív gyakorlat jelenik meg`. A befejezett mai sor snapshotja null; a teszt
a valódi Gyakorlataim felületen aktivál kártyát, majd Dashboardról megnyitja
a reflexió harmadik lapját. A v142 eredménye:

```text
Expected: exactly one matching candidate
Actual: Found 0 widgets with text "Egy választott gyakorlat"
(considering only hit-testable widgets with a RenderBox)
reflection_practice_app_v3_test.dart:129
00:15 +0 -1: Some tests failed.
```

A mentett sor megőrzése és a mai élő kártya megjelenítése két külön szerződés.
A külön olvasási API tesztje már zöld: a befejezett/null-snapshotú mai sor
változatlan, az élő kártya ID-ja/címe/szövege elérhető. Tegnap és lezárt
időszak nem olvas PracticeStore-t; valódi üres állapot és lekérési hiba
elkülönül. Az alkalmazásos GREEN és az A/B tartós válasz a külön kért v22
sémaengedélyig nincs kész. A régi v21 fixture és schema gate változatlan.

## Fókusz és szerkesztő

`focus-1.png`, `focus-2.png`, `focus-3.png`: Android-stílusú Flutter-widget
szoftveres képkockái, 320×640 logikai pixel, 150% szöveg, betöltött Roboto és
MaterialIcons, mesterséges 260 px IME-inset. Nem Android-képernyőmentések és
nem fizikai billentyűzetfelvételek. Az alsó üres terület a szimulált billentyűzet
helye. A normál cím a fix és felcsúszó módban teljesen a saját viewportjában
marad. Egyetlen Quill-state, címcontroller, kijelölés, IME-kompozíció és
piszkozat marad meg a három mód, a gyors inset-váltások és visszazárás során;
a korábbi külső scrollpozíció visszaáll. Az átváltás nem teljesít/lapoz.

A képes körben mind a négy Android/iOS × normál/csökkentett mozgás eset
sikerült; a preferencia-újranyitás és a két olvasási próba együtt 7/7 zöld.
A választás az alkalmazás munkamenetében, ugyanahhoz a reflexió-ID-hoz marad
meg; nem állítunk alkalmazás-újraindításon át tartós preferenciát.

Az `editor/` kivágások és leírásuk az ikon saját sötét vonalának eltűnését
mutatják; a külön színes indikátor és a paletta/kijelölés megmarad.

## Hang és érintési határ

A `voice-card.png` és `voice-popup.png` a kompakt kártya és a meglévő menü
szoftveres ellenőrzése. A normál hangulatkártyával azonos, teljesen fedő
CardRole.small dekorációt widgetteszt is összehasonlítja; a nem kompakt
fogyasztó dekorációja megmarad.

A valódi ReflectionPage gesztustesztjében a track-koppintás és a hitboxon
kívülre húzás is csak seekel; a csíkon kívüli swipe lapoz, és nem seekel.
A teardown I/O a widgetes FakeAsync körön kívül fut. A külön, valódi órás
interrupt/close tesztek a forráslezárás önmagára várását ellenőrzik. Az utolsó
review-ban reprodukált, A-ról B-re átvitt régi pointer hibája session-kulcsú
subtree-vel javítva; a forrásváltás/seek/semantika/lezárás/reflexiós határ és
történeti hangfájltörlés célzott utóköre 15/15 zöld.

A forrástény, a fake porttal reprodukált A→B pozícióhiba és a natív
v142/V4 kontroll külön szerepel a [hangvizsgálatban](voice-investigation.md).
A telefonon észlelt visszaugrás oka nincs bizonyítva. Mikrofonhoz és személyes
mentéshez nem történt hozzáférés; fizikai Android/iPhone IME és telefonos
lejátszás nem lett tesztelve.

A javított [natív candidate kontroll](https://github.com/elizerpist/hajnal/actions/runs/49169869877)
zöld. A v142 és V4 emulátoros 16 mintája mindhárom rétegben egyezett,
visszaugrás nélkül; a V4 27 s-os szüneteltetett seekje nem indított hangot,
resume után 27573 ms. A `native/` fájlok a letöltött artifactokból ellenőrzöttek.
Az eredeti telefonos visszaugrás oka továbbra is nyitott. Az 5. ponthoz a külön kért v22-jóváhagyás megérkezett; a szűk additív migráció elkészült.

## Mai és történeti gyakorlatnézet

A `practice/practice-live-legacy.png` és `practice/practice-history.png` a
szintetikus nézetadattal megjelenített aktív B és külön ismeretlen-ID-jú régi A,
illetve a történeti A nézetét mutatja. Betöltött Roboto/MaterialIcons,
412×892, Flutter szoftveres képkocka; közvetlenül megnyitva ellenőrizve.
A korábbi válasz a görgethető tartalom része, a rögzített alsó CTA felett.
A dátum a fixture-é; ez nem fizikai telefonos felvétel vagy személyes mentés.
A valódi mai/completed/null-snapshot SQLite + Practice UI → Dashboard útvonalat
külön app-widgetteszt igazolja, nem a nézet-fake.
