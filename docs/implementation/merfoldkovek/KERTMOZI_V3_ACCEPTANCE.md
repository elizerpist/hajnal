# Kertmozi V3 · Átvétel

Ez a fejlesztői példány a [V3 implementációs prompthoz](HAJNAL_KERTMOZI_V3_IMPLEMENTACIOS_PROMPT.md) tartozik. A képek tervezési referenciák. A státusz az alkalmazásban igazolt működésre vonatkozik. A megvalósító az ellenőrzés után írja be az eredményt és a bizonyíték helyét. A V2 külön átvételi lapja megőrzi a korábbi állapotot.

## Képernyőtervek

| Változat | Az utolsó lapka előtt | Az utolsó lapka után |
|---|---|---|
| Kis kertmozi, felülnézet | [1×1 · 2D · zárolt](kertmozi-v3/1x1-2d-zarolt.webp) | [1×1 · 2D · elért](kertmozi-v3/1x1-2d-elert.webp) |
| Kis kertmozi, döntött kamera | [1×1 · 3D · zárolt](kertmozi-v3/1x1-3d-zarolt.webp) | [1×1 · 3D · elért](kertmozi-v3/1x1-3d-elert.webp) |
| Nagy kertmozi, felülnézet | [2×2 · 2D · zárolt](kertmozi-v3/2x2-2d-zarolt.webp) | [2×2 · 2D · elért](kertmozi-v3/2x2-2d-elert.webp) |
| Nagy kertmozi, döntött kamera | [2×2 · 3D · zárolt](kertmozi-v3/2x2-3d-zarolt.webp) | [2×2 · 3D · elért](kertmozi-v3/2x2-3d-elert.webp) |

Kiosztás előtti választás ugyanazon az aktív pályán. [1×1 kiválasztva](kertmozi-v3/meretvalasztas-1x1.webp) · [2×2 kiválasztva](kertmozi-v3/meretvalasztas-2x2.webp)

A képernyők 412×892 logikai egységű referenciafelületet mutatnak 2× felbontásban. A részletkép a két állapot azonos nagyítású kivágása. [A vászon és a kijáratok közelről](kertmozi-v3/vaszon-es-kijaratok.webp)

## Reprodukálható út

A geometria és a rajzi talppontok [gépileg olvasható formában](kertmozi-v3/palya-geometria.json) is rendelkezésre állnak. A példák nullától indexelt (oszlop, sor) koordináták. A felület egytől számoz.

1. Indíts üres úthálózattal. A kilátó (4,6), keletre nyílik. Tesztben válassz érvényes kiosztási jelöltet az RNG-n át, kis szigetnél (8,6), nagy szigetnél (8,5) északnyugati horgonnyal. A rendes felületen véletlen marad a választás. A legrövidebb építés ekkor három lapka.
2. Rakj egyenes, kelet–nyugati utat az (5,6), majd a (6,6) mezőre. Azonos, (4,3) kameraorigónál válaszd ki a (7,6) mezőt. Az előnézet már a partra illeszkedik, a fotó továbbra is szürke, a sziget saját kijáratain még nincs aktív `+`. Próbálj a vászonra koppintani.
3. Hagyd jóvá a (7,6) lapkát. A kép a táblán színesre vált. Első megszerzésnél egy jutalomrekord keletkezik `shown=false` állapottal. Az egyenes készlet pontosan eggyel fogy. A kis sziget üres céljai északra (8,5), keletre (9,6), délre (8,7). A nagy szigetnél északra (8,4), keletre (10,5), délre (9,7). A nyugati csatlakozás mindkét esetben foglalt.
4. Koppints a vászonra. Ellenőrizd a teljes álló képet és a visszatérést ugyanarra a mezőre és nézetre. A nagy sziget keleti kijáratán válaszd ki a (10,5) mezőt, tedd le az egyenest, majd újraindítás és egy nyíllépés után folytasd a (11,5) mezőn. Az északi és déli kijárat megmarad. Egy másik futásban az északi, majd a déli kapuból is indulj el.
5. Reset után a történeti Rambópanda gombból nyisd meg a korábbi képet. Telepíts új mozit, és a hálózat csatlakoztatása előtt próbáld megnyitni annak új vásznát. Ismételd az utolsó lapka sikeres és mesterségesen meghiúsuló mentésével is.

## Követelmények és ellenőrzésük

| ID | Forrás és érintett terület | Elfogadási feltétel | Bizonyítás | Appstátusz |
|---|---|---|---|---|
| K3-01 | Méretválasztó, prompt 1–2, vezérlő és UI | Egy méretgomb vált, külön gomb oszt. A választás nem írja át az aktív mozit. A régi 1×1 elérhető és a változata újranyitás után egyezik. | Widget mindkét mérettel, kettős tap, visszalépés, újranyitás, előzetes választás képei. | PARTIAL |
| K3-02 | Helykiosztás, prompt 3–4, domain és repository | Mind a 4 cella üres és határon belüli. A legrövidebb szabályos út D=3 valamelyik kapuig. A készlet és az érvényes előnézet megmarad. Helyhiánynál nincs mellékhatás vagy kisebb szigetre váltás. | Fix RNG, üres/sűrű pálya, sarok és 13-as index, 2×2 egyik nem horgony cellája foglalt, átfedő előnézet, túlsó oldali kapu és tiltott belső rövidítés. Független kimerítő ellenpéldák D=0/1/2/3 és elérhetetlenség eseteire. | PARTIAL |
| K3-03 | Átjárható kertmozi és `+`, prompt 3 | Csak valódi útkapcsolat aktivál. A fenti három külső cél mind elérhető. Folytatás a nagy sziget túloldalán, T-ágak, közös cél deduplikálása, rossz irány, telített vagy világon kívüli kijárat, megmaradó készletlogika helyesen működik. Megérkezéskor a kinyíló kapuk beleszámítanak a pálya lezárásának vizsgálatába. | Domain + repository + widget, mind a négy bejárási irány, keresztül vezető út, hurok, mentés és újranyitás. A tényleg inkompatibilis régi próbatábla kezelése külön regresszió. | PARTIAL |
| K3-04 | Zárolt kép, prompt 1 és 5, renderer és navigáció | Telepítéskor az eredeti panda arckivágata van a vásznon, szürke. A pad, fa és lampion megőrzi színét. Zárolva nincs tap/semantics aktiválás, még meglévő történeti képjog mellett sem. | Mind a négy méret–kamera párnál képi pixelpróba és valódi érintés. Hibás irány, ghost, forgatás, mentési rollback és hidegindítás. | PARTIAL |
| K3-05 | Színes és koppintható kép, prompt 1 és 5, store és viewer | Az utolsó sikeres lerakáskor azonos vászon, kivágás és horgony színessé válik. A térkép marad elöl. Képtap nyitja a teljes, 1440×3200-as álló PNG-t. Első tényleges megnyitás regisztrálása idempotens. | Nézetenkénti képpárok, valódi tap, duplázás, ismételt belépés, régi megszerzett de még nem bemutatott mentés, vissza és app-újraindítás. Ellenőrzött `earned/shown` sorok. | PARTIAL |
| K3-06 | Vetítés és raszterizáció, prompt 6–7 | Közös csúcsú talajpoligonok, külön felálló vászon, panda és díszlet. A fotó a saját keretében marad. A 2D megőrzi a régi megjelenést, a 3D minden táblarétegre kiterjed. | Az inverz és előre vetítés körbejárása minden origónál, mind a 49 látható cella közepével és belső mintáival, közös él és távoli/közeli sor mérete, rajzi összevetés a közelképpel. Android és iOS renderút ellenőrzése a rendelkezésre álló futtatók szerint. | PARTIAL |
| K3-07 | Irányítás, érintés, hozzáférhetőség, prompt 2 és 6 | Nézetváltás kijelölt cél és forgatás közben őriz. A nyilak 1 mezőt lépnek. Kertmozi mutatása a teljes szigetre igazít, minitérkép a méretet jelzi. A vászon és a szomszéd `+` külön célt aktivál. | Külön próba szélre simuló szigetre, lekerekített sarokra és vetületen kívüli vízre. Kisméretű kijelző, nagy betű, szemantikai aktiválás és valós képernyőkoordinátás tap mindkét nézetben. | PARTIAL |
| K3-08 | A mentett játékállapot megőrzése, prompt 5 és 7, Drift | Tranzakciós elérés és jutalom. Régi v14-es 1×1 állapotok (zárt/elért és shown igaz/hamis) megmaradnak. Reset pontosan visszaad, megtartja a korábbi képet, az új sziget szürke. | Sémamigráció, régi v13 útvonal egyszeri eltolása, SQL-hibainjektálás, párhuzamos vagy elavult revíziós lerakás/reset, import/újranyitás, archív tap és utána zárolt vászontap. | PARTIAL |
| K3-09 | Teljes átadás, prompt 8, mobil és CI | A natív próba a vásznat megérinti. A valódi app referenciaállapotairól van összehasonlítható bizonyíték és az implementáció commitjához tartozó közvetlen HUMAN APK. | Meglévő helyi CI, aláírt frissítés és újraindítás, normál HUMAN munkafolyamat és közvetlen letöltés. A platformon el nem végzett próbát külön jelöld. | PARTIAL |


## Megvalósítási bizonyíték (kiadás előtt)

A pontos tulajdonosi és forrásjegyzék: [KERTMOZI_V3_EXECUTION.md](KERTMOZI_V3_EXECUTION.md). A 1×1 és 2×2 méret 2D és 3D képpárjai a tényleges Flutter-képernyőről: [verification/kertmozi-v3/](verification/kertmozi-v3/). A `v3_visual_capture_test.dart` ugyanazon fotón belüli 40 mintán ellenőrzi a zárolt szürkeséget és az elérés utáni színt, majd megnyitja a képet és a túloldalon folytat. A `v3_domain_test.dart` mind a négy kaput és az önálló, kimerítő D0–D3 referenciaeseteket, a `v3_migration_test.dart` a v14 megőrzését és a 2×2 teljes útját, a `v3_projection_test.dart` mind a 64 origó leképezését ellenőrzi. Az eredeti képernyőtervek és a hét forráskép közvetlen vizuális átolvasása megtörtént.

A végleges helyi teljes ellenőrzésben 475 teszt sikerült, köztük a telített pályát, régi mentéseket és reset utáni archív képet vizsgáló próbák; a generált Drift-kód és a 15-ös séma egyezik. A PARTIAL megjelölések az aláírt Android-frissítés/restart és a HUMAN kiadás valódi futására, valamint az ottani bizonyíték értékelésére várnak. iOS-futtató ezen a környezeten nincs; az iOS-es futtatás külön jelzendő.
