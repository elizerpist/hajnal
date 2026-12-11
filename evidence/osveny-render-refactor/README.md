# Ösvény renderrefaktor – mérés és telefonos kontroll

Bázis: `b68be8a3531a86ac4967f2e5fc992f86b9d42e79`.
Követelmények: [elfogadási jegyzék](../osveny-render-refactor-acceptance.md).
A fizikai elfogadás **PENDING, USER ONLY**.

[Végső A/B, minden regresszióval](ab-results.md), forrás7e9862b: sűrű út335→130ms,shell299→17ms,hideg tartalmas1159→1877ms,8 utas állomás249→500ms.82 csoport/áganként820 export/n=10,veszteség0. A refaktor funkcionális kontrolljai sikeresek; általános teljesítménysiker nincs igazolva. [Forrásmanifest](measurement-provenance.json), [veszteség/kamera ellenőrzés](ab-validation.json).

A helyi mérés Ubuntu/proot ARM64, Flutter test debug/JIT, software Skia,
412×892 logikai pixel, DPR 1 és SQLite-memóriaadatbázis. A rögzített seed,
revízió, képek, készlet és állomások mindkét renderágnál azonosak. A
`cold-route` új route-hoz tartozó képkatalógust jelent; a processz, asset-bundle
és Skia cache-e már meleg lehet. Ezekből az adatokból nem következik telefonos
késleltetés, GPU-ok vagy a 25%-os fizikai cél teljesülése.

A schema=2 export külön tartja az input-felengedéstől a nyers rajzbeadásig,
illetve a handler kezdetétől a rajzbeadásig mért időt. A shell nem tartalmas
világkép. A `draw_submitted` nem fizikai megjelenés. Az engine/UI/raster minták
`timing_unpaired` jelölésűek, nem művelethez párosított bizonyítékok.

A hám `test/milestones/render_refactor_ab_test.dart`; a teljes mátrix
`RENDER_AB_FULL=1`, alapértelmezésben műveletenként tíz ismétlés.
`RENDER_AB_MODE=old` vagy `new` egy ágat futtat. A
`RENDER_AB_OUTPUT=<relatív JSON-útvonal>` menti a szintetikus nyers exportot.
Az összesítő `scripts/summarize_render_refactor.py`; nearest-rank p95-öt,
mediánt, elemszámot és minden külön veszteségszámlálót közöl. Az üres tábla
`empty_board`, a kamera határán tiltott lépés `camera_bounds/rejected`, nem
sikeres tartalomrajzolás.

A csík- és vízregresszió részletei, azonos koordinátájú kivágásai:
[varratvizsgálat](task-seams-report.md). A tényleges Android-kép privát marad;
a szoftveres eredmény nem bizonyítja annak fizikai megszűnését.

## Rövid telefonos menet az átadott egyetlen APK-val

1. A főmenü hibakereső ikonján: **Térképdiagnosztika → Régi renderer**.
   Ez független a térkép Régi/Alkony grafikájától. Válaszd a
   **Mérés élesítése** pontot, majd húsz másodpercen belül koppints a
   **Mérföldkövek** gombra. A capture így már a belépés inputja előtt él.
2. Ugyanazon mentésen figyeld a shellt és a használható térképet. Végezz azonos
   léptetést és zoomot (0,5×/0,75×/1×/2×), nyiss elért képet, majd térj vissza.
   A térképnapló **Másolás a vágólapra** gombja adja a bounded exportot.
3. Vissza a főmenübe; válassz **Új renderer**-t, élesíts új capture-t, ismételd
   meg ugyanazon pályán, kamerán, grafikával és kártyabeállítással. Tíz azonos
   művelet/ág szükséges az összehasonlítható mediánhoz és p95-höz.
4. Lerakási A/B-hez külön tesztmentésből indulj mindkét ágon, azonos készlettel.
   Ellenőrizd az út és a 3×3 állomás megjelenését, valamint a Kertmozi–
   Vámpírkastély füvet tört kamerán és két zoomon. A Holdstég kapuja, a
   híd/szurdok víznyílása és a külső part maradjon nyitva. A Régi artwork,
   2D és Basic kontrollt is nézd meg; a végén állítsd vissza a saját nézetedet.

A renderer választása csak a futó munkamenetre szól. A mentés, készlet,
jutalom és játékszabály a meglévő közös adatgazdáé.
