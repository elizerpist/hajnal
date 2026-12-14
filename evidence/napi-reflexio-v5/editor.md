# V5 közös editor / IME bizonyíték

Forrás: `docs/implementation/HAJNAL_NAPI_REFLEXIO_V5_JAVITAS_PROMPT.md` 3–4,
`NAPI_REFLEXIO_V5_ATVETEL.md` architektúrakártya és V5-03/04;
Flutter specifikáció §§2,10,14,16; részletes specifikáció §§7,12,15,20,25.
V4 `NAPI_REFLEXIO_V4_ATVETEL.md` és `test/editor/` ellenőrzése.

## Tulajdon és szerződés

Egyetlen átmenetkövető: `core/editor/presentation/ime_transition.dart`.
Csak valódi logikai inset mintákból vezet irányt/fázist/progresst, nincs timer
vagy saját animációóra. A fizikai Android streamet a meglévő host egyszer
osztja a View DPR-rel; `null` visszaadja a Flutter ablakinset tulajdonjogát.
iOS-en a valódi Flutter ablakmetrika marad az input.

Publikus olvasási felület: `HajnalImeVisibility.transitionOf(context)`:
`phase` (`HajnalImePhase.closed/opening/open/closing`), `inset`, `progress`,
`active`; a korábbi `of()` és `insetOf()` megmarad.

Az első ismeretlen iOS nyitási végpont nem következtethető egy köztes
mintából. Amíg nincs mért végpont vagy Androidon párhuzamos Flutter célmetrika vagy iOS-en UIKit DID completion,
a normalizált progress 0; a geometriát minden fogyasztó a valódi insetből
vezeti. Metrikaminták közötti csend nem végpont: sem extra frame, sem időzítő
nem állít nyitott fázist vagy új nyitott magasságot. Natív null végjel vagy
a már nyitott billentyűzet kezdeti ablakmetrikája ad ismert végpontot. A következő nyitás és minden zárás/
visszafordítás az előző mért nyitott magasságot használja. Az első iOS átmenet
natív frame-sűrűsége fizikailag nem igazolt; natív animációs kiegészítés csak
ilyen mérés alapján indokolt.

A Quill, a host child, rail és scroll ágai végig ugyanott maradnak. A
keyboard-only rail utolsó 52 logikai pixelén a rail térfoglalása folytonosan
csökken, a teljes rail a host ClipRect alá fut ki. A safe-area külön a child
zárt térköze, nem a rail pozíciójának minimuma. A rejtett rail nem fogad
pointert/fókuszt és kizárt a szemantikai fából. A paletta záráskor törlődik,
nem marad a következő nyitásra; a compact/non-keyboard fogyasztók megtartják
meglévő viselkedésüket.

## Elfogadás

| ID | Forrás | Kód | Feltétel | Igazolás | Állapot |
|---|---|---|---|---|---|
| E-01 | V5 3–4 | transition model/host | közös, visszafordítható, valódi minta/DPR tulajdon | domain + boundary + geometry test | DONE |
| E-02 | V5 3–4 | host/rail | stabil child/Quill/rail, safe area alá kifutás | intermediate geometry + V4 editor regresszió | DONE |
| E-03 | V5 3–4 | host/rail | nincs rejtett pointer/fókusz/szemantika; paletta megmaradó működése | widget + boundary | DONE |
| E-04 | átadás | platform | valódi Android/iPhone smooth mozgás | fizikai ellenőrzés hiányzik | NOT DONE |

RED: Python strukturális assert megbukott a régi `if (showRail)` rail-remount
ágon. A widget RED/GREEN és a célzott regressziós eredmény lent frissítendő.

Célzott proot eredmény: a teljes `test/editor` és az editor boundary együtt
40 PASS / 1 FAIL. A kudarc az új geometriai teszt SemanticsHandle
felszabadításának tesztvégi sorrendje, minden mozgás-/kijelölés-/pointer- és
szemantika-assert átment. Javítás: explicit `semantics.dispose()` a teszttörzs
végén (a meglévő rail-tesztek mintájára). Újrafuttatás a gyökér integrációs
SDK-sávjában szükséges. A korábbi kompakt rail, paletta, formázás, kurzor,
nagy betű és Android inset regressziók átmentek.

Méret: a meglévő `hajnal_editor.dart` 843 → 900 feletti sor: a közös Quill-adapter,
viewport és privát formázórail egy könyvtárban marad, mert ugyanazt a privát
Quill-controllert használja. Az új átmenetkövető külön, tiszta UI-állapotfájl;
nincs storage/network/domain workflow a hostban. Következő valódi
felelősséghatár a Quill adapter/controller és a rail presentation szétválasztása,
ha a közös editor következő módosítása ezt igényli; V5 nem nyit új feature-
implementációt és nem másolja a mechanizmust.

Review-fix: a korábbi postFrame végpontkövetkeztetés eltávolítva. Nyitott240 →
záródó120 → több változatlan pump/controller rebuild végig closing/.5;
visszafordítás180 = opening/.75. Az ismeretlen első, csak Flutter-metrikás
nyitás progress0 marad, amíg nincs valós végpontadat; a geometria változatlanul
valódi insetet használ. Ehhez külön domain/presentation tracker és widget
regresszió készült; újrafuttatást a gyökér végzi.

## iOS végpontmetadata – kiegészített végrehajtási terv

A review feltárta: normál route 0-ról nyitva a Flutter-metrika önmagában nem
jelöl terminális állapotot. A teljes fázis/progress szerződéshez a meglévő
`ime_insets` EventChannel iOS-en kizárólag UIKit DID completion jelet kap;
a geometria továbbra is csak a Flutter valódi ablakmetrikája. Ez nem új
natív animációs motor vagy szintetikus időzítő.

Tulajdon: `AppDelegate.swift` külön privát `HajnalImeCompletionStream`
adapter → meglévő `core/platform/ime_insets.dart` → EditorHost tracker.
A SceneDelegate/live takaró, lock/unlock, backup és többi channel érintetlen.
A stream handler csak feliratkozás közben tart notification observereket;
onCancel és deinit eltávolítja őket, és a generációellenőrzés kizárja a már
sorban álló, régi feliratkozásból származó callbacket.

Sorrend: UIKit DID értesítés főszálon → `.main` observer → egyszeri
`DispatchQueue.main.async` a jelenlegi notification-dispatch után → sikeres
`nil` esemény ugyanazon meglévő EventChannelen. Nincs időzített várakozás,
képkockaszintetizálás, frame-koordináta-konverzió vagy saját display link.
A pinned FlutterViewController a WILL értesítésekből már maga vezeti a
valódi ablakmetrikát. Ez a sorrend forrásból ellenőrzött; a valódi készülék
értesítés/metrika képkockasorrendjét továbbra is fizikai teszt igazolja.

Hivatalos források (2026-12-14):

- [Apple keyboardDidShowNotification](https://developer.apple.com/documentation/uikit/uiresponder/keyboarddidshownotification): megjelenítés után, main actor.
- [Apple keyboardDidChangeFrameNotification](https://developer.apple.com/documentation/uikit/uiresponder/keyboarddidchangeframenotification): frame-változás után, main actor.
- [Apple keyboardDidHideNotification](https://developer.apple.com/documentation/uikit/uiresponder/keyboarddidhidenotification): elrejtés után, main actor.
- [Apple NotificationCenter observer](https://developer.apple.com/documentation/foundation/notificationcenter/addobserver(forname:object:queue:using:)): queue és explicit observer-felszabadítás.
- [FlutterStreamHandler](https://api.flutter.dev/ios-embedder/protocol_flutter_stream_handler-p.html): feliratkozás/lemondás, `nil` sikeres esemény és külön end-of-stream marker.

| ID | Forrás | Kód | Feltétel | Igazolás | Állapot |
|---|---|---|---|---|---|
| E-05 | V5 3–4/review | AppDelegate/platform adapter | valódi iOS DID végjel, ugyanazon channel, nincs szimulált geometria | boundary + hivatalos API + widget endpoint teszt | DONE |
| E-06 | stream lifecycle | iOS adapter | csak subscriber mellett observer; cancel/deinit és stale generation cleanup | strukturális boundary + forrásellenőrzés | DONE |

RED: Python assert megbukott, mert nincs iOS completion stream a régi
AppDelegate-ben. További lépések: privát handler bekötése meglévő engine
regisztrációnál, egyetlen Dart-hívó átnevezése, `0 → metrics240 → null`
widget kontroll, majd closing120 extra frame / reverse180 regresszió.
Natív iOS fordítást ezen Linux/Android gépen nem lehet igazolni; az iOS
SDK/telefonos ellenőrzés külön platformbizonyíték marad.

Implementáció után a strukturális GREEN ellenőrizte a három DID observert,
a main-queue átadást, a feliratkozási/motion generációőrt és a cleanupot.
A WILL értesítések kizárólag egy már sorban álló, régebbi DID érvénytelenítésére
növelnek revíziót; nem küldenek insetet vagy animációs adatot. A lokális
keyboard flag szűri a másik alkalmazáshoz tartozó eseményt.
`platformImeInsets()` az Android/iOS közös adaptere, egyetlen hívóval a
main.dart-ban. A SceneDelegate és a meglevő lock/backup csatornák diff nélkül
maradtak. Xcode/iOS SDK és `swiftc` itt nem áll rendelkezésre.

A korábbi „első iOS végpont hiányzik” megállapítást ez az explicit UIKit
completion-bekötés váltja fel: a pontosságot az új `UIKit completion settles
real Flutter metrics and preserves close reversal` widgetteszt ellenőrzi a
Dart-szerződésen; a natív fordítás és fizikai képkockasorrend külön marad.

Végső helyi integráció: az összes editor/IME/endpoint widgetkontroll zöld; az E-05/06 DONE szoftveres szerződés, nem iOS build vagy készülékmérés. Fizikai E-04 továbbra is NOT DONE.
