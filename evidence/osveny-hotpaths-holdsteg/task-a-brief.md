# Task A: camera card layout

## Binding approved requirements

## 2. A: kamera – vágd le az igazolt kártyaköltséget

`water_board_view.dart` card_layout → `station_card.dart` `StationCardLayoutCache.resolve` / `_placeStationCards`. A fallback képernyőrácson ismétli ugyanazokat a geometriai ütközésvizsgálatokat és már az elutasított jelöltekhez is legyártja a kártyalista objektumait. **Első javítás:** próbánként csak a hit téglalapokat vizsgáld, a teljes `StationCardPlacement` csak a nyertesnél készüljön. A road, HUD és lefoglalt kártya téglalapokra műveletenkénti, pontos térbeli indexet használj, ha a számláló a lineáris vizsgálat dominanciáját igazolja. Az index csak előszűrés; a meglévő `Rect.overlaps` dönt. Tartsd meg a candidate sorrendet, fallback és road-kerülési preferenciát, pixel pozíciót és érintési területet; ne tüntess el kártyát, ne csökkents minőséget, ne throttlinggal rejtsd el a késést. Ugyanazon kamera-útvonalon A/B: kártyák be/ki diagnosztikai kontroll, azonos pálya, Régi/Alkony, azonos mintaszám, cache-hit és fallback jelöltek darabszáma. Az új kártyaelemzés nem megoldása önmagában az app-frame-re várásnak. Ha a késés megmarad, egy szintetikus perfetto/Flutter frame trace a megengedett eszközön: előző UI/raster, következő scheduler callback és render status; frame-azonosító nélkül külön rétegben jelentsd. Ne adj hozzá új mérőmenüt.


## Global constraints

Base89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8. Alkony graphics, assets, save data, hit rectangles, candidate order and fallback/road preference unchanged. No general render refactor/new menus/background logging. Exact shared mechanism owners and boundary tests mandatory. Read evidence/osveny-hotpaths-holdsteg-acceptance.md.

## Ownership

Own station_card.dart, card_layout telemetry in water_board_view.dart, focused new card tests/measurement fixtures, and this task report. Parent owns terrain/geometry, diagnostics core, domain/repository/controller, workflow and shared journal. Do not edit those without coordinating. Search existing mechanisms before new index; existing forest_terrain _VisiblePieceCache is retained world-cell membership, compare actual invariants before reuse/extraction.

## Testing coordination

Termux Android: all Flutter/Dart must use Ubuntu proot /home/flutteruser/flutter/bin. No local APK builds. Do not run Flutter CLI/perf independently: tell parent the exact test command when baseline/red/green ready; parent serializes and runs it. First create baseline/counter and independent deterministic oracle fixtures, measure old code before optimization. No timing claims without raw n data. Parent commits A separately, do not commit/push yourself. Keep quantitative workload bounded and isolate it from other measurements. Report concerns early.
