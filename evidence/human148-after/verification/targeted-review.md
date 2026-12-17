# P1/G1 célzott, csak olvasó review

A változás a V2 meglévő közös írófelületének teljes görgetőterületét kapcsolja az egyetlen swipe-felismerőhöz, külön védi az inputokat, és azonnali elmozdulást/pending jelzést ad. A gyakorlatkezelőben a 48-as Play/Pause a felső sarokmenü mellé került, a historyval közös `compactActionGap` tokennel.

**Nyitott, konkrét produkciós blokkoló hibát nem találtam.**

Ellenőrzött tulajdonosi és gesztusút:
- A `_swiping` zár az első await előtt bekapcsol. Ugyanaz a zár a második swipe-ot, a navigációt, a visszalépést és a fő műveletgombokat is kizárja; a döntési dialog alatt is él.
- A meglévő `moveV2` → `_navigateTo` út változatlanul megvárja az aktuális piszkozat flushát és a következő session mentését, és csak siker után cseréli `_session`-t. A sikertelen mentés visszaütemezi a korábbi állapotot. Nem került optimista állapotcsere vagy eldobott await a felületbe.
- A kitöltött írás előre swipe-ja ugyanazon Mentés/Kihagyás döntésre jut. Az üres írás a meglévő biztonságos skip útvonalat használja. Az értékelési ág továbbra sem lép a kapcsolódáshoz explicit válasz nélkül. Az editor-only mód eleve nem kap swipe-felületet.
- A szöveg és cím mélyebb inputvédelmet kap; a memókon belüli tényleges `VoiceSeekTrack` saját, még mélyebb vízszintes recognizere megtartja a scrubot. A szerkesztősín a `HajnalEditorHost` testvérága, kívül van a `wrapScroll` által becsomagolt területen. Az IME-t és a caret állapotát kezelő tulajdonosok nem változtak.
- A gyakorlatkártyák activate/pause útja változatlan `PracticeController` művelet. A selectionMode továbbra sem rajzol műveletgombokat; a sorrend és a kiválasztási callback nem változott. A két akció külön 48×48-as cél, valódi közös tokennel; a cím megmarad szemantikai szövegként vizuális ellipszis esetén is.
- A közös menü új `icon` paramétere opcionális; minden korábbi hívó ugyanazt a more_vert alapikont kapja.

A review közben jelzett tesztproblémát a root már korrigálta: a közvetlen `startGesture` után két elmozdulás kell ahhoz, hogy a drag felismerése után tényleges update is történjen, és a feedback-állítás ne csak a gesztusküszöböt vizsgálja. A fájl most 30+120-as mozgást tartalmaz. Ez nem nyitott finding.

A meglévő V2 tesztek külön őrzik a döntési dialogot, az értékelés explicit jellegét, a csak koppintásra történő tárcsázást, az IME/caret/composing állapotot és a railt. Az új swipe-teszt blokkolt store mellett ellenőrzi az azonnali feedbacket, az egyszeri sessionmentést, a formázott piszkozat és a pontos hang-owner megmaradását; a kompakt-akció teszt az aktív/inaktív működést és a sorrendet.

Verdikt: a célzott kódreview alapján átadható a közös ellenőrzésnek.

Nem futtattam SDK-t, widgettesztet, képrögzítést vagy fizikai IME/scrub ellenőrzést. A reporton kívül fájlt nem írtam; a runtime elfogadást a root közös proot köre és a későbbi telefonos használat bizonyíthatja.
