# Reflexió lapozás és Android visszaállítás — terv és átvétel

Alap: `feat/hajnal-napi-reflexio-v2` 4c0235e0cbf6a1211e9ef9ca639b99cdd28f487a (app: 5387bcb48b7d8f0d941b2d12cbaec375441365e0). Forrás: felhasználó 2026-12-13-i teljes feladatleírása. A v20 séma és tartós hangmemócím megőrzendő. Nem használunk személyes mentést.

## Architektúrakártya

A reflexió adatainak és véglegesítésének egyetlen tulajdonosa a meglévő ReflectionController → ReflectionStore → ReflectionRepository út; a hangmemóé a meglévő VoiceCoordinator → VoiceStore út. A lapozás csupán UI-szándék, az aktuális lépés tulajdonosa a controller. A draft flush, rögzítési és mentési őr megmarad. A keretrendszer gesztusfelismerőjét, meglévő szerkesztőt, vertikális scrollt és témát használjuk. Az Android-mentés tulajdonosa az alkalmazás manifestje és két Android XML-szabálya; a kézi import/export ettől független. Sémamódosítás vagy induláskori adattörlés tilos.

Kivizsgálás: aktív gyakorlat nélkül a controller maximuma 1, a UI nem építi a harmadik lapot; ez reprodukálható üresállapot-zsákutca. Reprodukált adatútvonal: ha az aktív időszak mai, még be nem fejezett piszkozata aktív gyakorlat nélkül jött létre, a később aktivált gyakorlat újranyitáskor kimarad (SQLite-teszten null snapshot). Az első hozzárendelés csak a mai üres pillanatképre történhet; lezárt időszakhoz tartozó, korábbi, befejezett vagy meglévő pillanatképes reflexió változatlan. Az eleve aktív gyakorlatos telefonos tünet pontos oka ettől külön vizsgálandó. A régi backup manifest és XML-ek engedélyezik az alkalmazásadatok egy részét.

## Végrehajtási terv és fájltulajdon

- R: a reflexió controller/képernyő és reflexió widgettesztek egységes, megőrző lapozási megoldása; aktív/nélküli gyakorlat, gesztusok és CTA. Határtesztek bővítése; vizuális koncepció változatlan.
- A: kizárólag Android manifest, backup XML-ek és backup-konfigurációs teszt; vizsgálja a valódi Android Google-backup/rátelepítési szintetikus ellenőrzés szabályos lehetőségeit és írjon reprodukálható tervet. Ne nyúljon más agent fájljaihoz, személyes adathoz, jóváhagyott workflow/build kapuhoz.
- I: gyökér integrál, régi reflexiós teszteket az új viselkedésre frissít, célzott és boundary tesztet futtat, Android bizonyítékot megszerzi ahol lehetséges, checklist/journal, commit/push és egy jóváhagyott HUMAN APK. Egyetlen SDK-művelet egyszerre, csak gyökér futtat Fluttert.
- A két munkacsoport fájltulajdona elkülönített, közös állapotuk a git ág; integráció és végső ellenőrzés a gyökéré. A tényleges Android-felhőmentéses uninstall próba csak elszigetelt emulátoron/eszközön, szintetikus adatokkal végezhető; forrás/widget teszt nem annak bizonyítéka.

## Elfogadási checklist

| ID | Forrás / kódterület | Feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|
| SW-01 | user / felső jelző | három állapotcsík, tap és semantics gombművelet nélkül | widget + szemantika | DONE |
| SW-02 | user / lapozás | vízszintes irányonként egy lépés; vertikális scroll, kijelölés és editor eszközök működnek | widget gesztus- és interakcióteszt | DONE |
| SW-03 | user / controller | mentés/felvétel őr, dátum/draft/memó megőrzés; lapozás nem finish/history/jutalom | controller + SQLite session | DONE |
| SW-04 | user / Gyakorlat | aktív gyakorlat 2→3 swipe és CTA, látható tartalom/válasz/Befejezés; 3→2→3 válasz marad | célzott widget | DONE |
| SW-05 | user / üres Gyakorlat | nincs aktív tartalom esetén „Nincs aktív gyakorlatod.” és befejezés; nincs mintagyakorlat | widget + adat | DONE |
| SW-10 | user / később aktivált gyakorlat | az aktív időszak mai befejezetlen üres snapshotú piszkozata újranyitáskor megkapja az aktív gyakorlatot, a többi történeti snapshot nem változik | SQLite-reprodukció és megőrzési teszt | DONE |
| SW-06 | user / Android konfiguráció | allowBackup false és cloud, transfer, legacy kizárás; kézi export/import, PIN/biometria és v20 változatlan | konfigurációs + boundary teszt és diff | DONE |
| SW-07 | user / Android életciklus | aktív zár + szintetikus adat: bekapcsolt Google-mentés, uninstall/reinstall tiszta onboarding; külön install-r adatok/zár megmarad | valódi Android eszköz/emulátor, részletes bizonyíték | BLOCKED |
| SW-08 | user / release | célzott teszt, commit/push, egy aláírt telepíthető HUMAN APK, letöltött hash/SHA/link | futás és letöltött fájl ellenőrzése | DONE |
| SW-09 | AGENTS / architektúra | meglévő állapottulajdon és gesture-központosítás, tiltott függőségek, egyetlen írási út | célzott és teljes CI architektúrahatár-tesztek zöldek | DONE |

A célzott Ubuntu/proot futás 43 tesztje és a két további, valódi SQLite–controller–képernyő integrációs widgetteszt sikerült; a célzott statikus elemzés hibamentes. SW-07: nincs csatlakoztatott eszköz vagy elkülönített, Google-fiókkal és tényleges Google-mentési transzporttal beállított emulátor. A manifest/XML forrásteszt nem tényleges Android-restore és nem igazolja az install-r adatmegőrzést. A szintetikus Android-próbához ilyen elkülönített környezet és a korábbi verzióval készített, zárolt próbamentés kell; személyes adatra nincs szükség.

A teljes CI első jelöltje: [49121049456](https://github.com/elizerpist/hajnal/actions/runs/49121049456), `7620e198f2458acc4530ad7e36305074f5339720`: 1440 sikeres teszt, egy bukás a `test/voice/voice_widget_test.dart:436` sorban, mert a régi `Mentés` felirat helyett már `Mentés és tovább` szerepel. A felvétel közbeni gombtiltás ellenőrzése megmarad. Az aláírás nem indult, a foglalt SHA-t nem használjuk újra.

A javított hangmemós és átnevezési célzott kör 15 tesztje Ubuntu/proot környezetben sikerült.

A végső HUMAN-forráscommit `699a88126d48b0a52a2efaea4e19285d742a4a72`; a [49122868938 workflow](https://github.com/elizerpist/hajnal/actions/runs/49122868938) teljes ellenőrzése, aláírása és stagingje sikerült. A ténylegesen letöltött `hajnal_S0_HUMAN_699a88126d48.apk` SHA-256 értéke `dc0d68d432d8f5a76183fa3144208285ad9f07de8bc2b5a1f6b027ef33baac08`. Az APK v2 aláírása érvényes, az aláíró SHA-256 `1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383`, a csomag `hu.elizerpist.hajnal`, versionCode 141; a manifestben a pontos build SHA és `allowBackup=false` szerepel. A helyi APK: `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_699a88126d48.apk`. A Google-felhős eltávolítás/újratelepítés és a külön install-r eszközpróba továbbra is BLOCKED.
