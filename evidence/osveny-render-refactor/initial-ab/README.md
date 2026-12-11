# Első teljes A/B — megőrzött regressziós bizonyíték

Forrás: `82c1eb0231551e62791e189f62e2074337686605`. Ugyanazon pálya, 820 művelet/ág, 82 csoport, minden sor n=10. A [manifest](measurement-provenance.json) az eredeti forrást és időablakot rögzíti; a nyers exportok változatlanok.

Ez a kör a shell/kamera javulása mellett tartalmas belépési és lerakási regressziót igazolt. Az 50 utas útlerakás mediánja 331→1669 ms, az állomásé 477→3231 ms volt. A későbbi javítások nem írják felül ezt az adatot. A végleges jelölt adatai a szülőmappában lesznek. Mindkét kör software/JIT/proot kontroll, nem telefonos elfogadás.
