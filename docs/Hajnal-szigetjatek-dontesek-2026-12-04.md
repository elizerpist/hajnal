# Hajnal – a szigetjáték tervezési jegyzete

2026. december 4.

Minden játékos az első pálya Kikötőjéből indul, akár tíz éve tiszta, akár most kezdte a felépülést. A szigetek ütemezése a játék kezdetétől eltelt naptári időt követi. A tisztaságszámláló a személyes tisztasági időt mutatja.

## A négy térkép

| Térkép | A szigetek megjelenésének feltétele |
|---|---|
| 1. mérföldkőpálya | 9 kis sziget az 1., 3., 7., 14., 21., 30., 45., 60. és 75. játéknapon. |
| 2. mérföldkőpálya | 9 kis sziget a 90., 105., 120., 135., 150., 165. és 180. játéknapon, majd 7 és 8 hónap elteltével. |
| 3. mérföldkőpálya | 20 kis sziget. A 9. hónapfordulótól a 20.-ig havonta, majd a 22., 24., 26., 28., 30., 32., 34. és 36. hónapfordulón. |
| Párhuzamos lépéspálya | Egy közös térkép a 12 nagy lépésszigetnek. Egy felépülési lépés kidolgozásához egy nagy sziget kapcsolódik. A lépésmunka későbbi appfejlesztés. |

A játékban összesen 38 időalapú és 12 lépésmunkához kapcsolódó sziget szerezhető meg. A következő mérföldkőpályát az előző teljesítése nyitja meg. Egy pálya akkor kész, amikor a Kikötőből minden szigetéhez vezet folytonos út. A zárt pályán időközben esedékessé vált sziget megvárja a pályaváltást. A kész térképekre vissza lehet lapozni és meg lehet nézni a saját építményt.

## Útlapkák, szigetek és képek

- A napi reflexió gyakorlatmezőjének kitöltéséért egy útlapka jár a közös készletbe. Lerakáskor a játékos választ az aktív mérföldkőpálya és a lépéspálya között.
- Minden szigethez tartozik egy előírt távolság. A sziget a tényleges megjelenésekor kap végleges helyet az adott térkép akkori, Kikötőből elérhető úthálózatához képest. Ha a távolság három, a legrövidebb megépíthető út pontosan három további lapkát igényel. A játékos bármelyik ágról építhet, kerülőt is választhat.
- A sziget a megjelenésétől látható. Az ajándékkép akkor nyílik meg, amikor elkészül hozzá az út. A következő sziget elhelyezése már az addigra kialakult hálózathoz igazodik.
- A játék tervezett alapja egy közös Dart-motor. Minden térkép saját témát kaphat. A 2026. december 5-i pontosítás szerint az első pálya hegyi tavas–erdős, a Kilátó tájával. A második pálya tengerparti. A homokos alaprajz az első pálya választható Basic megjelenése. Az erdei Extended motor és a Holdstég részleteit a [V4 fejlesztési terv](implementation/merfoldkovek/HAJNAL_ERDO_V4_IMPLEMENTACIOS_PROMPT.md) rögzíti.

A további témák, a szigetenkénti távolságok, a lépésmunka lezárásának részletei és a pályák teljesítése után járó napi jutalom nyitott kérdések. Korábbi ötlet az útlapkák forgatása és alakváltása a bejárt szigetek elérhetőségének megőrzésével, valamint megérkezéskor három rejtett ajándék közül egy kép kiválasztása. Képi irány az SVG-térkép és a saját humorú, szürreális vagy filmes hangulatú fotórealisztikus ajándékkép.

A fejlesztői változatban a tisztaság kezdődátuma teszteléshez szerkeszthető. A dátum zárolása külön kérésre kerülhet sorra.
