# HUMAN149 kiadási bizonyíték

Az APK teljes forrása `ac4f3fa23b132a3e1f03e0bf089521799a7926be`.
A teljes 11 pontos alkalmazáscsomag: `86c8236a29913811270eceeccda238a2ed754373`;
a két commit között csak két tesztfájl fontbetöltési setupja változott.
A teljes kiadási CI1779/1779 PASS. A nyilvános APK teljes letöltése a telefonra,
helyi hash és v2 aláírás ellenőrzése: PASS.

A `checks/small-red.log` szándékosan az eredeti CI-hiba piros reprodukciója.
A `small-green.log` ugyanannak az esetnek önálló, capture nélküli zöld futása.
A `font-targeted.log` 34/34 kapcsolódó eset, nem összeadandó az önálló esettel.
Az elemzés/formátum logok és a CI-összefoglaló az igazolt javításhoz tartoznak.
A gépi artifact-verification rögzíti a telefonos pontos fájlt és az átadás korlátait.
Új screenshot/native audit nem készült; a változatlan appkód vizuális bizonyítékai
az előző `evidence/human148-after/` mappában maradnak.
