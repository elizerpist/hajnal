# Hajnal · Építkezés a kilátóból

A játékos a kilátóból kiinduló, összefüggő ösvényt épít. Minden körben maga választ, melyik korábban megnyitott ágat folytatja.

## Kezdőállás

A kilátó helye a 4. sor 2. mezője, balról és felülről egytől számozva. A teraszon háttal ül a panda. A lépcsőtől keletre egy ösvény indul. Az első megszerzett lapkánál így egyértelmű az első kapcsolódási hely, és a pálya közepe felé marad tér építkezni. A kezdőlapkát a pálya adja. A játékos készlete külön számolódik.

| Fájl | Rajzi méret | Elhelyezés |
|---|---|---|
| [lookout_start.svg](../../../../assets/artwork/milestones/sea/lookout_start.svg) | 128 × 128 | Teljes, önálló lapka a tengeri pálya eredeti homokos alapjával. A keleti csatlakozás középpontja **(128, 64)**, az ösvény 24 egység széles. |
| [panda.svg](../../../../assets/artwork/milestones/sea/panda.svg) | 128 × 128 | Átlátszó szereplő. Saját talppontja **(64, 112)**. A kilátón a vásznát 72 × 72 egységre méretezzük, és a talppontját a terasz **(53, 59)** pontjára illesztjük. |

A panda feje és fülei együtt szerkeszthetők, a törzs, a két hátsó mancs, a farok és a talajárnyék külön réteg. A képeken a kiinduló ülő póz látszik. A későbbi mozgáskor az egész szereplő helye a lába alatti ponthoz igazítható. A megépíthető ágakat mindig az úthálózat határozza meg.

## Egy lapka lerakása

1. A játékos típust választ a készletben. A fejlesztői „+1 lapka” egyet ad az éppen kiválasztott típusból.
2. A játék megkeresi a kilátóval összekötött **teljes út** szabad végeit. Ott jelenik meg kis „+”, ahol a kiválasztott lapka legalább egy tájolásban elfér és csatlakozik. Az első lapka megszerzésekor az egyetlen alkalmas hely rögtön előnézetet kap. Több helynél a játékos koppintással választ.
3. A kiválasztott célmezőn megjelenik az áttetsző útlapka és a **lila szaggatott keret**. A többi használható vég kis „+” jele megmarad. Egy másik „+” megérintése áthelyezi az előnézetet. Mindaddig a készletben marad a lapka.
4. A „Forgatás” az egymástól különböző, illeszkedő állásokat járja végig. Egyetlen illeszkedő állásnál a gomb inaktív. Típusváltáskor a célmező megtartható, ha az új elem ráilleszthető, egyébként ismét ágat lehet választani.
5. A **„Lerakom a lapkát”** aktív előnézettel és pozitív készlettel használható. Egy jóváhagyás menti a mezőt és a tájolást, elfogyaszt egy lapkát, majd újraszámolja a végeket. Ugyanannak az előnézetnek a kétszeri gyors megerősítése egy lerakást eredményez. A következő lapkához a játékos újra célmezőt választ. A korábban kihagyott ágak később is választhatók.

## Mitől illeszkedik?

- Csak pályán belüli, üres mező lehet cél. Az új lapka ösvénye legalább az egyik oldalán találkozzon a meglévő ösvénnyel. A sarkok érintkezése önmagában nem hoz létre összeköttetést.
- Minden foglalt oldalszomszédnál út találkozzon úttal vagy zárt oldal zárt oldallal. Ha két nyitott vég ugyanarra a mezőre néz, ott egy céljel jelenjen meg. Az odaillő elem egyszerre kötheti össze a két ágat, és hurok is kialakulhat.
- A tábla széle lezárja a kifelé néző véget. Ha egy elhelyezés az összes további építési lehetőséget megszüntetné, a jóváhagyás előtt jelenjen meg az „Ezzel lezárod az utolsó útvéget.” jelzés. A játékos ekkor még válthat ágat, típust vagy forgatást. A játék mindhárom lapkaalakot ellenőrzi, hiszen a pillanatnyi készlet később feltölthető.

## A képernyőn látható példa

A kilátót egy egyenes és egy nyugatról bekötött T-elágazás követi. A T jobbra és lefelé nyílik. Az első képen mindkét vég mellett „+” látszik. A másodikon a játékos az alsó ágat választotta, és a kanyart jobbra fordította. A jobb oldali „+” továbbra is megérinthető. Mindkét képen két kanyar van készleten. A megerősítés után egy maradna.

[Ágválasztás](Hajnal-agvalasztas.png) · [Előnézet a lerakás előtt](Hajnal-ut-elonezete.png) · [A külön SVG-k és az együttes kezdőállás](Hajnal-kilato-es-panda.png)
