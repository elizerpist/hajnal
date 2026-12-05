# Erdő V5 helyi ellenőrzés

Alap: `e6a555736da221188451c5e8032c7a7fc9ba614a`, `origin/build/starter`.

- A két eredeti képhiba reprodukciója: `v5-baseline/README.md` és a hitelesített mérések és renderelt képek.
- Javított képnéző- és kártyaperemek: `v5-fixed/README.md`; 4 DPR, négy fotó, portré és fekvő geometria.
- Képernyő-, elsőképkocka- és terhelési render: `v5-page/`, `v5-board/`, `v5-load/`.
- A két grafikaellenőrző hibamentesen lefutott Ubuntu alatt; 9 útváltozat, 6 állomásrajz, 18 kapu és 4 kártya, illetve 6 kameraterv két vetületben.
- `scripts/ci_verify.sh`: formázás és Flutter elemzés hibamentes; a teljes Flutter-csomag 616 tesztje sikeres. A generált Drift-kód és a 17-es séma exportjának egyezése is sikeres; a teljes parancs 0 kilépési kóddal zárult.
- Külön widgetpróba: mind a 16 motor/nézet/vetítés/kártya kombináció; négy összekötött állomásról a négy megfelelő fotó megnyitása; szemantikus kijelölés és törlés rejtett kártyákkal.
- A külön aláírt APK-n végzett natív rátelepítési és újraindítási próbák és a kiadás eredménye a pontos commit GitHub Actions HUMAN-futásában követhető; a commit elkészítésekor még függőben vannak.
