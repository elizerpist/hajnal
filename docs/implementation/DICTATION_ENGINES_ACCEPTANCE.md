# Diktálás és globális diagnosztika – megvalósítási kártya

Forrás: `e527e75c7320c3b4e54b7a8ac46f7cc706185c20:docs/implementation/HAJNAL_DIKTALAS_GLOBAL_DEBUG_IMPLEMENTACIOS_PROMPT.md`, Flutter-specifikáció 11.2. Vizuális referencia: ugyanebben a commitban `docs/implementation/dictation-diagnostics-reference.webp`; továbbá `docs/references/source-of-truth/` mind a hét PNG-je. Az aktuális alap `13d7efbed22b13cf1409b8aca079a4ef15910630`. A működésbeli eltérésnél a szöveges specifikáció, a megjelenésnél a Hajnal-stílus az irányadó.

## Architektúra és munkasorrend

- Tulajdonosok: a kiválasztott motor egyetlen Drift repositoryban; a diktálási kísérlet és annak reflectionId/motor pillanatképe koordinátorban; a szerkesztési állapot és mentés a meglévő `HajnalEditorController → ReflectionController → DraftSaver → ReflectionRepository` útvonalon. A UI csak állapotot jelenít meg és szándékokat továbbít.
- A hangmemó és a diktálás közös, permission előtti mikrofonbérletet használ; a meglévő `VoiceCoordinator` indítási megerősítése és megszakításkezelése megmarad. Egy típusos port mögött rendszer-, közös Whisper- és Parakeet-adapter; egyszerre egy modellkontextus.
- A meglévő `VoiceDiagnostics` az egyetlen, opt-in, korlátos eseménypuffer; a globális host a navigátor felett, de a `LockGate` védelmében. Egy clipboard-adapter és egy panel működik. Személyes szöveget, PCM-et, fájlutat, rekordazonosítót nem naplózunk.
- Ellenőrzési sorrend: határtesztek és natív függőség-feloldás; repository/migráció és közös hozzáférés; adapterek és modellcsomagolás; koordinátor/szerkesztő; választó és overlay; regresszió, képek, CI és aláírt HUMAN.
- A feladat közös állapottulajdonosokra és egymástól függő natív/mobil integrációra épül, ezért az integrációt és az elfogadást egy kézben kell követni.

## Elfogadás

| ID | Forrás | Kódterület | Elfogadási feltétel | Ellenőrzés | Állapot |
| --- | --- | --- | --- | --- | --- |
| D1-A | Prompt / képernyőterv | Dashboard, selector | Négy rendezett kártya, görgetés, helyes rádió- és elérhetőségi állapot, rendszer fail-closed | widget, képernyőkép | DONE |
| D1-B | Prompt | Drift / repository | Whisper Base alap; választás tartós; séma additív, régi adat megmarad | migrációs és repository teszt | DONE |
| D2-A | Prompt táblázat | natív rendszeradapter | hu-HU valódi offline ellenőrzés, Android manifest és iOS permission, nincs online fallback | natív teszt, tényleges Android/iOS mérés ahol elérhető | PARTIAL |
| D2-B | Prompt | Whisper adapter | base és small közös whisper.cpp adapter, magyar PCM, helyi modell | tényleges offline magyar átírás, idő/memória | PARTIAL |
| D2-C | Prompt | Parakeet adapter | v3 int8 teljes csomag sherpa_onnx futtatóval, magyar PCM | tényleges offline magyar átírás, méret/idő/memória | PARTIAL |
| D2-D | Prompt | modellmanifest / build / resolver | forrásrevízió, méret, SHA-256, licenc; csomagolás mindkét platformon; cache, streamelt atomi privát másolás és install-time assetpack forrás; nincs runtime letöltés | manifest-, APK- és offline teszt | PARTIAL |
| D3-A | Prompt | diktálás koordinátor / editor | kezdéskor motor és reflexió rögzítve, eredmény legfeljebb egyszer a kijelölésbe, megszakítás és késői callback biztonságos | unit/widget teszt | DONE |
| D3-B | Prompt | közös mikrofon / voice | permission előtt kizárás, megszakítás teljes lezárásig; hangmemó-regressziók nélkül | párhuzamossági és regressziós teszt | DONE |
| D3-C | Prompt | PCM adapterek | 16 kHz monó, hosszú felvétel darabolva, nem ment hangfájlt, nem blokkol UI-t, hibák magyarul | adapter/életciklus/terhelés teszt | DONE |
| D4-A | Prompt / képernyőterv | app overlay / LockGate | egy globális gomb minden route-on, drawer, IME és modal felett, ütközés nélkül; zárolva inaktív | widget/integráció és képernyőképek | PARTIAL |
| D4-B | Prompt | közös diagnosztika | közös sorrend és monoton idő, szűrők, teljes egyérintéses másolás, redakció, gyűjtés nélküli kikapcsolt build | unit/widget/clipboard és zártesztek | DONE |
| D5-A | Prompt / architektúra | csomagok és határtesztek | Flutter 3.41.4/Dart 3.11, iOS 13, zárolt függőségek, egyetlen tulajdonos és helyes rétegfüggés | feloldás, natív fordítás ahol elérhető, határteszt, analyze | PARTIAL |
| D5-B | Prompt / HUMAN | GitHub CI, release | teljes helyi ellenőrzés után egy push, ugyanazon SHA aláírt frissíthető APK; méret, telepítés, képernyőképek, letöltés és SHA-256 | CI és tényleges letöltés | NOT DONE |
| D5-C | Prompt | eszközök | fizikailag próbált motorok és magyar rendszerállapot megkülönböztetése a nem próbáltaktól | eszköznapló és átadás | PARTIAL |

Helyi bizonyíték: 291 Flutter-teszt, statikus elemzés, sémagenerálás és célzott megszakítási tesztek sikeresek. A Parakeet natív dekódoló az éppen futó ablakot befejezi a lezárás előtt; a megszakított eredmény nem kerül be a szövegbe. A PARTIAL tételek a CI-csomagolásra és tényleges Android/iOS mérésekre várnak; fizikai eszköz jelenleg nem csatlakozik.
