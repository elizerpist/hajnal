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

E fájl írásakor a natív kontroll futtatása még vár; a widget fake-jeit nem nevezzük AudioPlayer-/telefonos mérésnek. A GitHub Android-emulátor eredményét és futáslinkjét az integráló journal egészíti ki. Emulátoros tiszta eredmény sem bizonyítja az eredeti telefonos visszaugrás okát.

API-forrás: [just_audio AudioPlayer](https://pub.dev/documentation/just_audio/latest/just_audio/AudioPlayer-class.html), különösen a `positionStream`, `duration`, `seek`, `pause` és `dispose` szerződése.
