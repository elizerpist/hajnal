# Hangmemók: architektúra és elfogadás

Forrás: `d155d6b27b6763d5d9f5219c930531eb4875d19f:docs/implementation/HAJNAL_HANGMEMOK_IMPLEMENTACIOS_PROMPT.md`; vizuális referencia: `docs/implementation/voice-memos-reference.webp`, `docs/verification/editor-local/writing.png`; `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md` 11.3 és 13. fejezet; `docs/HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO.md`; a hét `docs/references/source-of-truth/` PNG. A képernyőterv vizuális elemei az íráslépéshez igazodnak; a meglévő lépéslogika és közös editor változatlan.

## Architektúrakártya

- A szöveges reflexió egyetlen tulajdonosa és írója a meglévő `ReflectionController` / `ReflectionRepository`, `DraftSaver`-rel. A stabil reflectionId az új vagy újranyitott rekordé.
- A hang műveleteinek és állapotának egyetlen közös tulajdonosa az injektált audio koordinátor; a UI nézetállapotot jelenít meg és típusos szándékokat továbbít. A rögzítő, lejátszó, session és privát fájltár platformadaptereken keresztül, a kompozíciós gyökérben kapcsolódik.
- A tartós memórekord és törlési sor írója a hangrepository, a reflexió kész/piszkozat állapotát a `ReflectionRepository` birtokolja. A `HajnalDatabase` additív v9→v10 migrációt és indexet biztosít. A lista csak reaktív ready rekordokat mutat.
- Adatút: reflection UI → reflection controller → közös audio koordinátor → repository és platformportok; az app-private fájl elérési útja az adapterben marad, a perzisztens hivatkozás validált azonosító.
- A szöveg flush, feltételes véglegesítés, utolsó hang törlése, szülőtörlés és tartós fájltakarítás tranzakciós határát közösen ellenőrizni kell; köztes fájlból azonos azonosítóval helyreállítás szükséges.
- Az egységes HajnalStyle és HajnalEditorHost marad a vizuális és inset-tulajdonos. Rögzítési óra csak az érintett panelt frissíti.

## Elfogadás

| ID | Forrás / tulajdonos | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| HM1 | Képernyőterv; reflexiós képernyő / Hangmemók | üres, két memó, felvétel, mentés, lépéslogika, billentyűzet, nagy betű, akadálymentesség | widgetteszt, helyi renderkép; Android CI-kép bekötve, futásra vár | PARTIAL |
| HM2 | 11.3; közös koordinátor és platformadapterek | offline AAC-LC felvétel/lejátszás, jogosultság, egy lejátszó, megszakítások és kézi újrakezdés | koordinátor- és widgetteszt sikeres; Android CI-próba vár, iOS eszköz/Xcode nem elérhető | PARTIAL |
| HM3 | Drift és privát fájlok; repositoryk | v9→10 migráció, több reflexió/memó, pending/ready, helyreállítás, tárhelyhiba, szülőtörlés és tartós takarítás | v9 migrációs, repository-, tárolási és versenyhelyzet-tesztek sikeresek | DONE |
| HM4 | Reflexió és Történetem; reflection/history repository | csak hangos véglegesítés, egy esemény, visszanyitás, utolsó hang törlése után piszkozat | repository-, history- és reflexiós widgettesztek sikeresek | DONE |
| HM5 | AGENTS; boundary, backup, adapterek | egy tulajdonos és írási utak, validált fájlkulcs, privát fájlok és célzott backup-kizárás | boundary-, migrációs és backup-konfigurációs tesztek sikeresek; natív visszaállítás még nem tesztelhető | PARTIAL |
| HM6 | Függőségek; pubspec, Android/iOS | Flutter 3.41.4/Dart 3.11, record 6.2.0, just_audio 0.10.5, audio_session 0.2.4, lockfile, platformminimumok | pub get, deps, enforce-lockfile sikeres; Android CI és iOS fordítás vár | PARTIAL |
| HM7 | HUMAN kiadás | egy commit/push; azonos aláírás, növekvő build, upgrade, nyilvános letöltés és SHA-256 | pontos commit CI, Android, publikus letöltés a push után | NOT DONE |

A fejlesztés az `origin/build/starter` `4d2eac2e61eb0de56e97427f6ba0b5dde48cfb01` állapotából, külön sparse munkafában indul. A `first-page` munkafa meglévő módosításai és stagingje megőrzendők. Helyben Android-eszköz és Xcode rendelkezésre állását külön ellenőrizni kell.

## Későbbi hordozható mentés szerződése

A `ready` rekord a `memoId` kulccsal az alkalmazás támogatási könyvtárának `voice/<memoId>.m4a` fájljára hivatkozik; abszolút útvonal nem tartós adat. Egy későbbi, verziózott `.hajnal` exportnak konzisztens SQLite-pillanatképet, az abban szereplő kész AAC-LC hangokat és integritási manifestet kell együtt csomagolnia. A tervezett csomag appzártól független jelszót, Argon2id kulcsszármaztatást és streaming hitelesített titkosítást használ; import előtt a verziót és sértetlenséget ellenőrizni kell. Az exportfelület és a kriptográfia nem része ennek a változtatásnak. A fájlgyökér a platformadapter konstruktorában cserélhető.

A helyi teljes Flutter-kör 248 teszttel sikeres volt; az ezt követő törlési újrapróbálás-hibajelzés javítása és a reflexiós előzmény külön célzott tesztet kapott. A formázás és a statikus elemzés ellenőrzése is sikeres. A helyi képi összevetés Flutter-widgetes fixture, nem Android-eszköz bizonyíték. A GitHub-próba két listatételét fixture adja, a rögzítő és a lejátszó natív Android adaptert használ kikapcsolt hálózattal. Fizikai Android-eszköz és iOS/Xcode jelenleg nem csatlakozik.
