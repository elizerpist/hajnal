# Napi reflexió v2 · grafikai referenciák

A Hangulat és a Gyakorlat ugyanazt az átlátszó hajnalmotívumot használja. A levélkeret helyett több levegős gerinc és puha fényvonal van. Az SVG alja a CTA mögött fut ki átlátszóba; ne kapjon átlátszatlan alsó panelt, és ne vágd el a CTA felső szélén. Az alapszín az app témájából jön. Az írófelület mögött nincs tájdísz.

| Színszerep | Rózsaszín alap | Hűvös ellenőrző minta |
|---|---|---|
| `sky-rose` | `#EED8E7` | `#DFE9F4` |
| `dawn-peach` | `#F4D6CF` | `#F1DCDC` |
| `ridge-far` | `#D9CCE9` | `#CCDCEE` |
| `ridge-near` | `#E1D2E8` | `#D6E4F0` |
| `horizon-light` | `#ECC2C2` | `#E2B8C2` |
| `contour-light` | `#FCF3FA` | `#F2F9FF` |
| `contour-soft` | `#F9EDF6` | `#EDF6FD` |
| `wave-accent` | `#AF93D2` | `#7E9FC3` |
| `wave-muted` | `#CDB9DF` | `#B1C6DF` |

Az első négy szerepnél ugyanazt a színt kapja a `-start` és a `-end` gradient stop; a végpont áttetszősége maradjon nulla. A fényvonalak és a két hangdísz-szerep `stroke`. Az azonosítókat a témázás használja; ha a meglévő színadapter nem kezeli a gradient stopokat, készíts palettánként előre színezett vektorváltozatot, vagy cache-elt palettacserét. A hűvös oszlop ellenőrző minta, nem új profilválasztó. A hangkártyamotívum dekoráció, nem hangadat vagy lejátszási pozíció.

Az öt PNG ugyanaz az elfogadott koncepció, mint a beszélgetésben. A tappolható lépésjelző viselkedése a friss implementációs promptban szerepel; az nem olvasható ki egy statikus PNG-ből.
