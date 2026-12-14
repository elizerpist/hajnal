# V5 hang – vizsgálat és elfogadás

Forrás: `docs/implementation/HAJNAL_NAPI_REFLEXIO_V5_JAVITAS_PROMPT.md` 1–2,6;
`NAPI_REFLEXIO_V5_ATVETEL.md` V stream és V4 átvétel. Jóváhagyott terv alapján.
Közvetlenül olvasott referencia: részletes alkalmazásspecifikáció, pinelt
`record 6.2.0` és `just_audio 0.10.5` forrása; képként megnyitva
`docs/references/source-of-truth/eszkozok_12lepes_naplo.png`,
`designnkovetelmenyek.png`, `evidence/napi-reflexio-v4/voice-card.png`.

## Architektúrakapu

Az egyetlen audio/session/seek tulajdonos a meglévő `VoiceCoordinator`;
UI csak intentet és helyi drag preview-t tart. A platform natív seek-ACK után
címkézett session/revízió frame-et ad; az újrakezdés, váltás, visszafelé seek
és vég explicit trace ok. Nincs monoton clamp vagy szintetikus player óra.
A meglévő `VoiceDiagnostics` az egyetlen monoton, bounded trace-sink.
Az aktív `_recorder.onAmplitudeChanged(80ms)` adja a valódi dBFS mintát,
porton át a coordinator sessionhöz kötött fix gyűrűpufferébe. A megjelenítő
csak izolált painter; nem indít recorderfolyamot, nem tárol idősorokat.

| ID | Forrás | Terület | Feltétel | Igazolás | Állapot |
|---|---|---|---|---|---|
| V-01 | prompt 1–2 | coordinator/port/platform | drag pause egyszer, drop seek egyszer, ACK után resume; cancel/pause/end/váltás érvényes | unit + widget + hat handoff-regresszió zöld | DONE |
| V-02 | prompt 1–2 | seek track/diagnostics | rev-ACK handoff, fix címke/hitbox, közös trace raw/coordinator/render geometriával | widget zöld; natív start/drop/long HTTP429 miatt BLOCKED | DONE |
| V-03 | prompt 6 | recorder/port/waveform | valódi bounded minta, silence kifut, stop/restart/lifecycle tisztít, izolált paint | unit + widget + pinned API; kép és véges ticker ellenőrzött | DONE |
| V-04 | architektúra | teljes voice | egy owner, UI-ban nincs platform/I/O/recorder; nincs másolt seek | teljes külön boundary újrapróba 83/83 PASS | DONE |
| V-05 | telefonos tünet | fizikai telefon | sima start/drop, hang ténye/stream/pixel külön mérve | felhasználói telefonpróba | NOT DONE |

## Bizonyított és nyitott

A kód a seek Future után törölte a preview-t; a címkék szélessége változhatott.
A drag eddig nem állította meg a hangot. Ezek közvetlen forrásbizonyítékok.
A telefonos seek nélküli visszaugrás oka ettől még nem igazolt. Emulator vagy
widget pass alapján ezt nem nevezzük javítottnak. A natív méréshez kizárólag
szintetikus PCM hang használható; audio, jegyzetszöveg, cím, útvonal nem kerül
trace-be. A memo alias sessionhez kötött numerikus címke.

## RED és implementációs döntések

Ubuntu/proot RED: `voice-red.log`, exit 1. Két valódi viselkedési hiba:
a track bal széle `81.0 → 95.3` logikai px a 9→10 perces címkeváltásnál;
playing drag alatt a natív pause hívás `0`, elvárt `1`. Az új session-revízió,
drag és waveform tesztek az implementáció hiánya miatt is RED-ek voltak.

A meglévő `VoiceCoordinator` 800 sor körüli egység: egy audio-életciklus
rögzítés/mentés/playback/cancellation műveleteinek koordinátora, widget vagy
platform/storage implementáció nélkül. A playback új külön állapotgazdába
szétvágása két egymásra váró lifecycle/OperationTracker tulajdonost hozna;
a V5 ezért itt bővíti a meglévő egyetlen tulajdonost. A renderer és a bounded
amplitude modell külön felelősségű fájl; következő természetes bontás az egész
playback életciklus külön koordinátora lenne, egyszerre a megfelelő porttal és
close/interruption szerződéssel, nem részleges duplikációval.

A `record 6.2.0` pinelt `onAmplitudeChanged(Duration)` ugyanazon recorder
`getAmplitude()` dBFS értékét pollolja; `stop/cancel/pause/dispose` leállítja a
plugin időzítőjét. A port 80 ms, a modell legfeljebb 32 mintás, 2.56 s ablakkal;
-50 dBFS alatt nincs új csík. Ez küszöb, nem telefonon végzett zajkalibráció.
A leálló session mintája és a teljes puffer azonnal törlődik; nincs adatbázis
vagy hangfájlformátum-változás.


## Szoftveres eredmények és mérési határ

- Teljes `test/voice` + három voice boundary + root V5 transition első
  cached-asset köre: **94 pass / 6 fail**, `voice-focused.log`, exit 1.
- A V5 coordinator összes új unit tesztje átment: pause/drop/ACK, native Future
  megelőzi a frame-et, régi rev kizárása, visszafelé seek, tap, cancel,
  timeout/hiba, memo-váltás a függő seek alatt, lifecycle és befejezés.
- A hosszú fájl címke-geometriája átment: 9,59,60,599,600,3599,3600,5999,6000 s
  minták mellett változatlan track/hitbox. A végső teszt a közös trace tényleges
  origin/width/fill koordinátáit is összeveti ezzel.
- Waveform csend→hang→csend, stop/restart, régi session, interruption és
  képernyő-notifier izoláció átment; 32 elem/80ms/2.56s ring teszt zöld.
  `voice-waveform.png` közvetlenül megnyitva: áttetsző háttér, jobbról belépő,
  különböző magasságú lila függőleges csíkok. Szintetikus komponenskép.
- Két valódi javítandó voice teszteltérés volt: elfogadott drag pointer-cancel
  esetén a pinelt Flutter `monodrag.dart` `onEnd`-et hívott (`45s` seek), illetve
  a formatter sortörése miatt túl szűk API source assertion. Az elsőt nyers
  `Listener.onPointerCancel` tulajdonosi latch + end kizárás javítja, a második
  assertion whitespace-toleráns API regex lett. Ezek végső ellenőrzését a root
  integrált körébe adtuk, nem nevezzük a korábbi sikertelen kört zöldnek.
- A többi négy hiba root-owned reflexió compile/lifecycle/cancel célpont;
  pontos jelentés rootnak átadva, azokba ez a stream nem írt.

Futtatási minta (Ubuntu/proot): `flutter test --no-pub --no-test-assets
--reporter expanded test/voice test/architecture/voice_boundary_test.dart
 test/architecture/voice_playback_boundary_test.dart
 test/architecture/voice_v5_boundary_test.dart
 test/reflection/reflection_v5_transition_test.dart`.
A `HAJNAL_CAPTURE_V5_VOICE=1` a waveform komponensképet kéri.

Két előző normál asset-futtatás nem adott teszteredményt: a verbose log szerint
az objective_c hook sikeresen cache-ből futott, majd a 367 MB meglévő
`unit_test_assets` wildcard assetgráfja kényszerített újrafeldolgozást.
Az elsőt megszakítottuk, a másodikat a jelzéseket figyelmen kívül hagyó saját
processz miatt SIGKILL-lel lezártuk. A `--no-test-assets` csak a meglevő bundle-t
használja újra; V5 nem hozott új Flutter assetet. Nincs cache-törlés vagy
függőségváltás. A friss teljes CI asset-építés/ellenőrzés a root átadási kapuja.
A megszakított `voice-recheck.log` sem elfogadási eredmény.

A frissített `integration_test/voice_playback_trace_test.dart` ugyanazzal a
90 s generált PCM fixture-rel egyszerű startot és játszó pointer-dropot mér,
majd 601 s generált fixture-rel 9:59→10:00 címkeváltást. Player/coordinator és
post-layout render metrika egyetlen `VoiceDiagnostics` monoton clock/sequence
sinkben van, explicit source-change/restart/backward-seek/completed resetekkel.
A script eredményjelzője a diagnosztikai sorok után kerül, így az eddigi awk
export nem vágja le őket. Ez a natív harness most nincs eszközön futtatva.

Nyitott fizikai próba: telefonos egyszerű start/drop, hallható hang vs natív
pozíció vs render pixel összevetése; hosszú memo címkéje, microphone dBFS
küszöb kalibráció, csend és életciklus Androidon/iOS-en. Az eredeti telefonos
seek nélküli visszaugrás oka továbbra is nyitott; sem widget-, sem emulatorpass
nem minősül ennek elfogadásának.

Root review után a source/voice váltás a pointer tulajdonost és cancel latch-et
is törli. A meglévő held A→B widgetteszt friss B drag-cancel ellenőrzéssel
bővült: nincs második seek, csak B eredeti playing állapota áll vissza, és
B session/source változatlan. A root integrált újrafuttatásába bekerült.


Végső review: új pointer nem vehet át preview-t, amíg az előző drag drop/cancel
sessiones handoffja a natív pause/seek ACK-ra vár. A track külön, session-váltáskor
törölt UI intent-tokenje lezárja ezt az ablakot; elutasított `beginSeekDrag`
esetén nincs preview és end→tap fallback. A paused tap→új elfogadott drag korábbi
működése megmarad. `voice_handoff_test.dart` hat kontrollja fedi az elutasított
begin, drop/cancel-pending és új memo/régi future eseteket; SDK-t a root futtatja.
A geometria-trace teszt async broadcast után második frame-et pumpál, a szigorú
koordináta-tolerancia nem nőtt.

A waveform korábbi feltétlen `repeat()` hívása üres recorder/silence mellett is
végtelen frame-eket kért. Most kizárólag valódi elfogadott mintán indul/restartol
egy véges 2.56 s repaint-ablak; csendben kifut és leáll, clear/stop azonnal stop.
A levels listener init/update/dispose útja kezelt, nincs képernyő-rebuild.
Új widgetkontroll: nulla amplitude és silence settle, élő minta mozgást kér,
majd véges ablak után idle, új minta újraindít, stop mindent leállít. A puffer
monoton idő szerinti kiürülését a determinisztikus pure levels teszt külön méri.

A cancel-handoff az elfogadott UI drag referenciáját a végéig megtartja, így
kontroll-eltávolítás/voice-csere alatt a meglévő abandon út letiltja a késői
resume-ot is; erre külön késleltetett pause melletti widgetkontroll készült.


Végső integráció: az összes voice unit/widget és handoff kontroll zöld a
széles körben; a teljes boundary újrapróba 83/83 PASS. A korábbi PARTIAL
megjegyzések a fenti történeti körök állapotai; a szoftveres V-01/03/04 DONE.
A natív candidate mérés BLOCKED: Actions 49267843252, Kotlin 2.0.21 Maven
HTTP429, assembleDebug exit1, 0 teszt. Nem indult új workflow/HUMAN build.
V-02 nem elfogadott mérés; V-05 telefonos ok továbbra is NOT DONE/nyitott.


Folytatás eredménye: a 49292651535 futásban az 1 natív teszt átment, de
az aszinkron debugPrint teardown előtt elvágta a trace-exportot (#77/108 sor).
A meglévő debugPrintDone kivárása után a 49294535230 futás **teljesen zöld**,
1/1 teszt és változatlan exportkapu, exact source 1383347547d9b94feb62482cfd45f02c10cebfb1.
A `native/trace.txt` 375 sora teljes; a rövid 90s start és játszó drop/ACK/resume,
a 601s 9:59→10:00 stabil geometria és a záró marker megvan. 35 live render-frame
azonos session/revízió/origin/width szerint szegmentálva: 0 negatív fill-end lépés.
V-02 DONE emulátorkontrollként; V-05 fizikai telefonos ok továbbra is nyitott.
Teljes preflight: 49292714090, hibamentes analyze, 1551/1551 teszt, codegen/v22 séma PASS.
