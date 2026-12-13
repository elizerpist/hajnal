# Domain szétválasztás – munkanapló

Forrás: `docs/implementation/HAJNAL_OSVENY_HIBRID_36_37_PROMPT.md` §3–4 / H01, H02, H04; elfogadott terv: `docs/implementation/bejarhato-osveny/HIBRID_TERV_ES_ATVETEL.md` 2. feladat.

## Architektúrakártya

A meglévő WalkNetwork az egyetlen topológia/BFS/tie-break tulajdonos. WalkSession az egyetlen egyenleg, vertex, plan, aktív idő és állapotgép tulajdonos, a controller marad az egyetlen külső írási út. A geometria a külön immutable WalkProjection tulajdona: a közös logikai fázisból ad vetített pontot. A gráf/session nem választ térképet, nem tart vetített pontot. A projection nem hoz létre második gráfot, a megadott közös gráf ellen validál. Nincs I/O, Flutter, widget, adatbázis vagy hálózat a domainben. A meglévő szegmens-ívhossz algoritmust áthelyezzük a projectionbe; nincs második interpolátor.

A külső controller, assetadapter és view-data hívók átállítása a fő végrehajtó feladata. Teszt/szállítás e részfeladatban csak a modell- és projekcióteszt, nincs commit, push vagy APK.

| ID | Forrás | Kód | Feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|---|
| D01 | H01 / §3 | network | Geometriamentes immutable gráf; 12/17/170/165, hibás topológia elutasítva | model | DONE |
| D02 | H02 / §3 | network/plan | Eredeti BFS, egységár, stabil holtverseny, párhuzamos 10/16, minden csúcs | model/projection | DONE |
| D03 | H04 / §3 | session/progress | 200ms monoton fázis, 6→5. határ→1, híd12 fél és alt16 reverse | model/projection | DONE |
| D04 | H01 / §4 | projection | Külön immutable geometria, teljes gráfazonosság, folytonos ívhossz, pontos végpont | projection | DONE |
| D05 | H10 / §7 | domain | Flutter/I/O mentes topológia és session, egy interpolátor, nincs kiválasztott térkép | direkt import/ownership inspeckió; integrált boundary futás a fő végrehajtónál | DONE |

## TDD bizonyíték

1. RED: a külön célzott `topology loads without projected geometry` teszt a változatlan produkciós kóddal `FormatException: Expected finite walking coordinate` hibával megbukott. Eltávolította a rajztérméreteket és a szegmensgeometriát, a node-map helyett azonosítólistát adott. Az első, közben szerkesztett tesztes futás nem számított bizonyítéknak; a stabil, külön ismételt RED futás igen.
2. GREEN: a szétválasztás után 29 modell/projekció teszt átment, a második vetület kezdetben szándékosan eltérő szintetikus geometria volt.
3. RED: valódi exportált 36/37 adatokra átállítva az azonos értékű, de hibás típusú `index: 1.0` és `steps: 6.0` ellenőrzés megfogta a laza numerikus egyenlőséget (`WalkProjection` visszatért FormatException helyett). A parser a közös szigorú `walkPositiveInt` validálást használja.
4. GREEN: a végső célzott proot futás **30 tesztet sikeresen végrehajtott**, exit 0:

```sh
proot-distro login ubuntu -- bash -lc 'cd /data/data/com.termux/files/home/ubuntu/flutteruser/flutterapps/hajnal/.worktrees/idovonal-nezetek && /home/flutteruser/flutter/bin/flutter test --no-pub test/walkable_path_model_test.dart test/walkable_path_projection_test.dart'
```

A végső projekcióteszt az `assets/walkable_hybrid/graph.json`, `alkony36/geometry.json`, `alkony37/geometry.json` valódi exportjával futott; a 36-os pontok, minták és poligonok értékeit az eredeti `assets/walkable_path/network.json` ellen is pontosan összeveti. 165 induló csúcs, minden irány, 0/1/5/6/170 keret, stabil útiterv és 170 célmező BFS-minimuma ellenőrzött. Az 5. határ→1 pont, híd12 fél lépés, alt16 visszaút és monoton aktív idő külön tesztet kapott.

## Végleges publikus szerződés

- `WalkNetwork.fromJson(json)` → `nodes`, `vertices`: immutable `Set<String>`; `routes`, `segments`: immutable map. A node lista és a régi koordinátamap kulcsai is támogatottak. A geometria nem része a gráfnak.
- `WalkSegment`: `id`, `route`, `index`, `from`, `to`; nincs mintapont vagy poligon.
- `WalkPlan.progressAt(Duration)` és `WalkSession.progress`: immutable `WalkProgress`. Nyugalomban `vertex`, mozgásban `segmentId`, `forward`, `fraction`; az utóbbi a mozgás irányában 0…1. A session dispose megtartja az utolsó logikai fázist, a plan/reachability megszűnik.
- `WalkProjection.fromJson(json, network: sharedNetwork)`: a megadott hálózat ellen teljes ID/topológia/folytonosság ellenőrzés, nem épít második gráfot. `routes` opcionális; ha van, pontosan egyeznie kell.
- `WalkProjection`: `network`, `width`, `height`, `nodes`, `vertices`, `segments`; `poseAt(WalkProgress)` adja a képi talppontot.
- `WalkProjectedSegment`: immutable `polygon`, `samples`, `pointAt(double)`; `.topology` pontosan a megadott gráf szegmensobjektuma, az ID/topológia getterek arra delegálnak. Az ívhossz-tábla és interpoláció egyetlen hivatalos helye ez az osztály.
- `PathPoint` külön tiszta értéktípus, a `walk_network.dart` kompatibilisen re-exportálja. A közös JSON-validátorok a `walk_json.dart` fájlban vannak, nincs másolt parsermechanizmus.

## Határ és korlát

A domainben nincs Flutter, `dart:io`, hálózat, kiválasztott térkép, kamera vagy mentés. A közös BFS/útvonalköltség/holtverseny mechanizmus változatlan. `git diff --check` tiszta; `pubspec.lock` és `pubspec.yaml` változatlan.

A teljes integrált architecture suite, analyze, controller/UI/cache, APK és fizikai vizsgálat nem e részfeladat futása: ezeket a fő végrehajtó végzi. Itt nem készült commit vagy push. A D05 DONE a domain direkt import- és tulajdonosi ellenőrzését jelenti; az integrált boundary mérföldkövet nem állítja teljesítettnek.

# Erőforrás- és vezérlőteszt-migráció – munkanapló

Külön delegált, teszt-only részfeladat: `test/walkable_path_resources_test.dart`, `test/walkable_path_hybrid_test.dart`, `test/helpers/walk_hybrid_test_assets.dart`. Produkciós kód nem változott ebben a részfeladatban.

| ID | Forrás | Tesztterület | Bizonyítandó működés | Állapot |
|---|---|---|---|---|
| T01 | H07/H10 | resources | Közös metadata egyszer; road-vector egyszer; csak teljes raszterfedéssel usable; meleg nézethez nincs új betöltés | DONE |
| T02 | H04 | hybrid | 6→5. határ→1 pont; teljes jelenet atomi frame-csere; ár, terv, elapsed, elérhetőség megmarad | DONE |
| T03 | H05 | hybrid | Késleltetett A→B→A, azonos választás, dekódhiba/újrapróbálás, háttér és váltás külön szünetok | DONE |
| T04 | H05/H07 | resources/hybrid | Kilépés közbeni metadata/vector/image válasz nem publikál; minden létrejött handle egyszer szabadul fel | DONE |
| T05 | H04 | hybrid | Híd12 fél lépés és alt16 visszafelé .25/.75 fázis, váltással mindkét irányban, egyszeri ár | DONE |
| T06 | H09/H10 | resources | 4096-os timing-korlát, 120Hz túlfutások, delta/timer; slop/multitouch/cancel érintéssorozat megőrzése | DONE |

A helper a valódi közös graph.json-t használja. A geometriák a 36-os tényleges adatai és annak tudatos +10 x tesztvetülete; az alkalmazás valós 36/37 geometriáját a korábbi domain projekciótesztek ellenőrzik. A controller tesztjei nem állítanak privát vertexet vagy sessiont: a hídhoz és obszervatóriumhoz valódi kifizetett útitervvel jutnak el.

A késleltetés név szerinti egyszeri válaszkapu, explicit requested-visszajelzéssel. A képek valódi apró 4×4 engine handle-ek; a kép- és vektor-wrapper minden dispose hívást számol. Az első futás nyolc ellenőrzés után tesztharness-várakozás miatt megállt: a fake timer zone-ban létrehozott Completer nem szállította a később kért natív erőforrás-választ. A helper kapui ezért az erőforrás-művelettel azonos `tester.runAsync` zónában készülnek és a kérésvárásnak 10 másodperces korlátja van. Így a hibaválaszok is a teszt megfelelő hibazónájában maradnak; nincs Zone.root kerülőút. Ez nem produkciós hiba és nem sikeres ellenőrzési futás.


## Erőforrás/controller GREEN bizonyíték

A végső stabil kóddal futott célzott ellenőrzés **18/18 PASS**, exit 0, tesztvégrehajtás 17 másodperc:

```sh
proot-distro login ubuntu -- bash -lc 'cd /data/data/com.termux/files/home/ubuntu/flutteruser/flutterapps/hajnal/.worktrees/idovonal-nezetek && /home/flutteruser/flutter/bin/flutter test --no-pub test/walkable_path_resources_test.dart test/walkable_path_hybrid_test.dart'
```

A kapuk a művelettel közös natív `tester.runAsync` zónában készülnek. A hibakaput is valódi `completeError` hajtja, amelyet az alkalmazás catch-ága kezel; nincs lenyelt hiba vagy teszt-only produkciós setter. A controller hibakezelési, megszakítási és atomi publikálási kódján nem kellett változtatni.

A 18 ellenőrzésben a régi diagnosztikai és tap-sequence regressziók is benne vannak. A teljes test suite, analyze és widget/menu ellenőrzés a fő végrehajtó/integráció része. Ezek a 4×4 tesztképek a helyes erőforrás-életciklust és állapotot bizonyítják; látványazonosságot, valós képminőséget vagy telefonos sebességet nem állítanak.

A saját tesztfájlokra és e jelentésre a `git diff --check` tiszta; commit/push nem készült.
