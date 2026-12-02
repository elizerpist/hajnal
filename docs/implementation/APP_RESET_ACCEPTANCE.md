# Teljes alkalmazásreset – architektúra és elfogadási lista

Alap: `13d7efbed22b13cf1409b8aca079a4ef15910630`, `origin/build/starter`; a diktálás külön `feat/voice-to-text` ágon marad. A 2026-12-02-i felhasználói megbízás a viselkedési forrás. Megnézett képi referenciák: `docs/references/source-of-truth/{logo,onboarding,designnkovetelmenyek,checkin_visszaeses_panik,haladas_naptar_stat,eszkozok_12lepes_naplo,sponzor_profil_beallitasok}.png`; kapcsolódó specifikáció: `docs/HAJNAL_FLUTTER_SPECIFIKACIO.md`, `docs/HAJNAL_RESZLETES_ALKALMAZASSPECIFIKACIO.md`; menü: `html-prototypes/app-shell/index.html` és `lib/features/dashboard/presentation/dashboard.dart`.

## Architektúrakártya

- Egyetlen reset-tulajdonos: alkalmazásszintű, widgetektől független koordinátor. A megerősített UI-szándék csak hozzá jut el; az időszak- és pánikműveletet nem hívja.
- Tartós állapot: adatbázison kívüli, mentésből kizárt privát resetjelző; egyetlen írási út a markeradapter. A retry és hidegindítás ugyanazt az idempotens törlési folyamatot folytatja.
- Régi állapot lezárása: UI eltávolítása, aktív műveletek lezárásának kivárása, felvételek/lejátszás, időzítők/figyelők és Drift-kapcsolat lezárása; csak ezután törölhető az adatbázis. Az új AppServices csak a törlés után nyílik meg, a jelző csak siker után törölhető.
- Adapterek: platformos marker; adatbázis- és privátfájl-adapter a meglévő gyökereken; secure storage adapter csak Hajnal PIN-azonosítókat töröl. Gyári assetek és rendszermentési konfiguráció változatlan.
- UI: meglévő `HajnalNavigationRow`, `HajnalStyle`, megerősítő dialógus; a widget csak a megerősített intentet továbbítja. Folyamat- és hibastátuszt a gyökér renderel.
- Függőségirány: UI → resetkoordinátor → határfelületek → platform-, fájl-, secure-storage adapterek; réteghatártesztek CI-be kerülnek.

## Önálló munkacsomagok

1. Platformos tartós marker, mentésből kizárva Androidon és iOS-en; külön platform- és adapterfájlok.
2. Dashboard navigáció, destruktív megerősítés és widgetteszt; csak callback-szerződés.
3. Koordinátor, lifecycle, lezárás, idempotens törlés, újrainicializálás és integráció; az alkalmazás gyökerének tulajdona.
4. Független lifecycle- és adatvesztési átvilágítás; integráció előtt visszajelzés, végül ponytail-review.

## Elfogadási lista

| ID | Forrás | Terület | Feltétel | Bizonyíték | Állapot |
| --- | --- | --- | --- | --- | --- |
| R01 | Felhasználói kérés 1 | Dashboard | Stílus alatt elválasztott reset sor, kért szövegek és destruktív gomb; Mégse/back/bezárás adatot őriz | `application_reset_widget_test.dart` | DONE |
| R02 | Kérés 1–2 | Gyökér, koordinátor | Egyetlen megerősített indítás; folyamatjelzés és retry; nincs második reset workflow | resetkoordinátor- és widgetteszt; gyökérvizsgálat | DONE |
| R03 | Kérés 2 | Marker platformadapter | Első törlés előtt tartós, privát, mentésből kizárt marker; hidegindítás DB és régi UI előtt folytat | marker és megszakítás unit/integrációs tesztek; natív forrásvizsgálat | DONE |
| R04 | Kérés 2 | AppServices, lifecycle | UI/callbackok lezárva, hang, mentések, figyelők és DB bezárás megvárva törlés előtt | vezérelt controller-, route-, artwork-, voice- és survival-tesztek | DONE |
| R05 | Kérés 2–3 | DB/fájl/secure adapter | SQLite és mellékfájlok, voice, staging, artwork, PIN törlése; hiányzó fájl siker; gyári asset és backup szabály sértetlen | `reset_data_test.dart`, `secure_reset_test.dart`, asset- és diffvizsgálat | DONE |
| R06 | Kérés 2–3 | Gyökér, onboarding | Friss szolgáltatások és welcome; megszakítás után idempotens újrapróbálás, hiba esetén retry, marker csak siker után törlődik | koordinátor, feltöltött DB, megszakítás és onboarding tesztek | DONE |
| R07 | Kérés 3 | Recovery/onboarding | Üres adatok, nulla nap ma; korábbi dátum meglévő számítás; nincs visszaesés/lezárt időszak | feltöltött DB- és naptári naptesztek | DONE |
| R08 | Kérés 3–4 | Artwork, voice, timeline | Gyári kép és új felvétel új reflexióban működik; diagnosztika és alap-funkció regressziómentes | gyári asset, DB-, voice-, timeline- és widgettesztek; Android natív integráció CI-ben | DONE |
| R09 | Structuring-apps | Rétegek | Új boundary suite zártan ellenőrzi függőségeket, workflow és állapottulajdont | teljes architecture suite | DONE |
| R10 | Kérés 4 | Teljes változtatás | Releváns helyi tesztek, analyze és ponytail-review | teljes és célzott tesztfutások, analízis, független review | DONE |

A kiadási kör az implementációs ellenőrzés után következik: egyszeri `build/starter` push, a pontos SHA HUMAN CI-futása, a kiadási képek ellenőrzése és az aláírt APK letöltése. A natív Android-integrációt a CI emulátora futtatja; helyi ADB-eszköz és iOS-eszköz/szimulátor nem áll rendelkezésre. A natív platformellenőrzés eredménye nem helyettesíthető a Dart-tesztek eredményével.

A `81fa7713e5306f83e82ac391337ebda5a854253b` első kiadási futása a Maven 429 hibája után az Android Kotlin-fordításon megállt: `Os.unlink` és `OsConstants.O_DIRECTORY` nem nyilvános Android SDK API. A kizárólag a markeradaptert érintő javítás `Os.remove` és `O_RDONLY` hívásokat használ; a könyvtár `fsync`-je megmarad. A régi és a javított hívásokat Kotlin 2.0.21 fordítóval és Android 36 SDK-val külön reprodukáltuk: az előbbi elbukik, az utóbbi fordul. A teljes Android APK-build és a natív emulátoros teszt a javított commit CI-futásában még ellenőrizendő.
