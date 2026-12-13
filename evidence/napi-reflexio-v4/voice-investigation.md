# V4 hangmemó – elkülönített bizonyíték

## Igazolt forrás és helyi reprodukció

- A v142 címkézetlen position/failure/completion streamet használt, és a hanghossz ellenőrzése ugyanazt az AudioPlayert töltötte újra. Ez forrástény; a telefonon látott ismétlődő visszaugrás okát önmagában nem bizonyítja.
- A v142-en futtatott célzott coordinator tesztben A 9000 ms után B-re váltva a publikus pozíció 9000 ms maradt az elvárt 0 helyett. Ez szkriptelt porttal igazolt coordinator-hiba, nem natív lejátszási vagy fizikai telefonos mérés. A RED napló: `hajnal-v4-component-red.log` (helyi munkanapló).
- A fedő kártyafelület tesztje v142-en a gradient miatt piros. A kompakt reflexió-fogyasztó most ugyanazt a normál `CardRole.small` dekorációt használja, mint a nem kijelölt hangulat. A másik fogyasztó nem kompakt dekorációja megmarad.
- A seek első widgetpróbája a Flutter Slider relatív drag-mechanizmusával egy nagy első mozdulatnál 45 s helyett 18 s előnézetet mutatott. A közös voice track ezért a saját hitboxának abszolút koordinátáiból számítja a tap/start/update/end célját; a végső koordinátát a pointer kilépésekor is használja. Függőleges versenyvesztés/cancel nem ment seeket.
- Az első V4 seek-jelölt további widgetes RED próbájában az A-n kezdett, lent maradó pointer a közös hitbox GlobalKey-jával B-re került, és B-n 72000 ms-os seeket küldött. Ez a még ki nem adott seek UI hibája, nem a v142 telefonos visszaugrásának magyarázata. A hitbox alatt session-kulcsú subtree szakítja meg a régi recognizert forrásváltáskor; a regresszió külön megköveteli a régi pointer figyelmen kívül hagyását és egy friss B-tap működését.

## Javítás és trace szerződés

Minden betöltött forrás külön AudioPlayer és session; a felvétel ellenőrzése külön, rövid életű probe-player. A session címkéje a playerhez kötött callback closure-ből jön, nem az aktuális kártyanévből. Késő frame, hiba és completion nem fogadható el másik sessionhöz. A lejátszó saját pozíciója és betöltött időtartama jut a coordinatorhoz és a stabil trackhez; nincs szintetikus folyamatos számláló.

Az új diagnosztikai sorok csak numerikus session-helyettesítőt, eseménykódot, állapotkódot, időtartamot, pozíciót és preview flaget tartalmaznak. Nincs hang, fájlnév/útvonal, memóazonosító vagy felhasználói szöveg. Állapotkód: 0 loading, 1 playing, 2 paused, 3 completed, 4 failed. `playback.player`, `playback.coordinator`, `playback.render` külön rétegek; `playback.load`, `playback.seek`, `playback.stop` explicit műveletek. A preview csak helyi UI, a végleges seek a coordinator soros, legutóbbi célra összevonó útján fut. Pause/seek nem indítja el a hangot.

## Natív kontroll, még nem helyi telefonos eredmény

`integration_test/voice_playback_trace_test.dart` azonos harnessként futtatható v142-n és a javításon. Saját ideiglenes mappában készít egy 90 s, 8 kHz, mono, halk 440 Hz PCM hangot; nem kér mikrofont, nem használ személyes mentést. Az AudioPlayerrel natívan ellenőrzött időtartam után egy lejátszás nyolc másodpercéről mintázza a valódi platformpozíciót, a coordinator értékét és a ténylegesen renderelt progresszt. Külön pause-tartást, a V4-en `HAJNAL_V4_EXPECT_SEEK=true` mellett 27 s-os szüneteltetett seeket és resume-ot vizsgál. A tisztított trace az app saját external-files könyvtárába kerül `voice-v4-trace.txt` néven.

A [49168278034 futás](https://github.com/elizerpist/hajnal/actions/runs/49168278034) v142 jobja Android API35/x86_64 emulátoron sikerült: 16 mintában 349→8189 ms, a nyers AudioPlayer-, coordinator- és ténylegesen renderelt érték minden mintában egyezett (legnagyobb eltérés 0 ms). Ebben a rövid próbában nincs visszaugrás; ez nem bizonyítja az eredeti telefonos jelenség okát vagy hiányát. A v142 port nem ad natív player-state-et: ezt a trace elérhetetlenként jelöli, a `playing` külön a coordinator állapota. A [tisztított konzoltrace](native/v142-trace.txt) és [összegzése](native/v142-summary.json) megőrzött.

A futás candidate jobját a harness dinamikus enum-`.name` hívása állította meg, nem mért app-regresszió. Statikus `Enum` casttal javítva, alkalmazáskód módosítása nélkül. A `flutter test` eltávolította a tesztappot, így az utólagos `run-as` kiolvasás hibaszövege nem trace. A konzolos kinyerés most exact-SHA/header/pass ellenőrzéssel zár; négy pozitív/negatív önellenőrzés igazolta. A sikeres v142 mérés megismétlése nélkül csak a javított candidate kontrollját indítottuk. A widget fake-jei továbbra sem AudioPlayer-/telefonos eredmények.

A javított kontroll [49169869877 futása](https://github.com/elizerpist/hajnal/actions/runs/49169869877) **sikeres**, forrás `8f4c7a3dbae315f0ad828de7050ebda86724060a`; a production appkód megegyezik a `07cdf308` WIP-pel. A [candidate trace](native/candidate-trace.txt) és [összegzés](native/candidate-summary.json) a ténylegesen letöltött artifactból ellenőrzött. Ez rövid lejátszásdiagnosztika, nem teljesítménybenchmark vagy telefonos elfogadás.

| Android API35/x86_64 emulátoros kontroll | Minták | Pozíciótartomány | Player/coordinator/render legnagyobb eltérés | Visszaugrás |
|---|---:|---:|---:|---|
| v142, `93da73ce1178` | 16 | 349–8189 ms | 0 ms | nem reprodukált |
| V4, `8f4c7a3dbae3` | 16 | 349–8189 ms | 0 ms | nem reprodukált |

A V4 szüneteltetett seekje natív playeren és coordinatoron is 27000 ms, `playing=false`; resume után 27573 ms. A v142 és V4 pause-tartási assertje sikerült. A telefonon észlelt ismétlődő visszaugrás eredeti oka továbbra is **nyitott**, a kontroll azt nem reprodukálta és nem cáfolja. Fizikai Android/iPhone IME és telefonos lejátszás nem tesztelt.

API-forrás: [just_audio AudioPlayer](https://pub.dev/documentation/just_audio/latest/just_audio/AudioPlayer-class.html), különösen a `positionStream`, `duration`, `seek`, `pause` és `dispose` szerződése.
