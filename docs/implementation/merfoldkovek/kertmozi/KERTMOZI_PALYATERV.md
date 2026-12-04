# Hajnal · A kertmozi szigete

A kilátóból épített út most először vezet el egy ajándékhoz. A játékos maga rakja le a lapkákat. Amikor kipróbálná a mérföldkövet, megnyomja a **Kertmozi lerakása** gombot. A vízen megjelenik egy kis szabadtéri mozi. A vásznon alkonyati táj látszik, előtte csíkos székek, vetítő és két lámpafüzér. A Rambópanda akkor tölti ki a telefon kijelzőjét, amikor az ösvény ténylegesen befut a szigetre.

## A nagyobb pálya

| | Eddig | Most |
|---|---:|---:|
| Teljes játékterület | 7 × 7 = 49 mező | 14 × 14 = 196 mező |
| Egyszerre látható | 7 × 7 | 7 × 7 |
| Egy lapka oldala | A vízfelület szélességének hetede | A vízfelület szélességének hetede |

A régi pálya az új térkép belsejébe kerül. A kilátó az első képernyőn ugyanott látszik, és rögtön mind a négy irányba lehet nézni. A négy nyíl a víz alatt van. Egy érintés egy oszloppal vagy sorral tolja el a nézetet. A térkép szélén az adott irány elhalványul. Egy kis térkép és a látható sorok, oszlopok száma megmutatja, hol jársz. A lapkák, a panda és a sziget együtt mozdulnak a nézettel. [Állapot a lerakás előtt](01-lerakas-elott.webp)

## Hol jelenik meg a kertmozi?

Az első sziget távolsága **három új útlapka**. Ezt a lerakás pillanatában, a kilátóból elérhető **teljes** úthálózathoz viszonyítjuk. A mozi egy üres mezőt foglal. A már letett lapkák, a kiválasztott előnézet és az eddig nyitva álló útvégek mind a helyükön maradnak. A mozi négy oldala felől meg lehet érkezni. A játékos kerülhet, a T másik ágán is építkezhet, és egy másik oldalról is elérheti ugyanazt a szigetet.

**Példa a két képernyőhöz.** A panda előtt egy egyenes és egy T van. A játékos az alsó ágon forgat egy kanyart. Ekkor nyomja meg a kertmozi gombját. A mozi a másik ág előtt jelenik meg. A nézet egy mezőt jobbra lép, hogy látszódjon. Az alsó kanyar előnézete és a készletben lévő két kanyar megmarad. Három egyenessel elérhető a mozi a keleti ágról. Az alsó ágat is tovább lehet építeni. A mozi helye az első kisorsolás után végleges ezen a pályán. [Állapot a lerakás után](02-kertmozi-a-tablan.webp)

### A kiosztó szabálya

1. A mérföldkő leírása adja a stabil azonosítót, az egymezős kiterjedést, a bejáratokat, a kívánt távolságot, a sziget SVG-jét és a jutalom azonosítóját. Az első leírás `garden_cinema`, négy lehetséges bejárattal és `D = 3` távolsággal. A gomb ezt az egy mérföldkövet kéri.
2. A motor a világ minden, a kilátóval összekötött nyitott útszéléről egyszerre indul. Egy most azonnal elérhető, nyitott él melletti üres cél távolsága **0**. Minden szabályosan hozzáépített próbalapka **1**. A kertmozi mezője önmagában nem kerül lapkába. A pillanatnyi készletet kihagyjuk a keresésből, hiszen később bármelyik típusból kérhető újabb darab.
3. Mélységi szintenként vizsgáljuk meg az összes lehetőséget 0-tól D-ig. Egy köztes mezőre pontosan azok a típusok és tájolások kerülhetnek, amelyeket a rendes lerakás ott elfogadna. Minden próbált út a saját ideiglenes lapkáit is figyelembe veszi. Az elért üres célokhoz a legkisebb megfigyelt költség tartozik. Egy célpontként már látott koordinátát egy másik tájolással továbbra is ki kell tudni bontani. A négyirányú geometriai távolság alsó becslésre használható. Zárt él mögött közelinek látszhat egy mező, amelyhez valójában kerülni kell.
4. Jelölt az a mező, amely üres, pályán belüli, a függő előnézeten kívül esik, a kilátóval és a korábban lerakott utakkal nem oldalszomszédos, és amelynek **minimuma pontosan D**. A célba az utolsó útlapka valós, felé nyíló oldaláról lehessen belépni. Minden alkalmas cella egyszer szerepel a sorsolásban akkor is, ha több út éri el. A jelöltek közül sorsolunk, a kamerahelyzettől függetlenül. A tanúként megtalált út kizárólag a lerakhatóság bizonyítéka. A játékos előtt az egész vízfelület a sziget tényleges mezőjének kivételével építhető a megszokott kapcsolódási szabályok szerint.
5. Ha egyik mező sem felel meg, a gomb az „Ehhez a pályához most nincs elérhető hely a kertmozinak.” visszajelzést adja. Minden játékadat megmarad, és új építkezés után újra lehet próbálni. Kétszeri koppintás és újranyitás után is egyetlen mozi van. A már lerakott mozihoz a gomb **Kertmozi mutatása** felirattal visszavisz.

A keresés D=3 esetén korlátozható egyszerű, egymást követő új lapkák láncaira. Bármely sikeres építésben kiválasztható egy út a régi hálózattól a moziig. A hozzá nem tartozó próbalapkák elhagyása szabaddá teszi a szomszédos éleket, a lánc egymásba csatlakozó elemei továbbra is lerakhatók. Így a rövidebb megoldásokat is megtaláljuk. A próbák munkaállapotban futnak, adatbázisírás és útvonal-foglalás nélkül. [Koordinátás példák a motorhoz](deploy-peldak.json)

## Belépés a moziba

A szigetre vezető utolsó lapka előnézetében még a térkép látszik. A **Lerakom a lapkát** gombra a tényleges összeköttetés és a jutalom együtt mentődik. Ekkor nyílik meg először az álló, teljes kijelzős fotó. A megérkezéshez összefüggő út és a mozi felé nyitott él kell. A sziget körüli vízen továbbra is lehet építeni, a vászonhoz érkező út ott véget ér. A Vissza gomb ugyanarra a térképrészletre visz. A már megszerzett kép a játékmenü alján a **Rambópanda** gombbal később is megnyitható. [Teljes kijelzős nézet](04-jutalomkep.webp)

## Reset

A jobb felső **Reset** gomb kizárólag az aktuális játékpályára vonatkozik. Jóváhagyás után a lerakott utak típusonként visszakerülnek a készletbe, a sziget helye felszabadul, az előnézet megszűnik, és a nézet visszaáll a kezdő kilátóra. A korábban elnyert fotó továbbra is megnyitható. Új próbához ismét használható a **Kertmozi lerakása** gomb. A „Mégse” visszavisz az eredeti építési állapothoz. [A reset megerősítése](03-palya-visszaallitasa.webp)

## A jutalomkép forrása

A két képi lépés ugyanahhoz az eredeti jelenethez tartozik. A második generálás a dzsungelt felfelé és lefelé kiterjesztette a kijelző arányára. A végleges álló kompozíció generált felbontása 841 × 1870 pixel, az alkalmazásba szánt sRGB PNG 1440 × 3200 pixeles, aránytartó export. A teljes felbontású fájlban nincs kezelőfelület. [Rambópanda PNG](../../../../assets/artwork/milestones/rewards/rambo_panda.png)

<details>
<summary>A képgenerálás két promptja</summary>

**Eredeti fotójelenet**

Use case: photorealistic-natural. A new original Hajnal milestone reward artwork, a full-bleed vertical smartphone wallpaper. Deliver a single high-resolution vertical 9:20 PNG, ideally 1440 by 3200 pixels, real photographic fur detail. One exhausted but proudly deadpan, anatomically convincing giant black-and-white panda, styled as an audacious fictional 1980s jungle action-movie lead. The emphatic frayed deep-red cloth headband tied above the eyes, tails blowing to one side, olive drab torn field vest, muddy wet paws, canvas strap, metal dog tag, and a weathered vintage movie-prop machine gun carried at rest low across the body with its barrel pointed down, give an unmistakable action-parody silhouette. The joke is played perfectly straight: tucked into a vest pocket is a tiny folded red-and-cream striped cinema popcorn pouch, two popped kernels caught in the wet fur. Dense layered tropical bamboo, big leaves beaded with rain, humid mist and a distant moonlit opening; predawn cool petrol teal in the background, and a slice of warm amber rim light on the panda, a luminous narrow red ribbon. Physical set, shot on grainy but detailed 35mm with deep editorial blacks and natural green foliage, melancholy cinematic dignity, real expressive black panda eyes with small clear catchlights, no humans. Native portrait composition, three-quarter body centered, face near upper-middle around 35–40 percent height; enough room for both ears, eyes and headband tails within central 70 percent width. Lower foreground fern fronds and soaked boots or natural paws, overhead mist fills top breathing room. Image extends naturally to every edge. No lettering, no logo, no title, no poster typography, borders, film sprockets, screen overlays, buttons, phones or watermark. No combat scene, no gore. Compose for a tall phone from the start.

**Telefonos kompozíció**

A bemeneti vászon 1080 × 2400-as. Az első fotó teljes szélességben, a felső széltől 510 pixelre helyezkedik el. A generátor a fölötte és alatta hagyott területet folytatja.

Vertical canvas outpainting, a smartphone wallpaper master. Reference image is the EXACT layout and edit target; preserve its entire ratio of 9:20 and the original central photograph. Paint into every single gray pixel in the upper and lower matte, extending the photographic scene smoothly to all four edges. This is a task to continue scenery above AND below, not to crop back to the central photo. Above, extend the teal mist, soft moonlit canopy and curved bamboo, subtle breathing space, no second moon. Below, complete the quiet rainy forest floor, a glimpse of natural boots or paws in the wet ferns, shallow puddle and subtle reflected light. Keep the hero the same size relative to the FULL tall reference canvas: face around 36% down, both ears within the central width, lower edge of the vest at about 78% down. Keep the red bandana tails, detailed real white and black fur, camera-grain texture, original resting pose and popcorn pocket, gold rim light, exact costume. Final must be one seamless full-bleed photographic frame, extend the forest all the way to the edges with no flat color bars. Final deliverable tall 1440 × 3200 portrait (9:20), no words or UI.

</details>
