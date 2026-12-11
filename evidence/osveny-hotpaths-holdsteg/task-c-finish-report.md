# C folytatás – Holdstég-lerakás és a review lezárása

Alap: `89bb545fd88e2a2fe2a9ef8b15302a9eb2ce51e8`; meglévő közös munkafa, kizárólag a C-fájltulajdonosi határon belüli folytatás. Forrás: a jóváhagyott `docs/implementation/merfoldkovek/HAJNAL_OSVENY_KAMERA_LERAKAS_HOLDSTEG_PROMPT.md` §4, `evidence/osveny-hotpaths-holdsteg-acceptance.md` architektúrakártya és C01–C07, `task-c-{investigation,report,review}.md`. A Flutter-specifikáció §5 az elnyert/bemutatott jutalom külön tartós állapotát védi. A részletes specifikáció §9 és a közvetlenül megnyitott `docs/references/source-of-truth/haladas_naptar_stat.png`, valamint a valódi `html-prototypes/app-shell/index.html` mérföldkő-galéria és `water_page.dart::_sizeButtons` ellenőrizve. Nincs új grafikai terv vagy prototípusmásolat.

## Tulajdonosi és újrahasználati kapu

A jóváhagyott architektúra változatlan: egy `PathRules` jelöltkereső; a mentett állapot és az atomikus revízióellenőrzés egyetlen írási gazdája a repository `_deploy` tranzakciója; a feature-állapot és a legfeljebb egyszeri frissítés/újrapróbálás gazdája a controller. A UI kizárólag a kapott immutable méretstátuszt jeleníti meg és intentet továbbít. A folytatás ezt a meglévő mechanizmust használja; nincs második kereső, logger, mentési út vagy új vizuális token. A nagy controller/repository meglévő feladatköre megmarad; ez a kör csak az állomáslerakás korlátozott retry/hibaok határát érinti.

## Igazolt probléma és változás

- **P1:** a két endpoint közötti `strictRevision` eltérés megszűnik. Minden megadott, elavult `expectedRevision` `staleRevision` eredményt ad az írás és az azonos kulcsú idempotens siker előtt. Az azonos kulcs friss vagy nem megadott revízióval továbbra is idempotens, nincs új insert vagy revíziónövelés.
- A főszál friss natív RED-je igazolta a valódi problémát: `stale-red-recovered.log`, a non-revisioned ágban várt `staleRevision`, ténylegesen null ok; a revisioned kontroll átment. A korábbi `stale-red.log` hibás road-fixture miatti kimenetét ez a meaningful RED váltja fel.
- A két controller most ugyanazt a lokális `deployWithFreshRevision` mechanizmust használja: kizárólag typed `staleRevision` esetén tölt frisset, csak ténylegesen új revíziónál próbál még egyszer; az endpoint az új snapshot revízióját kapja. Nincs második retry-szabály vagy korlátlan újrapróbálás.
- A főszál `controller-retry-red.log` próbája a production retry-javítás előtt 4 siker / 2 valódi kudarc: a non-revisioned út csak egyszer kérte a repositoryt, a stale utáni siker hiányzott; a revisioned kontroll átment.
- A korábbi munkamenet **P2**-javítása megmarad: a repository korai visszautasítási sora a tényleges typed okot exportálja, a nem futott jelöltpassz számlálói null értékűek. Mindkét controller elutasítási sora a kapott typed okot viszi tovább, új logger vagy kitalált mérés nélkül.
- Új regressziók: mindkét API elavult/friss/meg nem adott azonos kulcsú revíziója; két controller tényleges repositoryból eredő missingRoot/stale trace-e, ismételt verseny esetén legfeljebb két kérés; méretválasztó frissülése elavult topológia után automatikus méretváltás nélkül; compact/fullscreen 1.8-as szövegnagyítás.
- A régi v4 konkurens nullable kompatibilitásteszt már az új explicit revíziós szerződést ellenőrzi: egy commit, a másik elavult kérés elutasítva; friss revízióval a másik állomás utána lerakható, nem átfedve.

## Követelményállapot a részfeladat határán

| ID | Forrás / kódterület | Elfogadási feltétel | Igazolás | Állapot |
|---|---|---|---|---|
| C01 | §4 / `PathRules` | exact-only wrapper, régi sorrend és RNG-választás | mentett exact oracle, every-index repository kontroll, boundary | PARTIAL – főszál friss natív ellenőrzése függő |
| C02 | §4 / `PathRules` | bounded kapcsolható és determinisztikus szabad-port fallback, kamerafüggetlen | edge-root és single-hole fixture, pan/zoom/offscreen | PARTIAL – főszál friss natív ellenőrzése függő |
| C03 | §4 / controller+repo | preview csak sikerrel veszhet el, stock/tile érintetlen | siker/trigger-rollback mindkét controlleren | PARTIAL – főszál friss natív ellenőrzése függő |
| C04 | §4 / typed result | full/fragment/port/root/recovery/geometry/size/stale elkülönül | két API-s typed mátrix és stale/idempotence regresszió | PARTIAL – meaningful stale RED igazolt, GREEN függő |
| C05 | §4 / controller+UI | méretenkénti elérhetőség, tiltás, nincs méretváltás | stale size-fit teszt, compact/fullscreen widget 1.0/1.8, reprezentatív screenshot | PARTIAL – widget/screenshot főszálon függő |
| C06 | §4 / store+controller | közös kereső és retry, azonos typed ok/trace | boundary, két valós repo-controller út és recorder | PARTIAL – meaningful retry RED igazolt, GREEN és teljes boundary függő |
| C07 | §4 / repository | atomikus megőrzés, jutalom csak valódi elérésnél | before/after signature, race és trigger rollback | PARTIAL – főszál friss natív ellenőrzése függő |

## Ellenőrzési átadás

A részfeladat nem futtat Flutter/Dart CLI-t a megosztott környezet ütközésének elkerülésére. A főszál sorosan futtatja a formattert, a friss RED/GREEN próbákat, a teljes C és kapcsolódó régi regressziókat, a teljes architecture suite-ot és az analyze-t; a screenshotot közvetlenül meg kell nyitni. Nincs commit, push vagy build ebben a részfeladatban. Teljes C megfelelés vagy APK-átadás ebből a riportból nem állítható.

## Parent helyi lezárás

A főszál célzott futásában68 domain/repository/controller eset sikeres; a javított, valódi fonttal futó méretválasztó4/4 PASS. Teljes boundary60/60 PASS és teljes analyze tiszta; schema-v18/generált DB változatlan. A teljes minden-feature regresszió a végleges SHA online pre-build kapujában következik, nem állítunk helyi teljes-suite sikert. A Holdstég-panel PNG közvetlenül ellenőrizve. Telefon: PENDING, USER ONLY.
