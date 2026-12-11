# Második teljes A/B – megőrzött köztes regresszió

Forrás: `1940b55eb93608d3f959f53f1e50a7cd1022a8ba`. Ugyanaz a teljes hám, 820 export/ág, 82 csoport, csoportonként n=10. A [manifest](measurement-provenance.json) rögzíti az exact580 production-fájlt, ujjlenyomatot és kezdő/záró időket. Az összes megnevezett veszteség nulla, az új kamera világ/asset/kontúr/retained munkája nulla.

A sűrű Alkony útlerakás medián321→126ms, de a 3×3 állomás483→2007ms és a hideg tartalmas belépés1037→1772ms. Ez köztes, nem végleges jelöltmérés. A raw állomásablakban cache-hit ground mellett is megismételt prop-várások és túl nagy sikertelen terrain trial volt. Az utánuk következő ticket-extra proof és3000-es próbakeret javítása külön forráscommit; a végső teljes A/B a szülőmappában van.

Ubuntu proot ARM64, debug/JIT software Skia; nem telefonos/profile elfogadás. A nyers adatokat nem írtuk felül.
