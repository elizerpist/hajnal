# Alkony III – követelmények és architektúra

Alap: `65fcda426720dde4bceabeb21dd28f748b9319fe`, `feat/alkony-iii`, kezdetben tiszta új `.worktrees/alkony-iii` munkafa. A többi munkafa és helyi bizonyíték változatlan.
Forrás: a felhasználó aktuális megbízása és `docs/implementation/merfoldkovek/HAJNAL_ALKONY_III_TALAJ_ES_LAG_PROMPT.md` teljes A/B/átadás része. Elolvasva a teljes vizsgálati journal, AGENTS.md, Flutter-specifikáció és részletes specifikáció; vizuális referenciák: `docs/references/source-of-truth/haladas_naptar_stat.png`, `dusk/materials/composition_map.json`, mindkét WebP, a friss telefonos képek. Személyes telefonos képet/adatot nem commitolunk.

## Architektúrakártya

- Tartós állapot és egyetlen írási út: WaterBoardRepository SQLite-tranzakció; vezérlés WaterController. Nem változik séma, mentés, szabály, készlet vagy kamera/hit-test.
- Átmeneti felületi állapot: meglévő controller/page. Mérési állapot: kizárólag BoardDiagnostics; kézzel indított legfeljebb 20 mp, tétlenül néma.
- Renderforrások tulajdonosa: ForestPictureCatalog; itt készül a két anyag, a maszk és az overlay-hozzárendelés, egyben publikálva. ForestGround meglévő retained életciklusa érvénytelenít anyagváltáskor. A textúra világkoordinátás, a sziklapart teljes kontúrhossza a projekció/culling előtti adatból készül.
- A Basic/legacy és Extended renderer ugyanazt az anyag- és partrajzolást használja. Az eredeti állomásközi földhíd geometriája megmarad. A Kertmozi váll kizárólag páros, kész földkapuk alapján készül.
- UI → controller → repository → SQLite marad. A repository mérési callbackje adatot ad a meglévő diagnosztikának; nem importál widgetet vagy új naplózót.
- Bizonyíték: külön boundary suite, célzott shader/kontúr/kapu tesztek, tényleges WaterBoardView képek és nagyítások, klasszikus pixelkontroll, nyers művelet- és tranzakciómérések. A szoftveres Flutter-próba nem telefonos UI/raster eredmény.

| ID | Forrás | Kódterület | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|---|
| A01 | A1, composition map | picture catalog / theme / pubspec | 33 overlay + 2 anyag + Basic maszk éles assetútvonalon, atomikus előkészítés | bundle és hibatűrés teszt | DONE |
| A02 | A1–3 | forest terrain / surface | ugyanaz a világkoordinátás fű minden száraz felszínen, meglévő földhidakon; nincs ovális/pale alátét | app 2D/3D és világpontminták, kameraváltás | DONE |
| A03 | A2 | közös partfestő | sziklás WebP, folytonos világkontúr-UV, 2D 4 egység perem / teljes 3D fal, belső él nélkül | UV és vízkontroll, appkivágások | DONE |
| A04 | A3 | Basic/legacy cinema | Kertmozi 1/2 páros valódi kapuinál teljes száraz váll, 3-as kontroll, üres/víz/fa érintetlen | kapumátrix + appkivágások | DONE |
| A05 | A4 | app render | azonos seed/kamera Basic+Extended, 2D+3D, távoli és közeli appképek a megnevezett csatlakozásokról | teljes képek + nagyított kivágások | DONE |
| A06 | A4 / user | classic / domain | Régi képe azonos, mentés/geometria/érintés nem regresszál | pixelkontroll + meglévő regressziók | DONE |
| B01 | B állomás | repository / diagnostics | queue/read/candidates/reachability/write/commit külön, op ID; egyetlen 20 mp-os recorder | tranzakció- és exportteszt | DONE |
| B02 | B kontroll | measurement tests | 10 meleg azonos 3×3 Fényszövő kontroll, hideg/meleg asset; pontos környezet/n | nyers megosztható mérés | DONE |
| B03 | B javítás | csak igazolt szakasz | legfeljebb egy körülhatárolt igazolt javítás vagy őszinte ellenbizonyíték/nyitott ok | ugyanaz előtte/utána + szabályparitás | DONE |
| B04 | B kamera | meglévő console/recorder | tényleges indítás→bezárás→zoom/pan→másolás: fejléc, műveletsorok, rev, UI/raster külön; same/changed cellák | app widget route, nyers exportok 1×/2× Régi/Alkony | DONE |
| D01 | átadás | shared journal | alap/jelölt SHA, képek, nyers mérés, n, eredmény/nyitott pont, telefonos lépések commitolva és pusholva | commitra mutató journal | DONE |
| D02 | átadás | normál build/starter | aláírt lib/main.dart HUMAN, közvetlen tesztletöltés és fluvi helyi fájl, pontos SHA/hash; csomag/aláíró/versionCode ellenőrzés | normál Actions kapuk + APK metadata/hash | NOT DONE |
| D03 | user | fizikai telefon | tulajdonosi telefonos átvétel | a tulajdonos tesztje; nem helyettesíti helyi próba | BLOCKED |

A D03 a felhasználó által kifejezetten későbbre vállalt fizikai elfogadás. A kamera gyorsulása szoftveres helyi környezetből INCONCLUSIVE maradhat; az APK átadását nem blokkolja.

A grafikai ellenőrzés: 12 valódi app-jelenet × 6 kép, 36 képkivágás, 180 világpontminta; 32 páros/nem páros moziváll-eset; teljes part újrahasználása kamerafeltárás és preview/forgatás mellett; hideg UI témaváltás egy addig be nem töltött, képen kívüli állomássablonnal. A régi 2D/3D repóbeli pixelbaseline is azonos. A renderer és a board view meglévő nagy állományai a renderkompozíció és annak életciklusának tulajdonosai; a hozzáadott erőforrás-handle adapter és a száraz felszín külön egység. Tárolási vagy domén-workflow nem került a UI-ba; általános renderrefaktor nem része ennek a körnek.

B végső ellenőrzés: 95 összevont teszt, 7 végső exportteszt és külön 10 mérési/paritásteszt sikeres; teljes analyze tiszta, 437 fájl formátuma változatlan. Az egyetlen gyorsítási próba elutasítva és visszavonva (14/33 ellenpélda, 772 megváltozott partnormál); megtartott lagoptimalizálás nincs, kamera INCONCLUSIVE. A nyers helyi mérés a `alkony-iii/lag/README.md` jegyzékből elérhető.

Az első CI-kapu 1009 sikeres / 5 sikertelen tesztjének célzott korrekciója: 118 SVG = 84 eredeti + 33 overlay + 1 maszk; 81 képes SVG = 77 eredeti + 4 overlay; közös FakeAsync környezet a meglévő öt A/B forgatókönyvhöz; szűk ARM/x86 numerikus tűrés a teljes kontúr-oracle-ben, a 14 korábbi hibás ellenpélda változatlan elutasításával. 11 célzott teszt és a teljes analyze zöld; production-kód változatlan.

A második CI-kapu egyetlen maradék rövid-záróél eltérését pontos x86 fixture reprodukálja; a normáltűrés is 0,0002-re igazítva, 2 sikeres teljes kontúr/counterexample teszttel és tiszta célzott elemzéssel. Production-kód és kiadási kapu továbbra is változatlan.
