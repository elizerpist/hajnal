# H09 – későn kézbesített engine-frame-ek kezdőszűrése

A root által jóváhagyott D09-09 szűk architektúrakártya és elfogadási sor a `diagnostics-report.md` fájlban, a kód módosítása előtt készült. Egyetlen tulajdonos maradt: `lib/core/diagnostics/frame_timings.dart`; a Walk az adapter fogyasztója, nem másolja a szűrőt.

A helyi SDK vizsgált szerződése: `ui/platform_dispatcher.dart` a timingok batchelt, debug/profile módban közel100 ms-os, release-ben közel1 s-os kézbesítését írja le. A `scheduler/binding.dart` aktuális callbacklistának adja át a teljes batch-et, feliratkozási kezdőhatár nélkül. A `shell/common/shell.cc` UI-taskban kézbesít; az ütemezési késleltetésre ez nem ad kemény felső korlátot. A dialog `route.completed` ezért a panel eltűnését igazolja, a korábbi raster-timingok kiürülését nem. A `flow/frame_timings.cc` ugyanahhoz a raster-befejezéshez monotonic és wall-clock anchor értéket rögzít.

Az [érdemi RED](timing-window-red.log) két korábbi frame-et adott a frissen indult Walk-mérésnek: egy teljesen korábbit, és egy kezdés előtt buildelő, kezdés után rasterizált panel-frame-et. Mindkettő tévesen beleszámított (`UI/Raster n=2`, elvárt0).

Az opt-in API: `DiagnosticFrameTimings.start({int? notBeforeWallMicroseconds})`. A legacy `start()` nem szűr és megtartja a korábbi raw mezőket. A fence aktív állapotban a frame saját anchorából számol:

`buildStartWall = rasterFinishWallTime - (rasterFinish - buildStart)`

A kezdőhatár előtti build nem minta; a kezdőhatáron induló build már minta. A hiányzó/nem pozitív wall anchor, negatív build-kezdőérték, visszafelé mutató build→raster intervallum vagy nem pozitív számított wall-kezdés külön érvénytelen. A csak olvasható `excludedBeforeStart` és `invalidWallAnchor` két külön, `0x7fffffff` értéknél telítődő számláló; új capture nullázza őket, stop után megmaradnak. Nincs új buffer, logger, drain-engine vagy per-frame formázás.

A Walk `DateTime.now().microsecondsSinceEpoch` határt ad és a két kizárási számot jelenti. A két meglévő 4097-frame fixture wall-anchorát a saját monotonic30 ms-os intervallumával összetartozó epochértékre igazítottuk. Minden meglévő 4096/n/p50/p95/over-budget/sorozat/veszteség assert változatlan.

Érvényességi korlát: ez kezdőablak-szűrés, nem fizikai input-to-present párosítás. Az `engine_unaligned` és az `operation: unknown` változatlan; a raw engine-epoch nem válik wall-clockká. Wall-clock óraugrás és a két anchor-leolvasás közötti rövid eltérés határközeli bizonytalanságot okozhat. A cél Android platform; eltérő platform wall-clock szerződését külön kell vizsgálni. A stop azonnal leiratkozik: az addig még kézbesítetlen tail elemszáma ismeretlen, és ezt a Walk-jelentés kifejezetten közli. Nem állítunk teljes engine-frame-lefedettséget vagy telefonos teljesítményeredményt.

Ellenőrzés: [21/21 PASS](timing-window-green.log), azaz négy új shared-adapter/Walk regresszió, az érintetlen legacy v131 adapterpróba, nyolc diagnosztikai és nyolc resource próba. Az [öt érintett Dart-fájl analyze-ja](timing-window-analyze.log) tiszta (30.5 s), `git diff --check` tiszta. Minden SDK-parancs Ubuntu/proot alatt futott, más Flutter-paranccsal nem párhuzamosan; a teszt `--no-pub --no-test-assets --concurrency=1` kapcsolókat használt. Nincs widget/full-suite ismétlés, build, commit vagy push ebben a részfeladatban. D09-09: DONE.
