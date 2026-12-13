# Napi reflexió V3 – szimulált Flutter-képkockák

Ezek a 412×892-es Flutter widgetteszt szoftveresen renderelt képei, nem Android- vagy iPhone-képernyőfelvételek. A teszt alapértelmezett Ahem betűje a szöveget és ikonokat helyettesítő blokkokkal rajzolja; nem olvashatósági vagy pixelpontos vizuális bizonyíték.

- `slide-1`, `slide-2`, `slide-3`: gombos előrelépés előtt, 80 ms-nál és az átmenet végén. A régi oldal balra mozog, az új jobbról érkezik.
- `voice-popup`: a hangmemómenü 320×640-es, 150%-os szövegskálájú widgettesztje.
- `ime-1`–`ime-4`: mesterséges 130/260/130/0 logikai pixeles IME-inset sorrend, a fókusznézettel és az egyetlen szerkesztői raillal. Ez nem igazolja a tényleges Android/iOS IME-animáció időzítését.
- `title-normal`, `title-focus`: a szerkesztett cím normál és mesterséges IME-insetes nézetben. A teszt ellenőrzi a címmező kurzorát és kompozícióját is.

A fizikai Android/iPhone IME és appváltó, illetve a biometrikus megszakítás nem volt tesztelhető ebben a környezetben.
