# Alkony III – tényleges appképek

WaterBoardView, éles bundle/SVG-katalógus és renderer; Ubuntu/proot ARM64, Flutter 3.41.4 szoftveres teszt. Nem telefonképek, nem asset-előnézetek. Fix seed 466, 1008×1260 DPR1. A párok kamerája azonos (világfókusz 7/7, zoom 0,5). A közelik ugyanannak a jelenetnek új kameraképei. A crops almappa képkivágásokat tartalmaz, újrarajzolás nélkül.

A 12 Régi → Alkony → Régi kör képpontosan visszaadja a kezdő Régi képet. Esetenként 15 díszmentes világpont (állomás/földhíd/útváll) az abszolút világanyagot mintázó független canvas értékével egyezik (RGBA eltérés ≤2); összesen 180 minta.

| Mód / vetítés / mozi | Régi | Alkony | Mozi | Földhíd | Forgatott utak | Világpontok |
|---|---|---|---|---|---|---|
| extended-2d-cinema1 | [kép](app/extended-2d-cinema1-regi.png) | [kép](app/extended-2d-cinema1-alkony.png) | [kivágás](crops/extended-2d-cinema1-cinema-close.png) | [kivágás](crops/extended-2d-cinema1-bridge-close.png) | [kivágás](crops/extended-2d-cinema1-roads-close.png) | [JSON](app/extended-2d-cinema1-world-samples.json) |
| extended-2d-cinema2 | [kép](app/extended-2d-cinema2-regi.png) | [kép](app/extended-2d-cinema2-alkony.png) | [kivágás](crops/extended-2d-cinema2-cinema-close.png) | [kivágás](crops/extended-2d-cinema2-bridge-close.png) | [kivágás](crops/extended-2d-cinema2-roads-close.png) | [JSON](app/extended-2d-cinema2-world-samples.json) |
| extended-2d-cinema3 | [kép](app/extended-2d-cinema3-regi.png) | [kép](app/extended-2d-cinema3-alkony.png) | [kivágás](crops/extended-2d-cinema3-cinema-close.png) | [kivágás](crops/extended-2d-cinema3-bridge-close.png) | [kivágás](crops/extended-2d-cinema3-roads-close.png) | [JSON](app/extended-2d-cinema3-world-samples.json) |
| extended-3d-cinema1 | [kép](app/extended-3d-cinema1-regi.png) | [kép](app/extended-3d-cinema1-alkony.png) | [kivágás](crops/extended-3d-cinema1-cinema-close.png) | [kivágás](crops/extended-3d-cinema1-bridge-close.png) | [kivágás](crops/extended-3d-cinema1-roads-close.png) | [JSON](app/extended-3d-cinema1-world-samples.json) |
| extended-3d-cinema2 | [kép](app/extended-3d-cinema2-regi.png) | [kép](app/extended-3d-cinema2-alkony.png) | [kivágás](crops/extended-3d-cinema2-cinema-close.png) | [kivágás](crops/extended-3d-cinema2-bridge-close.png) | [kivágás](crops/extended-3d-cinema2-roads-close.png) | [JSON](app/extended-3d-cinema2-world-samples.json) |
| extended-3d-cinema3 | [kép](app/extended-3d-cinema3-regi.png) | [kép](app/extended-3d-cinema3-alkony.png) | [kivágás](crops/extended-3d-cinema3-cinema-close.png) | [kivágás](crops/extended-3d-cinema3-bridge-close.png) | [kivágás](crops/extended-3d-cinema3-roads-close.png) | [JSON](app/extended-3d-cinema3-world-samples.json) |
| basic-2d-cinema1 | [kép](app/basic-2d-cinema1-regi.png) | [kép](app/basic-2d-cinema1-alkony.png) | [kivágás](crops/basic-2d-cinema1-cinema-close.png) | [kivágás](crops/basic-2d-cinema1-bridge-close.png) | [kivágás](crops/basic-2d-cinema1-roads-close.png) | [JSON](app/basic-2d-cinema1-world-samples.json) |
| basic-2d-cinema2 | [kép](app/basic-2d-cinema2-regi.png) | [kép](app/basic-2d-cinema2-alkony.png) | [kivágás](crops/basic-2d-cinema2-cinema-close.png) | [kivágás](crops/basic-2d-cinema2-bridge-close.png) | [kivágás](crops/basic-2d-cinema2-roads-close.png) | [JSON](app/basic-2d-cinema2-world-samples.json) |
| basic-2d-cinema3 | [kép](app/basic-2d-cinema3-regi.png) | [kép](app/basic-2d-cinema3-alkony.png) | [kivágás](crops/basic-2d-cinema3-cinema-close.png) | [kivágás](crops/basic-2d-cinema3-bridge-close.png) | [kivágás](crops/basic-2d-cinema3-roads-close.png) | [JSON](app/basic-2d-cinema3-world-samples.json) |
| basic-3d-cinema1 | [kép](app/basic-3d-cinema1-regi.png) | [kép](app/basic-3d-cinema1-alkony.png) | [kivágás](crops/basic-3d-cinema1-cinema-close.png) | [kivágás](crops/basic-3d-cinema1-bridge-close.png) | [kivágás](crops/basic-3d-cinema1-roads-close.png) | [JSON](app/basic-3d-cinema1-world-samples.json) |
| basic-3d-cinema2 | [kép](app/basic-3d-cinema2-regi.png) | [kép](app/basic-3d-cinema2-alkony.png) | [kivágás](crops/basic-3d-cinema2-cinema-close.png) | [kivágás](crops/basic-3d-cinema2-bridge-close.png) | [kivágás](crops/basic-3d-cinema2-roads-close.png) | [JSON](app/basic-3d-cinema2-world-samples.json) |
| basic-3d-cinema3 | [kép](app/basic-3d-cinema3-regi.png) | [kép](app/basic-3d-cinema3-alkony.png) | [kivágás](crops/basic-3d-cinema3-cinema-close.png) | [kivágás](crops/basic-3d-cinema3-bridge-close.png) | [kivágás](crops/basic-3d-cinema3-roads-close.png) | [JSON](app/basic-3d-cinema3-world-samples.json) |

Kontroll: a Holdstég 3×3 nyílt vize/stégnyílásai a távoli képeken; a vízszakadék a roads-close kivágásokon. A Basic és Extended Kertmozi 1/2 négy oldali páros/nem páros kapuját a 32 esetű surface teszt külön ellenőrzi. A teljes világpart és UV a kamera és preview változásakor újrahasznosul (coast teszt); a 3D falon a megadott WebP teljes mélysége látszik.

A forest sablonok csak a közös SVG-parser publikus nevének forrásujjlenyomata miatt regenerálódtak; mind a 31 geometriai payload SHA-256-a változatlan: [jegyzék](template-payloads.json).

A korábban commitolt Alkony II kontroll Régi 2D és 3D képe is byte-azonos RGBA eredményt ad: [baseline-összevetés](classic-baseline.json).

A külön B commit [mérési jegyzéke és nyers exportjai](lag/README.md), valamint a [végső helyi ellenőrzés](verification/technical-final.log) itt érhetők el. Kamera: INCONCLUSIVE; fizikai elfogadás: PENDING, USER ONLY.
