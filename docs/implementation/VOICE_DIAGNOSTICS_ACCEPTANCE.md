# Hangdiagnosztika: architektúra és elfogadás

Forrás: `9cda1a0e9a8c467ef900b8a711b8976d8b1716b0:docs/implementation/HAJNAL_HANGDIAGNOSZTIKA_PROMPT.md`, a mellette lévő `voice-diagnostics-reference.webp`; `VOICE_MEMOS_ACCEPTANCE.md`, a Flutter specifikáció 11.3 és a részletes specifikáció 31. képernyője; `docs/references/source-of-truth/eszkozok_12lepes_naplo.png`.

## Architektúra és terv

- A `VoiceCoordinator` az egyetlen rögzítési állapottulajdonos; a port típusos próba- és megszakítási jeleket ad. A platformadapter figyeli a natív állapotot a start előtt, és kizárólag megerősítésre jelez sikert. A megállítás érvényteleníti a függő próbát, nem várhatja a megerősítést.
- A meglévő `VoiceStore` a pending/ready és a tartós törlés egyetlen írási útja; régi adatok és meglévő helyreállítás megőrzendő. A sikertelen, meg nem erősített új próbát takarítani kell.
- A korlátos, csak memóriás eseménynapló megfigyelő; a felület immutábilis, redaktált pillanatképet jelenít meg és másol. Az audio, a lifecycle és a zár a közös tulajdonoshoz jelez; nincs új párhuzamos workflow vagy tokenforrás.
- Sorrend: boundary és reprodukáló tesztek; típusos indítás és versenyek; napló és képernyő; build flag; helyi regresszió, képi és Android/iOS bizonyíték; egy push és HUMAN kiadás. A részek közös állapotszerződésen dolgoznak, ezért párhuzamos szerkesztés helyett egymás után készülnek.

| ID | Forrás / kódterület | Elfogadás | Ellenőrzés | Állapot |
|---|---|---|---|---|
| HD1 | Prompt H1; platform, koordinátor | csak natív record megerősítéssel indul az óra; korai error/stop és timeout sikertelen, nincs ready | pluginforrás, regressziós és boundary teszt | DONE |
| HD2 | Prompt H2; lifecycle, appzár, platform | első stop-ok, próbaazonosító, késői események és idempotens versenykezelés; permission-dialog nem valódi háttér | versenytesztek sikeresek; fizikai A142 hiányzik | PARTIAL |
| HD3 | Prompt H3; platform, store, lista | lezárt fájl, stop eredmény, pozitív hossz és bájt; rövid érvényes hang <0:01; meglévő adatok védelme | sérült/0 ms/rövid fájl teszt; natív Android CI hátra van | PARTIAL |
| HD4 | Prompt panel és képernyőterv; voice UI | görgethető lap, események, állapot, bezárás és egyérintéses másolás, üresen tiltva | widgetteszt, helyi renderkép; Android CI-kép hátra van | PARTIAL |
| HD5 | Prompt napló/privacy; naplótulajdonos és adapter | korlátos, monoton, próbánkénti redaktált események, valós build/OS/modell/alkalmazásverzió; normál buildben ki | redakciós és boundary teszt, buildparancs; Android metadata CI-próba hátra van | PARTIAL |
| HD6 | Prompt ellenőrzés; UI és platform | tényleges gombsor, regresszió, offline hang és meglévő reflexió/idővonal; A142 mérés külön jelezve | teljes 263 tesztes Flutter-kör sikeres; Android CI és A142 mérés hátra van; iOS SDK nincs | PARTIAL |
| HD7 | Prompt HUMAN | egy push, pontos SHA CI, aláírás/frissítés, letöltött és publikált APK, gombsor | CI, aláírás/upgrade, SHA és nyilvános letöltés | NOT DONE |

## Diagnózisnapló

- H1 bizonyíték: a rögzített `record_android 1.5.2` `RecordThread.startRecording` `catch` ága `onFailure`-t küld, a `finally` hibánál is feloldja a start latch-et; `RecorderWrapper.start` ezután `success(null)` választ küld. A korábbi `_recording` zászló csak e Future után lett igaz. Tulajdonos: a közös platformadapter eseményeit a start előtt figyelő próbánkénti gate és a koordinátor. A konkrét A142 eseménysor nem áll rendelkezésre.
- H2 bizonyíték: a 46776331885 Android-emulátorképe a rögzítési pillanat helyén `Mentés…` állapotot mutat; önmagában nem bizonyítja az A142 okát. A plugin `AudioRecorder.assignAudioManagerSettings` `pause` esetén saját audio focus kérelmet ad, miközben az adapter `audio_session` útján már kért fókuszt. A tulajdonos a session marad, a pluginben `none` és a közös megszakításfigyelés használatos. A fizikai készüléken mért eseménysor még hiányzik.
- H3: a pozitív, 1 másodperc alatti fájl a korábbi lefelé kerekítés miatt 0:00-ként jelenhetett meg; az idő önmagában nem bizonyítja sem a minta, sem a készülék hibáját. A lezárt fájl olvasható hosszát és legalább egy nem üres audio packet jelenlétét a platformadapter ellenőrzi. A csend vagy alacsony hangerő önmagában nem hiba; plugin-, mintavétel- és rögzítőmotor-váltás nem történt.
- iOS forrásvizsgálat: a rögzített `record_ios 1.2.1` fájlrögzítője az `AVAudioRecorder.record()` logikai eredményét figyelmen kívül hagyva is `onRecord` eseményt küldött, a váratlan leállást pedig nem továbbította. Az azonos verzió vendorizált, licenccel és indoklással ellátott célzott javítása csak igaz és `isRecording` állapot mellett küldi az indulási eseményt, és a váratlan stop/encoderhiba külön jelét is továbbítja. iOS SDK és fizikai eszköz nélkül a fordítás és a készülékviselkedés nincs igazolva.
