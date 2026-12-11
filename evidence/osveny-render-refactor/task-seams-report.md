# Ösvény varratvizsgálat — végleges szoftveres bizonyíték

A szoftveres fedettségi és vízregresszió teljesült. A telefonos elfogadás **PENDING, USER ONLY**, a prompt §4 szerint. A közvetlenül megtekintett privát referencia: `/storage/emulated/0/Pictures/Screenshots/Screenshot_20261211-053523.png`. Ennek hosszú telefonos csíkját a software fixture nem reprodukálta; a referencia nincs a repóba másolva.

Forrás: `7e9862b2b05dc3bb891d3a0f1daf5253a31760b7`, teljes production-ujjlenyomat `b4387da71fcd1c54066e5d6d9e8c12b0382808cb4023057afbbe07289e17c2ec`. A [manifest](measurement-provenance.json) minden lib/asset és pubspec fájlt azonosít. A képek ezen a production-forráson készültek; a CI-publikációs javítások utáni forráson újragenerálva és ismét közvetlenül megtekintve.

A [hám](../../test/milestones/render_refactor_seams_test.dart) valódi ForestGround-ot rajzol: Kertmozi 3×3 (3,4), Vámpírkastély 3×3 (6,4), Holdstég 3×3 (9,4), egyenes, kanyar és szurdok. Kamera: 420 logikai pixel, DPR 2,75, tört eltolás. Nézetek: 3D Alkony 0,75× és 1,17×, külön Holdstég-kamera, 2D Alkony, Basic és Régi artwork. Régi és új ugyanazt a geometriát és kamerát kapja; az új ág `terrain_mode=prepared` visszajelzése kötelező.

A [végső napló](ci-owner-closure.log) a23 sikeres lezáró teszt között tartalmazza a frissen újragenerált hatnézetes varratvizsgálatot. A [korábbi35-tesztes kivonat](seams/final-software.log) történeti kontroll marad. Ubuntu/proot ARM64, Flutter test debug/JIT software Skia; nem Android profile vagy fizikai kijelzés. A textúrázott, artwork nélküli terep a közös, egyszer kitöltött világkoordinátás textúramaszkhoz mérhető. Két pixellel erodált száraz belső maszk, összesített RGB-eltérés >40:

| Nézet | Régi eltérés | Új eltérés | Száraz minta |
|---|---:|---:|---:|
| 3D 0,75× | 10 | 0 | 172770 |
| 3D Holdstég | 3 | 0 | 179253 |
| 3D 1,17× | 11 | 0 | 376349 |
| 2D | 0 | 0 | 535996 |
| Basic | 12 | 0 | 268342 |

A negatív kontroll beszúrt vízszínű és 50%-ban vízzel kevert száraz pixelt, valamint feltöltött valódi vízmintát is felismer. A régi háttérszínű vízminták száma sorrendben 69349/69039/55271/46683/59520; megváltozott minta minden nézetben **0**. A tényleges gorge waterCuts-ból 51/144/185 minta, a külön Holdstég-kamerán a kapu körül 483 minta ellenőrzött. A Basic kontroll nem tartalmaz gorge hidat. Nincs általános maszkfelnagyítás, belső stroke, új textúra vagy asset-újrarajzolás.

Azonos koordinátájú 160×160 kivágás minden nézetnél az első régi eltérés köré központosítva: `probe-old-detected-crop`, `probe-new-detected-crop`, `texture-oracle-detected-crop`. A `solid-mask` és `fragment-edges` a fedettséget és a fragment/clip éleket mutatja. Közvetlenül megtekintett végső bizonyítékok:

- [0,75× régi](seams/3d-z075-probe-old-detected-crop.png) / [új](seams/3d-z075-probe-new-detected-crop.png).
- [1,17× régi](seams/3d-z117-probe-old-detected-crop.png) / [új](seams/3d-z117-probe-new-detected-crop.png).
- [Basic régi](seams/3d-basic-old-crop.png) / [új](seams/3d-basic-new-crop.png).
- [Régi artwork régi renderer](seams/3d-classic-old-crop.png) / [új renderer](seams/3d-classic-new-crop.png).
- [Holdstég és nyitott víz teljes új képe](seams/3d-dock-new.png).

A fixture hidegen elérte a 3000 görbeminta-korlátot, ezért egy konzervatív komponens-fallback készült. A korábbi 30000-es trialhoz képest a hatállomásos 2D előkészítés 372→83 ms a célzott képi kontrollban, változatlan 1116 éllel. A Basic kontroll 1045 élt ad. A korábbi84ada91-forrású35-tesztes körben ugyanez a 2D fixture 116 ms, az öt hideg Alkony nézet 78–298 ms volt, az él- és pixelkontrollok változatlanok. A mostani lezáró kör2D fixture-je71,5ms volt, változatlan1116 éllel. Ezek nem önálló vagy fizikai sebességmérések; a végső teljes műveleti A/B külön fut. A chunk-számlálók ilyenkor hiányosak (`terrain_chunk_counts_complete=false`); a nulla chunk nem nulla munkát jelent. Ez a költség nyitott teljesítménykockázat, a telefonos 25%-os cél nincs igazolva. A teljes műveletek n=10 A/B-je külön adatállomány.

A vízpixelek önmagukban nem bizonyítják a teljes part/UV/normál/út/hit paritást. Ezt a [szigorított 5/5 geometriai oracle](terrain-oracle-final.log), a független frozen legacy sampler, a merge/split/lyuk tesztek, a Basic/Extended 2D/3D útillesztés és a 2D peremteszt egészíti ki. A sűrű 24 elemes komponens módosítása után a távoli nézet **minden** végső partrekordja azonos marad; a kontúr és UV két egymást követő edit után is folytonos.

Reprodukció: `RENDER_SEAM_EVIDENCE=1 flutter test test/milestones/render_refactor_seams_test.dart`, helyben kizárólag Ubuntu proot alatt. A PNG-k és az összesítések nem helyettesítik a tulajdonosi telefonos próbát.
