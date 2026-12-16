# Hajnal HUMAN 146 – közös átadás

2026-12-16. Túlélőcsomag 2 + Gyakorlás + Idővonal + Naptár, egyetlen normál
`lib/main.dart` HUMAN APK-ban. A két implementációs prompt teljes közös scope-ja.

- [Aláírt HUMAN 146 APK](https://github.com/elizerpist/hajnal/releases/download/hajnal-s0-c026391ee0cf/hajnal_S0_HUMAN_c026391ee0cf.apk)
- Teljes build commit: `c026391ee0cf125225169e94327dd96c9a5d00f7`
- APK SHA-256: `a444b52f7d01fc0d35137d8b16cde2406a10aa7fc1b64f14f6b302658346ff24`
- Méret: 430190678 bájt
- [Sikeres Actions-futás](https://github.com/elizerpist/hajnal/actions/runs/49808710971), attempt1
- Csomag: `hu.elizerpist.hajnal`; versionCode146 > HUMAN145
- Signer SHA-256: `1296390e645bae7bbaa571db0c7484472c8545d472be999d5bc64784f01f9383` – a helyben ellenőrzött HUMAN145 signerével egyezik
- Helyi teljes letöltés: `/storage/emulated/0/Download/fluvi/hajnal_S0_HUMAN_c026391ee0cf.apk`

## Megvalósítás és közös ellenőrzés

Túlélőcsomag 2: külön belépő és munkamenet a régi hétállomásos csomag mellett;
négyállomásos flow, saját négy SVG, közös teljes oldalas editor és globális
hárommódú fejléc. Az abszolút óra, draft, hang-owner és mentési ágak külön
ellenőrizve. A saját 03-as artwork mindhárom módban megmarad.

Gyakorlás: explicit kártyaválasztó, két válasz, elkülönített draftok és önálló
Gyakorlat-bejegyzés történeti snapshottal, saját címmel. Schema24 előrelépés
22/23-ról; törlési izoláció, atomikus wizard-kimenetek, hordozható SQLite és
jutalomregresszió tesztelve. Idővonal: típusos lista/naptári leképezés, közös
olvasó, átnevezés és pontos mentett ID editorútja. Naptár: belső sávnézet
eltávolítva, kör alakú kijelölés/today állapot, meglévő szűrés és események.

A pontos build-SHA HUMAN workflow-jában **1680/1680 teszt PASS**, statikus
elemzés hibamentes, codegen és schema24 egyezik. A teljes kapu a build előtt
lezárult. A korábbi `49802799694` futás pixeltesztnél, APK-építés előtt bukott.
A teszt bare AssetImage helyett a ténylegesen rajzolt ResizeImage provider
dekódolását várja; dekódolási hibánál elbukik. Pixelállítás, tolerancia és
negatív kontroll megmaradt; nincs skip. Helyben 15/15 célzott teszt PASS.

## Megőrzött natív bizonyíték

- [Zöld natív mérés](https://github.com/elizerpist/hajnal/actions/runs/49799295902)
- Valódi mért SHA: `ff773889c9dd7c3b68126899ad1a9aaccd05ebdd`
- [Forrásazonossági manifest](https://github.com/elizerpist/hajnal/releases/download/hajnal-s0-c026391ee0cf/native-source-identity.json)
- [Natív képek, videók és trace-ek](https://github.com/elizerpist/hajnal/releases/download/hajnal-s0-c026391ee0cf/native-evidence-ff773889c9dd.zip)

A manifest 15 production/mérési forrásterület git blob/tree-azonosságát
ellenőrzi, a transzitív tesztfixture-ekkel. A mért SHA óta csak három milestone
teszt és dokumentáció/bizonyíték változott. Nem állítunk új SHA-n végzett natív
mérést vagy APK-bájtazonosságot. Új natív/vizuális audit nem indult. A meglévő
mérésben mindkét Android navigációs profil, három IME-mód, megszakítás és
privacy PASS; 24 képpár és két dekódolható animációs videó. A saját alsó átmenet
folytonos; nyitott IME-nél a fekete rendszerfelület az Android billentyűzeté.

## Letöltés, biztonság és korlátok

A teljes helyi APK mérete/hash-e egyezik a workflow és a GitHub asset
metaadatával. A helyi apksigner/aapt ellenőrzi a signert, csomagot, verziót,
ARM64-et és beágyazott teljes build-SHA-t. `allowBackup=false`; a privacy
probe nincs a HUMAN manifestben. A capture-védelem változatlan. A publikált
APK-link bejelentkezés nélküli HTTP206 válasza, teljes mérete és ZIP-kezdete
egyezik a teljesen letöltött fájllal.

Ez csomag-/signer-/verzióalapú rátelepíthetőségi ellenőrzés. Fizikai Nothing
rátelepítés és natív iOS-futás nem történt; a telefonos elfogadást Gergely
végzi. Személyes adatot nem töröltünk, alkalmazást nem távolítottunk el.

Forráspromptok: `eaaefe4508f3235c34187b190db5d6067a11f280`
(Túlélőcsomag 2), `265aa3f663d133365d02c471a0489c0271172df3`
(Gyakorlás/Idővonal/Naptár). Részletes követelménymátrix:
`docs/implementation/TULELOCSOMAG_2_ATVETEL.md`. A lezáró dokumentációs
push nem módosítja a build-SHA-t és nem indít új APK-t.
