# Az erdei állomások kész grafikái

A két fotót a Hajnalhoz, képgenerálással készítettük. A négy térképi állomás saját, szerkeszthető vektorrajzot kapott. A négyzetes PNG-k a menübe, a nagy felbontású portrék a képnézőbe, a rétegelt SVG-k a pályára készültek. [A négy állomás egy lapon](allomaslapkak.png)

## Mit ábrázolnak a lapkák?

| Helyszín | 1×1 | 2×2 |
|---|---|---|
| Kilátó | Füves, sziklás dombperem alacsony fakorláttal, kis tóval és fenyőkkel. Egy keleti útkijárat. | Az egyik hegygerinc balról, a másik jobbról fut a hosszú tó mellé. Az előtér magasabb dombján a panda a víz felé ül. A kijárat a jobb felső cella keleti éle. |
| Fényszövő | Kis asztali szövőszék, orsók, türkiz fonalból kibomló sarki fény. Négy útkapu. | Teljes, pedálos szövőszék külön orsóállvánnyal, több vetülékfonallal és nagyobb fényívvel. A négy külső kapu átjárható. |

Az SVG-talajokon a hegyi rét, ösvény és part a V4 erdő színeit kapta. Alapszínek a réten `#abbc83`, az ösvény belsejében `#f3dfb2`. Az útkapu külső szélessége 24 világpont, a három vonalszélesség 24/21/18. Az amorf partvonal, kő, kavics és lejtő a szabad oldalra tartozik. A találkozó partokat a V4 közös földkontúrja olvasztja össze. A rét és a tó a talaj síkjával mozog, az álló kellékeket a talppontjukhoz vetítjük. A vektorforrások szerkeszthető alakzatokat, útvonalakat és átmeneteket tartalmaznak. A 2×2 változat mindkét helyszínnél önálló kompozíció.

| Felhasználás | Pontos forrás |
|---|---|
| Négy talaj, cellánként 128 világpont | [Állomások SVG](../../../../assets/artwork/milestones/forest/stations/) · `lookout_{1x1,2x2}_ground.svg`, `fenyszovo_{1x1,2x2}_ground.svg` |
| Új álló kellékek | [SVG-kellékek](../../../../assets/artwork/milestones/forest/props/) · `lookout_ridge_west.svg`, `lookout_ridge_east.svg`, `fenyszovo_table_loom.svg`, `fenyszovo_floor_loom.svg`, `fenyszovo_reels.svg` |
| Összerakott, átlátszó menüikonok | [PNG-előnézetek](../../../../assets/artwork/milestones/forest/previews/) · Kilátó és Fényszövő 1×1 méretben 384 × 384, 2×2 méretben 768 × 768 |
| Rajzi koordináták és képazonosítók | [allomasok.json](allomasok.json) · a négy footprint, külső kontúr, kapu, sprite, partdísz, kártyatalp és pandahely. A megvalósítás során a meglévő erdei katalógusba integrálandó. |
| Kilátó jutalma | [Telefonkép](../../../../assets/artwork/milestones/rewards/kilato_hajnal.png) · [Kártya](../../../../assets/artwork/milestones/rewards/kilato_hajnal_card.png) |
| Fényszövő jutalma | [Telefonkép](../../../../assets/artwork/milestones/rewards/fenyszovo_aurora.png) · [Kártya](../../../../assets/artwork/milestones/rewards/fenyszovo_aurora_card.png) |

**Panda a térképen.** Kizárólag a Kilátó kap egyetlen, külön kirajzolt játékfigurát. A meglévő `sea/panda.svg` saját talppontja (64,112). A kis dombon (56,83) a vetítési pont és 0,41 a méretarány. A nagy dombon (120,181) és 0,54. A PNG menüelőnézet külön felhasználásra mutatja az összeállított látványt. A térképre a talaj, kellékek és az egy figura kerüljön. A Fényszövő panda nélkül kerül a térképre. Annak pandája a fotón látható.

## A telefonképek eredete és kivágása

A Kilátó kompozíciós referenciája az apphoz adott `welcome.png`: a néző hátulról látja a dombon ülő pandát, mögötte a tó a két hegylánc között fut. Az új képen egyetlen panda ül a füvön. A Fényszövőhöz megnyitott eredeti alkotás az **A sarki fény szövője.png** (1024 × 1536). A havas hegyoldal, a gyapjúruha, a kézben futó fonal és a szövőszékből az ég felé folyamatosan átmenő sarki fény ennek az eredetinek a motívumai.

Mindkét új generált portré natív mérete 841 × 1870. A telefonos kiadások 1080 × 2412-es, teljesen fedő RGB PNG-k, aránytartó középkivágással és Lanczos-átméretezéssel. A négyzetes bélyegek ugyanebből a kész fotóból származnak. A Kilátó kivágása x=0, y=866, szélesség=magasság=1080, a Fényszövőé x=0, y=682, szélesség=magasság=1080. Mindkettő 512 × 512-ben van exportálva. A teljes portrét a néző a készülék tényleges arányához illeszti. A menü külön kártyafájlt töltsön, így a teljes fotót csak a kép megnyitásakor kell dekódolni.

A Rambópanda és a Holdstég meglévő, teljes méretű fotóinak forráspereme ép. A két megszerzett kép továbbra is ugyanahhoz az adatbáziskulcshoz tartozik. [Képernyőszéli mérések és a javítás helye](KEPNEZO.md)

## A két tényleges képgenerálási prompt

### Kilátó

```text
Use case: style-transfer. Create an entirely photorealistic collectible photograph for the Hajnal mountain-lake lookout, as a tall borderless phone wallpaper. Use the supplied drawing solely as the arrangement reference: a panda sitting on a grassy hill, its round black ears and broad back to the camera, directly facing a still lake in a deeply enclosed valley; mountain ridges on BOTH sides visibly cradle the water, conifer forests, warm sun at the distant saddle. Only one real giant panda. No other animals or people, no structure, no viewing platform. Premium high dynamic range natural-history cinema still, tactile cream and black individual fur hairs caught by delicate rim light, weathered stones, moss and grass seed heads in the foreground, distant pines in mist, a pale honey apricot dawn mirrored as a thin ribbon on the water, cool mauve and blue fir-covered slopes. Emotion: quiet awe. Two-thirds of the picture is fully worked landscape, not empty sky. Panda seen clearly, centered in lower middle on the grass, ears well below horizon, foreground continues down to bottom. Tall portrait 9:20 composition for an exact 1080×2412 center crop; place panda, water opening and inner faces of both mountain flanks in the central 65% width. Full-bleed natural detail up to every edge. No captions, letters, logos, UI, borders, black bars, moons or surreal atmospheric particles. Absolutely a photograph, not a graphic illustration. Highest native portrait detail.
```

### Fényszövő

```text
Use case: identity-preserve. Recompose the supplied 'aurora weaver' collectible as a premium cinematic PHOTOREALISTIC ultra-tall edge-to-edge phone wallpaper (9:20 intended final crop 1080×2412). Preserve the concept and specific visual continuity of the reference. On a snowy mountain ridge an expressive real giant panda in an indigo and cream woven wool wrap intently works at a wooden handloom, gripping a single luminous thread. From between the loom beams emerge numerous individually resolved fine green-teal filaments; the same filaments rise in one continuous sweeping arc from the loom up one side of the image, gradually lose their hard edges, broaden and morph into vast silky emerald aurora borealis curtains across the star-filled sky. Three legible beats in the same frame: illuminated wooden loom in lower quarter, panda face/paws in center, aurora curtains occupying upper third. Pull camera back relative to reference to fit both the near face and loom's posts safely in the central 65% of width; keep luminous rising arc in central 65% too so final narrow phone framing retains it. Show crystalline frost on dark wood, softly glowing warp across the fabric, realistic coarse fur and worn garment, distant blue alpine mountains and delicate dusk horizon. Painterly only in the impossible event, photographic in every surface. One panda; no llama, no second animal, no unrelated props. Natural full-bleed image right up to all edges, no labels, captions, text, watermarks, margins, white frames, or UI. Highest native portrait detail.
```

A képgenerálás eredményét az itt commitolt képek rögzítik. A megvalósítás feladata ezeket a bájtokat bekötni a megfelelő helyre. A `verify_design.py` ellenőrzi a méreteket, fájlokat, a kártyakivágásokat és az állomások látható útkapuit.
