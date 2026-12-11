# Manuális HUMAN candidate – lezáró tooling review

Forrás: `HAJNAL_OSVENY_KAMERA_LERAKAS_HOLDSTEG_PROMPT.md` §5; a korábbi `workflow-report.md` operációs leírását az alábbi pontosítások felülírják. A review kizárólag workflow/shell/Python toolingot érintett; Flutter/Dart CLI, build, commit, push, dispatch vagy GitHub-írás nem történt.

## Javított, bizonyított hiba

Az első változat csak a már feltöltött APK-t védte. Ha a build sikerült, de a feltöltés meghiúsult, ugyanarra a SHA-ra új dispatch ismét forrás-CI-t és buildet futtathatott. A candidate most a CI előtt egyetlen `hajnal-human-reservation.txt` assetben lefoglalja a teljes SHA-t és a run ID-t. Másik run foglalása, hiányzó draft, sikertelen foglalásfeltöltés vagy meglévő APK esetén még a CI előtt megáll. A rerun attempt külön továbbra is tiltott. A foglalást hibánál sem szabad törölni újrapróbálkozáshoz.

A normál release-kapu változatlan. A közös signer/build helper ugyanazt a profile `lib/main.dart` APK-t, meglévő dart-define kapcsolókat és normál run-number alapú verziózást használja. A build után a candidate kizárólag a fájl aláírását, hash-ét, csomagját, verzióját és beágyazott commitját ellenőrzi, majd a draftba feltölti. Nincs emulator, új forrás-CI, Pages vagy publikálás.

## Tényleges GitHub előfeltételek

- Read-only API: a default branch `main`, SHA `b302ce18f5e64ce221e3bc31002b5ccb55fef119`; nincs rajta `.github/workflows/`. Mégis regisztrált, másik ágon futó workflow-k vannak. Példa: a `hajnal-ci.yml` sikeres kézi feature-branch futása [48507386899](https://github.com/elizerpist/hajnal/actions/runs/48507386899). Ez tényleges repo-előzmény, nem a candidate előzetes online igazolása.
- A GitHub [eseményreferenciája](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_dispatch) szerint egyszer már futott workflow más branchre API/CLI útján dispatch-elhető. Ezért a candidate saját fájljára szűrt feature push egy kihagyott jobos regisztrációs runt hoz létre; nem buildel és nem futtat forrás-CI-t. Ezt push után az API-val ellenőrizni kell. Az új candidate a review idején még nincs regisztrálva.
- A GitHub [release API-ja](https://docs.github.com/en/rest/releases/releases#create-a-release) workflow-módosítást tartalmazó célponthoz `workflow` jogot kér; a futás `GITHUB_TOKEN` tokenje ilyet nem kaphat. Ezért a pontos SHA draftját az operátor helyi hitelesítéssel, **dispatch előtt** hozza létre. A candidate hiányzó draftnál megáll, nem próbál jogosultságot bővíteni. A helyi `gh auth status` ellenőrzés szerint `elizerpist` aktív tokenjén már megvan a `repo` és `workflow` scope; tokenérték nem került kiírásra. Új secret vagy scope nem kell.

## Parent runbook – kizárólag a végleges forrás/journal commit után

Az alábbiak jövőbeli operátori parancsok, a review nem hajtotta végre őket. `build/starter` és `main` változatlan marad. Bash szükséges a SHA-részlethez.

1. A végleges journal és forrás commitja után pushold csak a feature ágat. Rögzítsd a SHA-t; nézd meg a regisztrációs runt és annak kihagyott jobját:

```bash
candidate_sha="$(git rev-parse HEAD)"
git push origin HEAD:feat/osveny-hotpaths-holdsteg
workflow_id="$(gh api repos/elizerpist/hajnal/actions/workflows/human-candidate.yml --jq '.id')"
gh run list --workflow "$workflow_id" --branch feat/osveny-hotpaths-holdsteg --event push --json databaseId,headSha,status,conclusion
```

Válaszd ki az ehhez a SHA-hoz tartozó regisztrációs run számát `registration_run_id` változóba; `gh run view "$registration_run_id" --json headSha,event,jobs` mutassa a helyes push SHA-t és a kihagyott candidate jobot. Ha nincs regisztráció, 404/422 van, vagy váratlan job futott, állj meg és linkeld a pontos blokkot. Nincs defaultbranch kerülőút vagy automatikus második indítás.

2. A meglévő helperrel, a helyi jogosult `gh` credentiallel készítsd elő a draftot. A notesban szereplő run itt a valós regisztrációs run; az éles build tulajdonosát később a reservation asset rögzíti.

```bash
GITHUB_SHA="$candidate_sha" GITHUB_RUN_ID="$registration_run_id" \
  GITHUB_SERVER_URL=https://github.com GITHUB_REPOSITORY=elizerpist/hajnal \
  bash scripts/prepare_human_draft.sh
gh release view "hajnal-s0-${candidate_sha:0:12}" --json isDraft,targetCommitish,assets
gh workflow run "$workflow_id" --ref feat/osveny-hotpaths-holdsteg \
  -f source_sha="$candidate_sha" -f version_code=130
```

Pontosan egy dispatch. A helper a már létező draftot csak validálja; közzétett vagy rossz SHA-ra mutató release-t nem fogad el. Dispatchkor a branch feje egyezzen az inputtal; az eltérő event/input/checkout SHA fail-closed. A teljes forrás- és séma-CI ugyanebben a runban egyszer, az egyetlen aláírt build előtt fut. A kiválasztott run `headSha`, `event`, `headBranch`, `runAttempt` és jobállapotait olvasással ellenőrizd. Bármely hiba után nincs automatikus rerun, új build vagy régi APK-val helyettesítés.

3. Sikeres build és feltöltés után csak artifact/letöltés-ellenőrzés és átadás:

```bash
tag="hajnal-s0-${candidate_sha:0:12}"
apk="hajnal_S0_HUMAN_${candidate_sha:0:12}.apk"
gh release download "$tag" --pattern "$apk" --pattern hajnal-human-artifact.json \
  --dir /storage/emulated/0/Download/fluvi
test -s "/storage/emulated/0/Download/fluvi/$apk"
sha256sum "/storage/emulated/0/Download/fluvi/$apk"
gh release view "$tag" --json assets --jq '.assets[] | select(.name | endswith(".apk")) | {name,url}'
```

A letöltött fájl SHA-256-a egyezzen a `hajnal-human-artifact.json` hash-ével. A JSON teljes commitja a végleges SHA, package `hu.elizerpist.hajnal`, versionCode `130`, entrypoint `lib/main.dart`, signer a `scripts/hajnal_signer.sha256` értéke legyen. Az aláírás valódi Android `apksigner verify` ellenőrzését a build helper végezte; helyben csak a letöltött exact fájl artifact-ellenőrzése megengedett. Ne fussanak új forrástesztek, install vagy journal-commit.

A közvetlen linket **a visszaadott `.assets[].url` mezőből** add: draft esetén az URL-ben `untagged-...` szerepelhet, nem szabad a tagből kitalálni. A [GitHub asset API](https://docs.github.com/en/rest/releases/assets#get-a-release-asset) a `browser_download_url` használatát írja le böngészőhöz. A draft a bejelentkezett tulajdonosnak/jogosultnak elérhető, nyilvános letöltés nincs. Read-only kontroll: a korábbi draft APK `862781222` assetjének hitelesített HEAD kérése HTTP 200 / `application/vnd.android.package-archive` választ adott; APK-letöltés nem történt. Az új assetre a siker után ugyanez a fájl/letöltés ellenőrzés végezhető. A helyi `/storage/emulated/0/Download/fluvi` fájl az Android fájlkezelőből szintén megnyitható. Ebben a toolkészletben nincs általános chat-fájlmegosztó feltöltő, a natív draft link a kézi tesztletöltés útja.

Az átadás: közvetlen asset link, pontos fájlnév, teljes forrás SHA, APK SHA-256, journal commit link; fizikai rátelepítés és próba `PENDING, USER ONLY`. Itt stop.

## Ellenőrzések és státusz

| ID | Forrás / kódterület | Elfogadási feltétel / módszer | Állapot |
|---|---|---|---|
| WF-F01 | §5.1–3 / candidate+validate | kizárólag kézi feature ref, teljes egyező SHA, első attempt; CI egyszer build előtt / Python+shell | DONE |
| WF-F02 | §5.3 / reservation | hibás vagy másik run foglalása, feltöltési hiba, meglévő APK megállítja a CI-t/buildet / célzott RED→GREEN shell próba | DONE |
| WF-F03 | §5.3 / build+normál workflow | közös signer és main.dart build, normál gate változatlan / shell, diff, meglévő release-próbák | DONE |
| WF-F04 | §5.4 / inspect+stage | csomag/verzió/SHA/signer/hash; build után csak artifact művelet / shell+boundary | DONE |
| WF-F05 | §5.3 / GitHub operáció | candidate regisztráció, jogosult előzetes draft, egy dispatch / végleges push utáni API | NOT DONE |
| WF-F06 | §5.4 / átadás | exact APK és metadata letöltve, hash és tulajdonosi link igazolva / post-build artifact ellenőrzés | NOT DONE |

- `python3 scripts/test_human_candidate_workflow.py`: 7/7 PASS. A reservation regresszió előbb elbukott az eltérő run és a feltöltési hiba esetein, utána ugyanazok zöldek. A próbák valódi shellt futtatnak ideiglenes fake Flutter/Android/GitHub programokkal.
- `python3 scripts/test_release_candidate.py`: 3/3 PASS.
- Mind a négy új shell helper és `ci_verify.sh`: `bash -n` PASS; `git diff --check` PASS. A két workflow YAML feldolgozása Ubuntu meglévő Python/YAML környezetében PASS.
- A teljes `test_release_tools.py` Ubuntu/proot futtatása: 25/25 PASS, a három JVM-próbával együtt (202,961 s). A tooling review nem indította a teljes `ci_verify.sh`-t; ez a végleges jelölt egyszeri online pre-build köre.

## Parent online tapasztalat a build előtt

A feature push18ca967 regisztrációja ténylegesen létrejött: run48694080212, megfelelő SHA, kihagyott job. A fájlnév szerinti GET workflow404-et adhat, mert a default main ágon nincs workflow; az aktív regisztráció workflow_id értéke a run API-jából kiolvasható. A numerikus449213307 GET aktív, helyes pathot ad, és a kézi feature dispatch ténylegesen működött. Ez nem igényelt defaultbranch-módosítást.

Az első source-only kapu run48694211889 eredménye1092 PASS/1 v5 UI-teszt hiba; a build/aláírás/feltöltés kimaradt. A magasabb méretpanel a teszt korábban eltett preview-közepét takarta. A test-only javítás a meglévő kameranyilat és az aktuális BoardCamera.project/cellAt szerződést használja, minden eredeti bezárás/lerakás/törlés assertion megtartásával. A helyi célzott RED után a javított forgatókönyv GREEN. Az első SHA nem kap rerunt, foglalása megmarad; a korrigált új forrás-SHA egyszer kapja a pre-build CI-t, az első és egyetlen aláírt APK előtt.
