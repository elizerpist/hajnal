# Basic 3D – közös képkocka, widgettesztes ellenőrzés

A kiinduló vizsgálat után, az alkalmazásképernyő egységes világazonosított keretének bevezetésével a valódi `WaterPage` és a valódi nyilak rendereléséből vett első képkockák. A hideg próba a két szélső útmező ki-, majd közvetlen cache-ürítés utáni belépését, nyitott és forgatott előnézetet, gombos lerakást és 2D–3D ellenpróbát követ. A JSON minden képkocka világkoordinátáit, maszkjait, céljait és a vetített útélek pixelmintáit is tárolja. A plusz és a lila keret a visszalépés első képén látható; a (7,9) cél pluszközepének RGBA értéke `[109,82,174,255]`, a mező első frame-en ugyanaz, mint nyugalomban.

A másik próba utolsó lapka gombos lerakásával éri el a Kertmozit. Az új revízió első képén és az első kameramozgás után a három új cél és keret látható. Ezek a Flutter widgetteszt képei, nem Android GPU-val készültek; az eredeti hibák oka és a készülékes megoldás ebben a körben nem igazolt.
