# HUMAN 429 utáni jelölt – build előtti ellenőrzőlista

Forrás: a 2026-12-12-i felhasználói kérés és a 48905935759 futás. A változtatás a kiadási eszközökre korlátozódik; az alkalmazás és mentéseinek gazdája változatlan. Az aláírt build egyetlen gazdája továbbra is a `build_signed_human.sh`, az ellenőrzés és a foglalás meglévő workflow-kapuja megmarad. A Gradle-cache tulajdonosa az eredeti `actions/setup-java`; az újrapróbálkozás nem hoz új adattárat, függőséget vagy alternatív buildet.

| ID | Forrás / kódterület | Elfogadás | Ellenőrzés | Állapot |
|---|---|---|---|---|
| H1 | kérés; 96e1a33 appforrás | az appkód és assetek azonosak, régi foglalás sértetlen | git diff, GitHub draft | DONE |
| H2 | kérés; HUMAN workflow | megbízható Gradle-cache; minden kötelező kapu aláírás előtt | workflow-teszt és CI | PARTIAL |
| H3 | kérés; build script | kizárólag Maven Central 429 esetén legfeljebb három kísérlet, 30/60 s késleltetéssel | mock alapú shell-tesztek | DONE |
| H4 | kérés; exact-SHA draft | új SHA, új draft és egyetlen dispatch, versionCode 133 | GitHub draft és futás | PARTIAL |
| H5 | kérés; aláírt HUMAN | régi package és signer, pontos SHA, letölthető APK és SHA-256 | workflow artifact-ellenőrzés és letöltés/hash | NOT DONE |

H4–H5 a pre-build commitban természetesen függőben marad, az élő futás igazolja őket; ez a dokumentum nem állítja előre a build sikerét.
