# Ösvény trace-v2: megosztható mérési bizonyíték

Alap: `63515fa00f9e59621ed21be381e4e32d7b2f2b10`. A pontos alkalmazásjelölt és az online átadás a [közös journal](../../docs/implementation/merfoldkovek/TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md) trace-v2 bejegyzésében szerepel. Személyes telefonos adat nincs ezekben a fájlokban.

## Nyers adatok és környezet

- [320 tényleges UI-kontroll](controls-final.json): 8/50 út × Régi/Alkony × 1×/2× × léptetés/zoom/útlerakás × 10 = 240; további 80 teljes láthatóságú, 0,5× kontroll (léptetés/zoom × 10). Az összes 196 cellánál a léptetés tiltott, így ebből 40 minta szándékosan elutasított input, nem kameramozgás.
- [160 lefedettségi kontroll](ci-control-coverage.json): minden 8/50 × Régi/Alkony × 1×/2× esetben 10 változatlan és 10 megváltozott látható cellakészlet. Ez közvetlen kameramátrix-kontroll, nem pointerkésés-mérés.
- [Összesítés](summary.json): mintaszám, medián és nearest-rank p95 (`sorted[ceil(.95*n)-1]`), műveletenkénti teljes szakaszok. Mind a 480 kontrollban 0 eldobott esemény/részlet/művelet/frame. Szoftveres engine-frame mintaszám: 0.
- [Valódi HajnalApp clipboard, teljes szöveg](production-mixed.txt), [azonos ablak strukturált eseményei](production-mixed.json), [új, lejárt tétlen ablak másolata](production-expired-idle.txt). Az automatikus belépési trace után a tényleges Térképnapló start/bezárás/műveletek/lejárat/másolás útvonala; lerakás, léptetés, zoom, valódi kompakt scroll és kétszeri képmegnyitás/bezárás egy kézi ablakban. A szintetikus debug build SHA mezője `unknown`; az online HUMAN fordítás a pontos build SHA-t kapja.
- [72 appkép hash-összevetése](parity-comparison.json): A végső 72 kép bájtra egyezik az alappal. A korábbi hideg futás 71/72-es jegyzéke helyben megmaradt; a végső összevont futás már betöltött háttérrel is egyezik. Nem cseréltünk képet régi bizonyítékra. [2D útkivágás](parity/basic-2d-cinema1-roads-close.png), [3D Kertmozi-kivágás](parity/extended-3d-cinema3-cinema-close.png), [végső Extended/2D appkép](parity/extended-2d-cinema1-alkony.png).

Ubuntu proot ARM64 / Android host, Flutter 3.41.4, Dart 3.11.1, debug JIT szoftveres widget-engine; SQLite `NativeDatabase.memory`, nem telefonos fájlos I/O. Fixture: `osveny-v1`, seed 466, ugyanaz a négy állomás, 8/50 út, készlet 10/típus; Extended/3D/fullscreen, 412×892 dp, DPR1. A fixture és készlet visszaállítása kizárólag memóriabeli tesztadatbázisban történik. ADB-re nem vártunk; fizikai teszt nincs.

## Eredmény és korlát

Alkony, 1×, n=10 soronként; medián / p95, ms:

| Szakasz | 8 út, új út | 50 út, új út | 50 út, léptetés | 50 út, zoom |
|---|---:|---:|---:|---:|
| Felengedés → célrajz beadva | 141,550 / 196,501 | 540,908 / 706,555 | 40,948 / 66,269 | 42,928 / 80,251 |
| Teljes tranzakció | 6,556 / 13,320 | 5,756 / 19,009 | nem alkalmazható | nem alkalmazható |
| Következő scheduler-frame várása | 0,196 / 0,818 | 0,147 / 1,280 | 0,332 / 0,710 | 0,529 / 0,783 |
| Teljes BoardFrame | 0,761 / 1,085 | 0,994 / 1,336 | lásd JSON | lásd JSON |
| Megfigyelt world-layout határ | 21,307 / 34,447 | 17,109 / 55,440 | 10,384 / 24,455 | 11,631 / 48,968 |
| Teljes száraz surface | 59,132 / 80,387 | 453,062 / 586,610 | 0,035 / 0,043 | 0,034 / 0,042 |
| Ebből contour, contains beleszámítva | 17,416 / 34,053 | 221,109 / 237,198 | cache-hit | cache-hit |
| Ebből contains | 14,959 / 25,642 | 206,465 / 223,911 | cache-hit | cache-hit |
| Mért paint | 1,461 / 1,719 | 3,131 / 29,231 | 3,796 / 17,802 | 3,680 / 19,204 |

A megfigyelt layout egy mérés alatt kért szülőhatár-passz; a leszármazottak külön relayout-rootként is futhatnak. Nem teljes vagy kizárólagos Flutter-layout idő. A contains időzítése önmagában is mérési többlet. Az egymásba ágyazott szakaszokat tilos összeadni. A szoftveres scheduler pump nem fizikai vsync; UI/raster/app órát nem párosítottunk. A draw submit nem kijelzőn megjelenés.

**Nincs optimalizálási próba és nincs bent hagyott lagjavítás; telefonos gyorsulás INCONCLUSIVE.** A kamera azonos tartós száraz bemenetnél már újrahasználja a surface-t (a Dusk kontrollokban találat), változatlan és megváltozó láthatóság mellett is. A valóban új út topológiaváltása miss és helyben drága teljes kontúr. Ez külön következő irány bizonyítéka, nem indok általános renderrefaktorra vagy a korábban elutasított elsőhúr-normál rövidítésre. Optimalizálás utáni sorozat n=0; a fenti értékek nem előtte/utána gyorsulási arányok.

## Újrafuttatás és telefonos használat

A lokális kontrollokat Ubuntu prootban, egyetlen Flutter folyamatban futtattuk: `TRACE_V2_LABEL=final flutter test --no-pub test/milestones/trace_v2_measurement_test.dart`, majd `flutter test --no-pub test/milestones/osveny_scene_coverage_test.dart`. A teljes technikai csomag külön futott; annak párhuzamos timingjai nem helyettesítik az izolált kontrolladatot. A kontrolladatok az utolsó, egyetlen hiányzó út-state-publication kezdőhatár pótlása előtt készültek: külön state-publish részidő ezekből nem számítható. A végső production clipboard regresszió már ezt a határt is megköveteli. A vegyes widgetteszt esetleges engine-mintái szintetikusak, nem telefonos frame-ek. A teljes 33 koordináta/UV/normál oracle és 14 elutasított ellenpélda változatlan. A diagnosztikai callback be/ki állapotban a teljes part rekordjai egyeznek.

Telefonon: **Mérföldkövek → Térképnapló → 20 mp mérés indítása → Bezárás**. Egy ablakban egy út lerakása, nyilas léptetés, +/- zoom, majd elért állomás képének megnyitása és Vissza. Kompakt nézetben egy valódi görgetés is mérhető. **Térképnapló → Mérés leállítása** (vagy várd meg a 20 mp végét) **→ Másolás a vágólapra**. A másolat `schema=2`, capture/build SHA, rövid magyar összegzés, teljes rendezett szakaszok és `UI/raster unpaired` részt tartalmaz. Új mérés előtt másold ki az előzőt. A lerakás valódi mentésváltozás; nincs automatikus visszaállítás. A fizikai elfogadás **PENDING, USER ONLY**.
