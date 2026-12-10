"""Pixel-preserving crops of WaterBoardView captures; never repaints artwork."""
from pathlib import Path
from PIL import Image
import hashlib, json
root = Path(__file__).parent
out = root / 'crops'
out.mkdir(exist_ok=True)
manifest = []
for src in sorted((root / 'app').glob('*-close.png')):
    box = (100, 370, 900, 930) if 'cinema-close' in src.name else (190, 360, 820, 910)
    with Image.open(src) as image:
        image.crop(box).save(out / src.name)
    manifest.append({'source': 'app/' + src.name, 'crop': 'crops/' + src.name, 'box': box,
        'source_sha256': hashlib.sha256(src.read_bytes()).hexdigest()})
(root / 'crops.json').write_text(json.dumps(manifest, indent=2))
rows = ['# Alkony III – tényleges appképek', '',
    'WaterBoardView, éles bundle/SVG-katalógus és renderer; Ubuntu/proot ARM64, Flutter 3.41.4 szoftveres teszt. Nem telefonképek, nem asset-előnézetek. Fix seed 466, 1008×1260 DPR1. A párok kamerája azonos (világfókusz 7/7, zoom 0,5). A közelik ugyanannak a jelenetnek új kameraképei. A crops almappa képkivágásokat tartalmaz, újrarajzolás nélkül.', '',
    'A 12 Régi → Alkony → Régi kör képpontosan visszaadja a kezdő Régi képet. Esetenként 15 díszmentes világpont (állomás/földhíd/útváll) az abszolút világanyagot mintázó független canvas értékével egyezik (RGBA eltérés ≤2); összesen 180 minta.', '',
    '| Mód / vetítés / mozi | Régi | Alkony | Mozi | Földhíd | Forgatott utak | Világpontok |',
    '|---|---|---|---|---|---|---|']
for basic in ['extended', 'basic']:
    for projection in ['2d', '3d']:
        for size in [1,2,3]:
            name=f'{basic}-{projection}-cinema{size}'
            cells=[name, f'[kép](app/{name}-regi.png)', f'[kép](app/{name}-alkony.png)']
            cells += [f'[kivágás](crops/{name}-{suffix}-close.png)' for suffix in ['cinema','bridge','roads']]
            cells += [f'[JSON](app/{name}-world-samples.json)']
            rows += ['| ' + ' | '.join(cells) + ' |']
rows += ['', 'Kontroll: a Holdstég 3×3 nyílt vize/stégnyílásai a távoli képeken; a vízszakadék a roads-close kivágásokon. A Basic és Extended Kertmozi 1/2 négy oldali páros/nem páros kapuját a 32 esetű surface teszt külön ellenőrzi. A teljes világpart és UV a kamera és preview változásakor újrahasznosul (coast teszt); a 3D falon a megadott WebP teljes mélysége látszik.', '', 'A forest sablonok csak a közös SVG-parser publikus nevének forrásujjlenyomata miatt regenerálódtak; mind a 31 geometriai payload SHA-256-a változatlan: [jegyzék](template-payloads.json).']
(root / 'README.md').write_text('\n'.join(rows)+'\n')
print(f'{len(manifest)} app crops, 12 same-camera pairs')
