# Közös editor – egyetlen színindikátor

Szoftveres Flutter-widget render, betöltött `MaterialIcons` fonttal; nem fizikai
telefonos eredmény. A gombok változatlan témával, kijelöléssel és aktív lila
betűszínnel (`#6549C3`), illetve sárga kiemeléssel (`#FFE082`) láthatók. A kivágások
az eredeti pixelsorokat 6×, interpoláció nélkül nagyítják.

- `before-text.png`, `before-highlight.png`: v142 glyph, a saját sötét aláhúzással
  és az alatta külön kirajzolt aktív színcsíkkal.
- `after-text.png`, `after-highlight.png`: a közös rail csík nélküli
  `text_fields` / `highlight` glyphje; alattuk az egyetlen, változatlan aktív
  színindikátor.

Reprodukció Ubuntu/proot alatt:

```sh
HAJNAL_V4_EDITOR_CAPTURE=after flutter test test/editor/editor_color_glyph_test.dart --no-pub --reporter expanded
```

A teszt képrögzítés nélkül is fut a normál CI-körben. A régi kóddal a várt
`text_fields` (`U+E649`) helyett `format_color_text` (`U+E2B3`) miatt piros volt.
A paletta, a színek feloldása, a vegyes/alapértelmezett jelzés és a kijelölés
kezelése nem változott; ezeket a meglévő `reflection_rail_test.dart` ellenőrzi.
Az új glyph-teszt, a rail-tesztek és az `editor_widget_test.dart` együtt 21/21
zöld. A négy kivágás közvetlen vizuális ellenőrzésén az utóképeken eltűnt az
ikonok saját sötét aláhúzása; külön csak az aktív lila/sárga indikátor maradt.

Kompakt architektúrakapu: a meglévő `_EditorRail` az egyetlen tulajdonos; a
meglévő `IconData` paramétert használjuk, új állapot vagy rajzolási mechanizmus
nélkül. A közös editor összes fogyasztója ugyanazt a két glyphöt kapja.
