# Független végső kód- és szerződésreview

What this change does: A kártyaelrendezés a vesztes jelölteknél csak hit téglalapot készít, a part helyi clip eredménye újrahasznosul. Az állomáskeresés exact találat hiányában korlátos, kompatibilis fallbacket választ; külön kézi, aláírt HUMAN candidate út készül.

## Must fix

1. **A tap→draw másik frame idejét kaphatja** (`lib/features/milestones/application/board_diagnostics.dart:469`).
   - **Mi ez:** A `submittedFrame` a megfelelő világ-, kamera- és szerkesztési revízióhoz tartozó tényleges állomásrajzot keresi, majd a `paint_counts` időbélyegéből számítja a tap→draw értéket.
   - **Hiba:** Az első, saját művelet sorai közötti `paint_counts` keresés nem ellenőrzi a három revíziót vagy az időrendet; csak a második, másik előkészítési műveletre vonatkozó ág szűr revízióra. Ha egy művelet közben egy korábbi köztes frame már festett, majd a keresett állomás egy későbbi, más előkészítési művelethez kötött frame-ben jelenik meg, a korábbi festés `draw_us` ideje kerülhet az új rajz mellé. Ez a §3 szerinti nyers, tényleges tap→draw mérést meghamisítja.
   - **Javítás:** Mindkét forrásban csak a három revízióban egyező, az alkalmazott/publikált állapot után készült festést válasszuk, vagy közvetlenül a beküldött frame saját festési időbélyegét adjuk át. Hiányzó megfelelő pár esetén maradjon null; készüljön célzott regresszió köztes festéssel és más előkészítési művelettel.
   - **Következmény:** A telefonos késés helye és a jelölt tényleges megjelenési ideje hibásan értelmezhető; a felhasználó egy korábbi, akár placeholder frame idejét láthatja.

Verdict: fix 1 first.

Not checked: Flutter/Dart CLI-t vagy tesztet nem futtattam, online műveletet nem végeztem. A C célzott próbák és a teljes teszt/analyze/architecture/pixel/oracle/timeline, végleges SHA-ra futó pre-build CI, signed HUMAN artifact és felhasználói telefonos ellenőrzés külön kapuk; az előző részjelentések eredményeit nem tekintettem friss teljes körű bizonyítéknak. A review az elfogadott promptot, követelményjegyzéket, változtatásokat és a kapcsolódó elhelyezési, cache, diagnosztikai és workflow kódot vette alapul; fizikai teljesítménygyorsulást nem állapít meg.

## Utóellenőrzés – az 1. megállapítás lezárva

A módosított `submittedFrame` a saját és az előkészítő művelet festési sorait együtt vizsgálja, mindhárom revíziót egyezteti, a nyers rajz idejét a publikálás és a paint callback közé korlátozza, és a legutóbbi érvényes nyers időt választja. Megfelelő sor hiányában nem ad `draw_us` értéket. A painter ugyanannak a frame-nek a paint statisztikai callbackjét a draw callback előtt ütemezi. A korábbi konkrét téves revíziós/időrendi párosítás így megszűnik.

A célzott regresszió mindkét műveleti tulajdonost, hibás és hiányzó revíziókat, publikálás előtti rajzot, hiányzó érvényes párt és a két forrás közötti választást lefedi. A rendelkezésre bocsátott RED napló 2 siker / 4 várt hiba eredményt, a GREEN napló a hat párosítási és hat korábbi diagnosztikai teszt sikerét mutatja. A teljes GREEN batch 15 siker / 1 hiba: a külön fullscreen, 1,8-as szövegméretű méretválasztó túlcsordulása. Annak későbbi javítását és a futó próbáját ez az utóellenőrzés nem értékelte.

Verdict: az 1. megállapítás lezárva; a vizsgált időbélyeg-változásban nincs további konkrét megállapítás. A teljes CI, appkontroll, artifact és telefonos ellenőrzés továbbra is függő kapu. Saját CLI-t vagy tesztet nem futtattam.
