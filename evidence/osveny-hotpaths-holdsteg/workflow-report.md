# Manuális HUMAN tesztjelölt – workflow szerződés

Forrás: `docs/implementation/merfoldkovek/HAJNAL_OSVENY_KAMERA_LERAKAS_HOLDSTEG_PROMPT.md` §5 és `evidence/osveny-hotpaths-holdsteg-acceptance.md` architektúrakártya. Ez kizárólag workflow/script munka; nincs alkalmazás-, domain-, Dart-teszt- vagy journal-módosítás.

A build és signer egyetlen gazdája az inline normál buildből kiemelt `scripts/build_signed_human.sh`; a draft létrehozása és célpontvédelme szintén közös helper. A normál release-kapu és a normál run-number alapú versionCode megmarad. A manuális workflow pontos SHA-ja a dispatch esemény SHA-jával egyezik; csak a kijelölt feature ágon indulhat, és előbb egyszer futtatja a forrás/séma CI-t. A build után kizárólag az elkészült artifact ellenőrzése és draft feltöltése történik. Új publikálási mechanizmus nincs.

| ID | Forrás | Tulajdonos | Elfogadási feltétel | Ellenőrzés | Állapot |
|---|---|---|---|---|---|
| WF01 | §5.1–3 | candidate workflow / validate helper | pontos teljes SHA, kézi esemény, feature ref, első attempt; CI egyszer a build előtt | Python boundary + tényleges shell inputteszt | DONE |
| WF02 | §5.3 / ARC | build helper + normál workflow | egyetlen közös main.dart profile signer/build; normál flag és run number megmarad | Python shell próba, normál diff | DONE |
| WF03 | §5.3 | draft/stage helpers | draft/célpont/immutabilitás fail-closed, signer változatlan | Python hibaforgatókönyvek + meglévő release-próbák | DONE |
| WF04 | §5.4 | artifact helper | hu.elizerpist.hajnal; kért versionCode ≥130; trusted signer; pontos SHA és hash | tényleges shell próba fake Android eszközökkel | DONE |
| WF05 | §5.3–4 | candidate workflow | nincs emulátor, post-build forrásteszt, Pages, publikálás, visual gate | Python boundary | DONE |
| WF06 | felhasználói scope | candidate workflow | csak saját workflow-fájl push regisztrál, minden job kézi; nincs build/starter push | Python boundary + operációs előírás | DONE |

A helyi próbák nem futtatnak Flutter CLI-t vagy APK-buildet. Online regisztráció, dispatch és HUMAN-build a parent végleges commitja után következhet; ezek itt nem igazoltak.

## Helyi ellenőrzés

- RED: az új hatpróbás Python suite az implementáció előtt a hiányzó workflow/helpers miatt elbukott. GREEN: `python3 scripts/test_human_candidate_workflow.py`, 6/6 sikeres. Valódi shell helper fut, kizárólag ideiglenes fake Flutter/Android/GitHub eszközökkel; nincs APK-fordítás.
- `python3 scripts/test_release_candidate.py`: 3/3 sikeres. A meglévő `test_release_tools.py` 25 esetéből 22 sikeres Termuxban, három kizárólag a hoston hiányzó `javac` miatt hibás. Ezt a három JVM-próbát változatlan forrással Ubuntu/proot alatt megismételve 3/3 sikeres.
- A négy helper és `ci_verify.sh` `bash -n` ellenőrzése sikeres; `git diff --check` tiszta. Mindkét workflow YAML-ként közvetlenül feldolgozva sikeres az Ubuntu meglévő Python/YAML környezetében.
- A normál `human-apk` és `publish-reviewed` job teljes szövege a HEAD-hez képest bájtról bájtra változatlan; a `verify` változatlan. A `build-human` csak a közös build- és drafthelper hívására váltott. A normál build összes profil/entrypoint/dart-define flagje megmarad. A kulcs sikeres és hibás build után is törlődik.
- Nem indult valódi `scripts/ci_verify.sh`, Flutter, build, commit, push vagy dispatch. A végleges SHA teljes forrásellenőrzése és online státusza a parent feladata.

## Parent operáció, kizárólag a végleges forrás/journal commit után

1. A végleges feature ágat pushold; `build/starter` változatlan. Az új fájlra szűrt push csak regisztráció: egyetlen jobja `workflow_dispatch` feltétel miatt kimarad, nincs forrás-CI vagy APK-build. A normál release workflow ezen az ágon nem indul pushra.
2. Read-only ellenőrzés: `gh api repos/elizerpist/hajnal/actions/workflows/human-candidate.yml --jq '{id,state,path}'`, továbbá `gh run list --workflow human-candidate.yml --branch feat/osveny-hotpaths-holdsteg --event push`. A regisztrációs run jobjainak kihagyottnak kell lenniük. A puszta helyi YAML létezése nem bizonyít online indíthatóságot.
3. Rögzítsd a végleges teljes SHA-t. Pontosan egy kézi indítás:

```bash
candidate_sha="$(git rev-parse HEAD)"
gh workflow run human-candidate.yml --ref feat/osveny-hotpaths-holdsteg \
  -f source_sha="$candidate_sha" -f version_code=130
```

A paraméter nem enged rövid SHA-t, eltérő checkout/event SHA-t, más refet, push eseményt, újraindított attemptet vagy 129-nél nem nagyobb versionCode-ot. A felső Android-határ 2100000000; vezető nullák és nem egész értékek elutasítva. Már feltöltött HUMAN APK esetén új ellenőrzés/build sem indul. Ne indítsd ugyanennek a SHA-nak a normál workflow-ját vagy második kézi körét.

4. A sikeres run csak draftot hagy: `hajnal-s0-<SHA12>`, benne `hajnal_S0_HUMAN_<SHA12>.apk`, `candidate.json`, `hajnal-human-artifact.json`. A harmadik fájl a tényleges APK package/version/signer/hash adatait és a teljes forrás SHA-ját tartalmazza. A draft nem publikus letöltés; jogosult GitHub-hozzáférés kell. Példa a parent helyi letöltésére:

```bash
gh release download "hajnal-s0-${candidate_sha:0:12}" \
  --pattern "hajnal_S0_HUMAN_${candidate_sha:0:12}.apk" \
  --pattern hajnal-human-artifact.json --dir /storage/emulated/0/Download/fluvi
```

Ezután csak fájl/hash/csomag/link ellenőrzés és átadás engedélyezett; új teszt, build, install, journal-commit vagy publikálás nem.

## Regisztrációs és hozzáférési korlát

A [GitHub kézi indítási dokumentáció](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow) a default branchen lévő workflow-t és írási jogosultságot írja elő. Az [eseményreferencia](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_dispatch) azt is rögzíti, hogy a már legalább egyszer lefutott workflow API/CLI útján más branchre indítható. A feature push regisztrációját ezért ténylegesen ellenőrizni kell; nem állítjuk előre, hogy a kihagyott jobos run elegendő lesz. Ha a regisztráció/dispatch 404/422-vel elutasított vagy a secrets-hozzáférés hiányzik, a pontos hibát kell átadni és megállni. Ez a feladat nem enged defaultbranch-módosítást, build/starter push-t, publikus release-t vagy másik APK-val helyettesítést.
