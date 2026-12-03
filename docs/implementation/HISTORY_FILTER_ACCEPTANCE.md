# Történetem · Eseményszűrés és nagy tesztidőszak

Forrás: felhasználói kérés, HAJNAL_FLUTTER_SPECIFIKACIO.md 6. és 9. fejezet, a HTML `.history-number-icon`, `renderHistoryMetricCards`, `renderHistoryTimelineEventMarkup` és közös típuskapcsoló. A vizuális referenciák a `docs/references/source-of-truth/` mappában, különösen a `haladas_naptar_stat.png` és a `designnkovetelmenyek.png`.

A HistoryController birtokolja a nézet szűrőjét és egyszer számolja az időrendbe rendezett pillanatképet adatfrissítésenként. A HistoryRepository egy reaktív SQLite-lekérdezésből olvas, adattáblák keresztszorzata nélkül. A marker és az összegző tile ugyanabból a megjelenítési definícióból kap ikont és színt. A tesztadatok írása a buildflaggel kapcsolt tesztadapterhez tartozik, és az éles repositoryk írási határai megmaradnak.

| ID | Kódtulajdonos | Feltétel | Ellenőrzés | Állapot |
| --- | --- | --- | --- | --- |
| H1 | HistoryVisual és idővonal | Eltérő kör és ikon mindkét eseménytípusnak, lezárt fejezetben is. A kibontott statisztika négyzetes ikon és tényleges darabszám. | Widgetteszt és renderelt Flutter-képek. | Ellenőrizve |
| H2 | HistoryController | A statisztika és az esemény ikonja ugyanazt a szűrőt kapcsolja, az ismételt koppintás feloldja. A tartalomkártya részleteket nyit. | Görgetési és szűrési widgetteszt. | Ellenőrizve |
| H3 | HistoryRepository / HistoryEventList | A lista csak a látható és a közvetlenül szomszédos sorokat építi fel. A két eseménytábla sorainak száma összeadódik. | Adatbázis- és 202 soros görgetési widgetteszt. | Ellenőrizve helyben |
| H4 | Tesztadat-adapter és AppServices | Egy megjelölt lezárt év, pontosan 100-100 bejegyzés, stabil szétszórás, ismételt indítás és reset. | Adatbázisteszt. A signed HUMAN build bekapcsolja a fixture-t. | Ellenőrizve helyben |

A HUMAN buildben a Történetem menüben a korábbi időszakokra lapozva jelenik meg a **LEZÁRT TESZTIDŐSZAK**. A **Számokban** kártya 100 pánikjegyzetet és 100 napi reflexiót mutat. Szűrés nélkül a lista 202 eseményt mutat a kezdő és lezáró markerrel együtt. Telefonos görgetési teljesítménymérés még szükséges.
