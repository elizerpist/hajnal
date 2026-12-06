"""Check the supplied V8 graphics offline. Run with Python 3 and Pillow."""
from hashlib import sha256
import json
from pathlib import Path
import re
from xml.etree import ElementTree as ET

from PIL import Image, ImageChops, ImageDraw, ImageStat

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
FOREST = REPO / "assets/artwork/milestones/forest"
SOURCE = REPO / "art-source/milestones/kockavolgy"
SVG = "{http://www.w3.org/2000/svg}"


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def svg(path, side):
    root = ET.parse(path).getroot()
    assert root.get("viewBox") == "0 0 " + " ".join(map(str, side)), path
    ids = [e.get("id") for e in root.iter() if e.get("id")]
    assert len(set(ids)) == len(ids), path
    assert root.find(".//" + SVG + "image") is None, path
    assert "data:image" not in path.read_text(), path
    return root


def gates(station, preview):
    side = station["size"] * 128
    last = station["size"] - 1
    expected = {"N": ([0, 0], [64, 0]), "E": ([last, 0], [side, 64]),
                "S": ([last, last], [side - 64, side]), "W": ([0, last], [0, side - 64])}
    assert [g["side"] for g in station["gates"]] == list(expected)
    assert preview.mode == "RGBA" and preview.size == (side * 3, side * 3)
    edge = preview.width - 1
    assert all(preview.getpixel((x, y))[3] == 0 for x in (0, edge) for y in (0, edge))
    for gate in station["gates"]:
        d = gate["side"]
        assert (gate["cell"], gate["point"]) == expected[d]
        for offset in (-7, 0, 7):
            x, y = gate["point"]
            x += offset if d in "NS" else 0
            y += offset if d in "EW" else 0
            pixel = preview.getpixel(tuple(max(1, min(edge - 1, 3 * v)) for v in (x, y)))
            color = (185, 148, 102, 255) if gate["surface"] == "timber" else (243, 223, 178, 255)
            assert max(abs(a - b) for a, b in zip(pixel, color)) <= 6, (station["id"], d, pixel)


def cubic(a, b, c, d, t):
    return (1-t)**3*a + 3*(1-t)**2*t*b + 3*(1-t)*t*t*c + t**3*d


def land_mask(outline, side):
    # The original Holdstég contour is an absolute M/C/Z path, in world units.
    chunks = re.findall(r"([A-Za-z])([^A-Za-z]*)", outline)
    points = []
    for op, args in chunks:
        values = list(map(float, re.findall(r"[-+]?(?:\d*\.\d+|\d+)", args)))
        coords = [complex(*values[i:i+2]) for i in range(0, len(values), 2)]
        if op == "M":
            points.extend(coords)
        elif op == "C":
            assert len(coords) == 3
            a = points[-1]
            points.extend(cubic(a, *coords, i/24) for i in range(1, 25))
        else:
            assert op == "Z"
    result = Image.new("1", (side*3, side*3))
    ImageDraw.Draw(result).polygon([(z.real*3,z.imag*3) for z in points], fill=1)
    return result


def moon(catalog):
    st = next(s for s in catalog["stations"] if s["id"] == "holdsteg_3x3")
    approved = read_json(HERE.parent / "erdo-v6" / "allomasok.json")
    assert st == next(s for s in approved["stations"] if s["id"] == st["id"])
    ground = svg(FOREST / st["ground"], (384, 384))
    out = ground.find(".//" + SVG + "clipPath/" + SVG + "path").get("d")
    assert out == st["isolatedLand"] and not st["waterCuts"]
    paths = ground.find(".//*[@id='walkable-paths']")
    south = [p for p in paths if p.get("d", "").startswith("M320 398")]
    assert [p.get("stroke-width") for p in south] == ["24", "21", "18"]
    assert {p.get("d") for p in south} == {"M320 398V345.6C320 268.8 199.08 294.8 153 218"}
    mask = land_mask(out,384)
    preview = Image.open(FOREST / st["preview"])
    gates(st,preview)
    p0,p1,p2,p3 = 320+345.6j,320+268.8j,199.08+294.8j,153+218j
    samples = [(320+1j*(383.4-i*.38),1+0j,True) for i in range(100)]
    for i in range(251):
        t = i/250
        z = cubic(p0,p1,p2,p3,t)
        tangent = 3*((1-t)**2*(p1-p0)+2*(1-t)*t*(p2-p1)+t*t*(p3-p2))
        samples.append((z,1j*tangent/abs(tangent),t <= .68))
    for z,normal,exposed in samples:
        for delta in (-11.5,0,11.5):
            n=z+delta*normal
            assert mask.getpixel((round(n.real*3),round(n.imag*3))), (z,delta)
        if exposed:
            for delta in (-7,0,7):
                n=z+delta*normal
                actual=preview.getpixel((round(n.real*3),round(n.imag*3)))
                assert max(abs(a-b) for a,b in zip(actual,(243,223,178,255)))<=6,(z,delta,actual)
    return len(samples)


def main():
    catalog = read_json(FOREST/"catalog.json")
    design = read_json(HERE/"allomasok.json")
    assert design["unitsPerCell"] == 128 and design["slotPortWidth"] == 24
    assert {a["id"] for a in design["stations"]} == {f"kockavolgy_{i}x{i}" for i in (1,2,3)}
    sprites = {**catalog["sprites"], **design["sprites"]}
    for item in design["sprites"].values():
        svg(FOREST/item["file"], item["viewBox"][2:])
    for st in design["stations"]:
        side = 128*st["size"]
        ground = svg(FOREST/st["ground"],(side,side))
        assert ground.find(".//" + SVG + "clipPath/" + SVG + "path").get("d")==st["isolatedLand"]
        master = SOURCE/(st["id"]+".svg")
        svg(master,(side,side))
        assert "panda" not in master.read_text().lower() and "actor" not in st
        assert all(m["sprite"] in sprites for m in st["props"]+st["shoreSlots"])
        gates(st, Image.open(FOREST/st["preview"]))
    rewards = read_json(HERE/"jutalmak.json")
    assert [a["key"] for a in rewards["rewards"]]==["kocka_zaroko","kocka_geoda","kocka_atjaro"]
    for row in rewards["rewards"]:
        for name,digest in [("source","sourceSHA256"),("fullArt","fullSHA256"),("card","cardSHA256")]:
            assert sha256((REPO/row[name]).read_bytes()).hexdigest()==row[digest]
        master = Image.open(REPO/row["source"]).convert("RGB")
        image,card = Image.open(REPO/row["fullArt"]),Image.open(REPO/row["card"])
        assert list(master.size)==row["sourceSize"] and image.size==(1080,2412) and card.size==(512,512)
        assert image.mode==card.mode=="RGB"
        x,y,w,h=row["sourceCrop"]
        rendered=master.crop((x,y,x+w,y+h)).resize(image.size,Image.Resampling.LANCZOS)
        assert ImageChops.difference(rendered,image).getbbox() is None
        x,y,w,h=row["crop"]
        rebuilt=image.crop((x,y,x+w,y+h)).resize(card.size,Image.Resampling.LANCZOS)
        assert ImageChops.difference(rebuilt,card).getbbox() is None
        for rect in [(0,0,1080,1),(0,2411,1080,2412),(0,0,1,2412),(1079,0,1080,2412)]:
            assert max(ImageStat.Stat(image.crop(rect)).stddev)>2, (row["key"],rect)
    print(f"3 SVG stations, 12 gates, 3 full rewards, 3 cards, {moon(catalog)} cross-sections on the southern road: OK")


if __name__ == "__main__":
    main()
