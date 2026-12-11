# Két telefonos próba – HUMAN v132

A fizikai tesztet a tulajdonos végzi. Saját pálya reset/import/törlés nélkül marad. A prepared (Új) renderer maradjon kiválasztva; a Régi/Alkony grafikát ne keverd a renderer kontrolljával. A szoftveres teszt nem Android rasterprofil. A kapott privát mentés/log nem kerül Gitbe.

## 1. Kamera: kártyák, utána szükség esetén víz

Alkony / Extended / 3D / fullscreen, azonos tele mentés, induló 1× zoom és kamera. Várd meg a világot, melegíts egy oda-vissza léptetéssel és zoommal. Nincs lerakás/képnyitás a kameraablakokban.

- A=Kártyák be, B=Kártyák ki (meglévő kártyagomb). Minden blokk előtt állítsd vissza ugyanazt a kamerát/1× zoomot. Sorrend **A B B A**, blokkonként külön rövid capture. A kapcsolás és bemelegítés a capture ELŐTT történjen.
- Térképnapló → 20 mp mérés indítása → Bezárás. Rögzített 10 gombos sor: **bal, jobb, +, −, bal, jobb, +, −, bal, jobb**. Várd meg a gombok visszaengedését; ne gépeld egymásra a műveleteket. Ha 20 mp kevés, rövidebb párokból több ablakot készíts, összesen legalább 10 párosítható művelet/mód. A fenti ABBA két külön ablakot és n=20-at ad módonként.
- Terminál → Mérés leállítása → Másolás. Az előző másolatot mentsd el az új start előtt; nevezd A1/B1/B2/A2-nek. Jegyezd fel a kezdőkamerát, frissítést és a szubjektív akadásokat. Azonos 10 gombos rövid sort egyszer-egyszer mérés nélkül is próbálj; ez a capture terhelésének érzetkontrollja, nem számszerű rastermérés.
- Ha a kártyák ki állapot részben javít, azt is jelentsd; nem kell 16,7 ms alá kerülni. Ha nem magyarázza meg a terhelést, rögzített kártyaállapottal ismételd az ABBA-t: Térképnapló **Dekoratív vízháttér** be/ki. A vízkapcsoló csak az adott route munkamenetéig él és alapból be van kapcsolva. A víznyílás, terep, part, hit-test és mentés nem változik. Kapcsolás itt is capture előtt.

A kártyakontroll kizárja a kártyák képeit és elhelyezési munkáját. A közös világ/állomásfelirat/preview/HUD megmarad. A vízkontroll csak a dekoratív háttér beadását hagyja el, nem szünteti meg a közös háttérszínt vagy valódi víz topológiáját. Nincs spekulatív rétegoptimalizálás.

Az export engine build/raster/totalSpan nyers mintái **unpaired** adatok. Nézzük n/medián/nearest-rank p95, frissítési kereten túli arány és egymást követő hosszú frame-ek sorozatait, minden capture-t külön is. A párosítás azonos gombsorszám/indulás/kontroll szerinti input→draw, nem engine→gomb párosítás. totalSpan engine-idő, draw submission nem fotonidő. FrameTimeline/SurfaceFlinger és óraillesztés nélkül nincs GPU- vagy rétegbűnös megnevezve.

## 2. Belépés: önálló, a Főmenüből élesítve

- A saját sűrű pályával indulj. Friss appindítás után Főmenü → **Térképdiagnosztika → Új renderer → Mérés élesítése → Mérföldkövek**. Ne a már megnyitott térképről indíts entry-capture-t.
- Ne szerkessz és ne nyiss képet. Várd meg a tartalmas, reagáló térképet, majd egy oda-vissza nyílpárral ellenőrizd a reakciót. Terminál → leállítás/másolás. Ez a cold-process sűrű minta; a belépés saját op-ja külön marad a későbbi kamerától.
- Lépj vissza a főmenübe és ugyanígy élesítve ismételd meg a meleg route-belépést. Rövid ablakokban több ismétlés szükséges; n<10-ből nem mondunk stabil időnyereséget. Jelöld: cold-process vagy warm-route, pályaméret és kontrollállapot.
- Üres kontrollhoz kizárólag külön teszttelepítés/eszköz/profil vagy külön szintetikus tesztmentés használható. **A személyes pályát ne reseteld.** Ha ilyen nincs, az üres telefonos kontroll marad nem mért; a CI memóriafixture külön üres/sűrű kontrollja nem helyettesíti a telefont.

Külön értékelendő: input, shell, mentésbetöltés, szükséges assetek, első terrain-előkészítés, első matching tartalmas draw, első matching reakcióképes térkép. A shell nem elfogadási végpont. Nincs belépési útvonaláttervezés.

PHYSICAL VALIDATION: PENDING, USER ONLY. Átadás után az agent megáll.
