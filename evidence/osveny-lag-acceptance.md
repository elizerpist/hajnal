# Ösvény célzott lagkör

Alap: `63ee2f9610516f5ac19112e2e62a657bb784eaa6`. Új worktree: `.worktrees/osveny-lag`, kezdetben tiszta; ág: `feat/osveny-lag-20261210`. A félkész `alkony-map` worktree érintetlen marad. Diagnózis/javítás kerete: 2026-12-10 13:19:42–14:19:42 UTC. Forrás: a felhasználó öt pontja, a `ca09fa3` terv B/E/D része és a journal releváns lagrészei. Grafikai scope nincs.

Architektúra: a mérési állapot, időkorlát, műveletazonosító és korlátos szöveg egyetlen gazdája a meglévő `BoardDiagnostics`. A konzol csak start/stop/copy intentet ad; a route tulajdonolja a meglévő engine-frame adapter regisztrációját. A controller/store/DB írási út változatlan. A kamera és a rendergeometria meglévő gazdái adják a szakaszadatokat; nincs második cache vagy renderer. Az előkészítés és a renderelő nagy fájljaihoz csak mérési pontok kerülnek. A boundary-suite külön ellenőrzi a tiltott függőségeket és a mérési állapot egyetlen gazdáját.

| ID | Forrás | Terület | Elfogadás | Igazolás | Állapot |
| --- | --- | --- | --- | --- | --- |
| L-01 | 1 | Git/worktree | tiszta tesztelt alap; grafika kizárva | SHA/status/diff | DONE |
| L-02 | 2 | diagnosztika/konzol | kézi ≤20s; pan/zoom/place; idle néma; művelet+revízió; szakaszok és hiányok; UI/raster külön | unit/widget/boundary | DONE |
| L-03 | 2 | helyi fixture | 8/50 út, azonos 4 állomás; 1×/2×; cél 10 művelet; azonos/eltérő lefedettség; nyers adat | reprodukálható Flutter fixture | DONE |
| L-04 | 3 | egy célzott próba | csak bizonyított ok; azonos visszamérés; visszavonás nyereség nélkül; ≤60perc | előtte/utána és döntés | DONE |
| L-05 | 3 | render/hit-test | 2D/3D út/állomás/célpont sértetlen | meglévő pixel/kamera/célpont regressziók | DONE |
| L-06 | 4 | közös journal | alap/jelölt SHA, minta/környezet/eredmény/nyitott/telefonlépések, nyers adatok; commit+push | távoli commitlink | DONE |
| L-07 | 5 | normál HUMAN | rendes kapuk; pontos SHA; aláíró/package/versionCode ellenőrzés; APK/hash/közvetlen letöltés | Actions + helyi fájl | PARTIAL |

Fizikai elfogadás: PENDING, USER ONLY. ADB: nincs eszköz; a helyi szoftveres teszt nem telefonos profil vagy fizikai késés.

Helyi eredmény: 2×(120 gomb + 80 kamera) = 400 sikeres rajzbeadás; 2×8 mérési teszt zöld. A végleges célzott regressziós és boundary-kör 106/106 tesztje zöld, a teljes analyze tiszta. A 2D/3D pixel-, port-, célpont- és asset-hibakontrollok átmentek; a konzol képét közvetlenül ellenőriztem. Nincs optimalizálási próbálkozás, mert a változatlan lefedettségű scene-mediánok <1 ms értéke nem igazol fő okot. A helyi fixture minden meleg gombműveleténél az összes megkísérelt kép rajza sikeres. A natív smoke-hám új startgomb-hívásai helyben nem futtathatók ADB nélkül; a rendes HUMAN-kapu futtatja őket. Részletek: [mérés](osveny-lag/README.md), [regresszió](osveny-regression-final.log), [analyze](osveny-analyze-final.log).

Átadás: alkalmazás/build SHA `afe7caccf9cee652151732fc7fbf370d3afa5ab1`, Actions 48562872811 attempt1. Verify 1004/1004 és build-human zöld. A normál HUMAN APK a Download/fluvi mappában, hash/package/signer/versionCode ellenőrzött: [bizonyíték](osveny-lag/delivery/verified.json). L-07 PARTIAL kizárólag a még futó human-apk Android CI miatt; a kért aláírt mérős APK elkészült és átadható. A fizikai elfogadás a felhasználó feladata marad. Diagnózis/implementáció: 41p22s; további mérési vagy optimalizálási kör nincs.
