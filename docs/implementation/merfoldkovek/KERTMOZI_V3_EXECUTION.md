# Kertmozi V3 megvalósítási és architektúrakártya

Az átvételi mátrix és az azonosítók: `KERTMOZI_V3_ACCEPTANCE.md` (K3-01–K3-09). Elsődleges forrás a `HAJNAL_KERTMOZI_V3_IMPLEMENTACIOS_PROMPT.md`, a `kertmozi-v3/palya-geometria.json`, a teljes `kertmozi-v3/*.webp` képsor, a `verification/kertmozi-utan.png`, `kertmozi/04-jutalomkep.webp`, a Flutter-specifikáció 2., 4–5., 7., 14. fejezete és az AGENTS.md hét `docs/references/source-of-truth/*.png` képe. A játék új, kifejezetten kért kézi képnyitása felülírja a V2 automatikus átadását.

Egyetlen tartós állapot- és írási tulajdonos a WaterBoardRepository; a WaterBoardStore és WaterController közvetíti a szándékokat és az átmeneti választást. A PathRules birtokolja az út/sziget gráfot, ugyanazt használja a lerakás, kompatibilitás és kiosztás. A kamera és vászon geometriája egyetlen közös vetítési modell; a megjelenítés csak rajzol és szándékot továbbít. A kamera beállítása tartós, de nem játékrevízió. A fotó globális jogosultsága és az aktív sziget elérése külön állapot. A v14→v15 megőrző migráció nem ismétli a v13→v14 eltolást.

## Feladatok és tulajdonosi határok

1. A `milestone_definition.dart`, `path_rules.dart` és megfelelő domain tesztjeik: méret, kapuk, elérhetőség, három lépéses kiosztás (K3-02–03). Önálló domain-feladat.
2. Új, önálló vetítési geometria és célzott tesztje: homográfia, inverz, objektumhorgony és célpontok (K3-06–07). A domainfeladattól független.
3. Repository, séma, migráció, vezérlő és ezek tesztjei: mentés, ütközés, reset, történeti képjog, beállítás (K3-01, 02, 03, 05, 08). Az 1. feladat API-jához illesztendő.
4. A térkép, kompozíció és képnéző szétválasztása, assetek, nézetek és érintési rétegek; widgetes és képi ellenőrzés mind a négy változatban (K3-01, 04–07). Az 1–3. és 2. feladatra épül.
5. Határtesztek, natív aláírt frissítés/reset/jutalom és túloldali út, teljes `scripts/ci_verify.sh`, HUMAN-kiadás és ellenőrzött publikus APK (K3-08–09). Csak teljes implementáció után.

A két első rész külön fájlt és felelősséget érint, ezért párhuzamosan végezhető; a többi illesztés és integráció egymásra épül. A referencia- és saját képernyőképek az átvételi állapotokhoz tartoznak; a teljes PNG dekódolása a néző feladata, nem a rajzolási ciklusé. A rendelkezésre nem álló platformos futtatást külön jelezni kell.
