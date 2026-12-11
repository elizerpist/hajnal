# Hajnal Ösvény — Fordított Obszervatórium, Csillagvonat és jutalomgalériák

## Cél és bázis

Kösd be a mellékelt artworköt a Hajnal térképébe. Az artwork előkészítésének pontos bázisa a v132 `7abf7b539aa780f7d4fe6aeba42accdbf032fa0e`; a design ág nem alkalmazásimplementáció. A starterben megadott pontos design commitból használd az új fájlokat. Ha a végrehajtási ág előrébb járt, őrizd meg az újabb munkát; szükség esetén vedd át a két design commitot változatlan assetútvonalakkal. A szüneteltetett laghibát ne nyisd újra, és ne módosíts renderert, artwork kapcsolót, adatbázissémát vagy jutalomütemezést.

**Artwork szerződés:** [HAJNAL_CSILLAG_ALLOMAS_ASSET_INDEX.json](HAJNAL_CSILLAG_ALLOMAS_ASSET_INDEX.json) tartalmazza a két paletta additív sprite/állomás/első-kártya rekordjait és mind a 12 új médiumot, teljes kép + külön kártya útvonallal. Az index átadási adat; ne legyen új runtime adatgazda. Ne írd felül az eredeti artworköt. A két új állomás ugyanazt a topológiát használja Régi és Alkony módban; külön ground, prop és méretfüggő preview készült. A statikus előnézet nem azonos a végleges runtime renderer képernyőképével.

## 1. Két új állomás, méretválasztóval

- `forditott_obszervatorium` / Fordított Obszervatórium: lefelé fordított rézkupola és csillagos hegyi tó, nagyobb lapokon égi műszerállvány.
- `csillagvonat` / Csillagvonat: réz mozdony és fénycsóva, nagyobb lapokon külön lámpás állomásépület. Ez **önálló állomás**, nem az Obszervatórium negyedik képe.
- Mindkettő 1×1, 2×2, 3×3. A meglévő négykapus reward-állomás mintáját kövesd (`allowedSizes=[1,2,3]`, `entrances=15`, egyébként a meglévő station deployment konvenció). A gate pontot, az earth felületet, az isolatedLand maszkot és az artwork folytatási profilját ne találd ki újra: az indexben lévő méret-specifikus sorokat használd. A csatlakozás ugyanazt a domainrácsot használja, mint a többi állomás.
- A meglévő állomássínen legyenek elérhetők, ugyanazzal a méretválasztóval és placement flow-val. A normál jutalomütemezést és az eddigi sorrendet ne írd át; a két új állomást a jelenlegi támogatott állomásválasztó/preview flow útján add hozzá. Ne ígérj most új naptári mérföldkövet vagy automatikus kiosztást.
- Az Alkony composition map-be az index basename-jai alapján add hozzá a hat `source/art/viewBox` rekordot a meglévő sémában. Ld. a Viharkertész négykapus mintát. Az új filestruktúra már a meglévő pubspec könyvtárakon belül van; csak ha ténylegesen hiányzik egy útvonal, bővíts. Frissítsd a releváns manifestet és az exact template archive/fingerprint pipeline-t a `scripts/generate_forest_templates.sh` és `scripts/check_forest_templates.py` szerződése szerint. Ne vedd ki a parity gate-et; a régi sablonok és mentések maradjanak használhatók.

## 2. Öt háromképes állomásgaléria

1. **Fordított Obszervatórium:** Szaturnusz a tóban; Hold a műszerasztalon; A tó másik oldala.
2. **Csillagvonat:** Tükörvonat; Éjszakai kalauz; Az utolsó jegy.
3. **Kertmozi:** az eredeti `rambo_panda` marad az első és a mozivászon eredeti médiája; mellé Dzsungelrádió és Az utolsó vetítés.
4. **Holdstég:** eredeti `holdsteg_nagy_fogas` elsőként; Holdjavító és A hold árnyéka.
5. **Fényszövő:** eredeti `fenyszovo_aurora` elsőként; A fény visszabontása és A híd, amit még szőnek.

- A `MilestoneDefinition.media`, `stationDefinitions` és a működő háromképes állomások (pl. Vámpírkastély/Viharkertész) mintája a referencia. Minden új jutalom dedikált, változatlan kulccsal és saját PNG kártyával nyíljon meg; a `reward_image_sizes.dart` vagy a generálásának forrása a tényleges IHDR méretet kapja. Ne használj teljes felbontású jutalomképet kártya helyett.
- Úttal elérhetetlen állomás kártyája szürke és nem nyitható; az elérhető jutalom színes és a megfelelő kulcsú képre nyit. Mindháromnak önálló kártyaazonossága, találati felülete és hozzáférhetőségi címkéje legyen a már működő minta szerint. Kertmozi meglévő vászna külön megmarad, ne pörgesse automatikusan a három képet. Teljes képernyőn ugyanazt a keret nélküli crop viselkedést tartsd meg; ne tegyél feliratot a képre.
- Régi mentés: az eredeti jutalomkulcs, megnyitottság és készlet ne vesszen el. Az új médiumokra a meglévő háromképes állomás egyszeri elérhetőségi/jutalom-szabálya vonatkozzon. Teszteld a már összekötött és még nem összekötött régi példányt; ne duplázd a régi grantot, ne kérj resetet, ne hozd elő újra az eredeti jutalomértesítést csak appfrissítés miatt. Ha a már összekötött régi állomásoknál nincs érvényes meglévő, idempotens minta, jelöld meg a pontos átadási döntést; ne írj globális migrációt találgatásból.

## 3. Záróellenőrzés és átadás

- Forrás- és asset-ellenőrzés: minden új fájl dekódol, mindkét témában helyes viewBox és referencia, a template check átmegy. Bizonyítsd a két új állomás mindhárom méretének kiválasztását és lerakását, az utak/kapuk szimmetriáját nem csak térképközépen, és az öt galéria egyedi kulcsait, hozzáférhetőségét, zárt→nyitott állapotát.
- Appképi ellenőrzés: valós lerakott állomás szomszédos úttal vagy állomással legalább Régi/Alkony és 2D/3D kontrollban. Ne legyen 1 px vízrés száraz csatlakozásnál, lelógó út, kétféle talajfolt vagy elveszett hit target. A külső sziklás part és a közös világkoordinátás fű maradjon a rendereré. Kis miniatűrön is felismerhető kupola/mozdony; a dekoráció ne kerüljön a négy kapu útjába.
- Ne dekódolj egyszerre 12 teljes jutalomképet. Terhelt pályán ellenőrizd a kártya- és láthatósági regressziót a meglévő kontrollokkal. Sem teljesítményjavulást, sem telefonos elfogadást ne állíts pusztán szoftveres tesztből.
- Commitold az implementációt és a közös mérnöki journal rövid új bejegyzését az ellenőrzési eredményekkel. Ha a felhasználó APK-t is kér, eredeti kapuk megkerülése nélkül előbb source/schema/regresszió és journal, majd egyetlen aláírt, rátelepíthető HUMAN. Utána csak letöltés, signer/package/versionCode és APK SHA-256 ellenőrzése; add át a linket, build SHA-t és journal-linket. Fizikai elfogadás: USER ONLY.
